extends Node3D
## Drives every vehicle of the catalogue on a flat test track with the real
## physics and prints measured figures next to the promised ones.
##   godot --headless --fixed-fps 60 --path game \
##       res://vehicles/dev/driving_test.tscn [-- --only=marujo_pipa]
## Exits with 1 when a vehicle misses its limits.

const LANE: float = 60.0
const SPEED_SECONDS: float = 80.0

var _cars: Array[Vehicle] = []
var _results: Dictionary = {}
var _failures: Array[String] = []
var _tick: float = 1.0 / 60.0


func _ready() -> void:
	_build_track()
	var only := ""
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--only="):
			only = argument.trim_prefix("--only=")
	var index := 0
	for spec in VehicleCatalog.all():
		if spec.category == &"boat" or only != "" and String(spec.id) not in only.split(","):
			continue
		var car := VehicleFactory.create(spec.id)
		add_child(car)
		car.global_position = Vector3(index * LANE, 0.02, 0.0)
		_cars.append(car)
		_results[car] = {"up": 1.0}
		index += 1
	await _steps(90)
	await _measure_speed()
	await _measure_brakes()
	await _measure_corner()
	await _measure_slide()
	await _measure_rest()
	_report()
	get_tree().quit(0 if _failures.is_empty() else 1)


## Slabs of 1 km: long enough for the fastest car, exact enough for the rays.
func _build_track() -> void:
	for i in 14:
		var body := StaticBody3D.new()
		body.collision_layer = Layers.WORLD
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(4000.0, 2.0, 1000.0)
		shape.shape = box
		body.add_child(shape)
		body.position = Vector3(1000.0, -1.0, 1500.0 - i * 1000.0)
		add_child(body)


func _steps(count: int) -> void:
	for i in count:
		await get_tree().physics_frame
		for car in _cars:
			var result: Dictionary = _results[car]
			var level := car.global_basis.y.y
			if car is Bike:
				# Leaning is fine up to its limit; nose stands and wheelies are not.
				level = 1.0 - absf(car.global_basis.z.y)
				level = minf(level, 1.0 if absf(car.global_basis.x.y) < 0.9 else 0.0)
			result["up"] = minf(result["up"], level)


func _speed_of(car: Vehicle) -> float:
	return -car.linear_velocity.dot(car.global_basis.z)


## Straight ahead at full throttle: sprint time and top speed.
func _measure_speed() -> void:
	var time := 0.0
	while time < SPEED_SECONDS:
		for car in _cars:
			# Keeps its lane like a driver would.
			var drift := car.global_position.x - _cars.find(car) * LANE
			var aim := clampf(drift * 0.02 - car.global_basis.z.x * 2.0, -0.3, 0.3)
			car.set_controls(1.0, aim, 0.0, 0.0)
			var result: Dictionary = _results[car]
			var speed := _speed_of(car)
			result["top"] = maxf(result.get("top", 0.0), speed)
			if speed >= Drivetrain.reference_speed(car.spec) and not result.has("sprint"):
				result["sprint"] = time
			if speed >= 27.78 and not result.has("hundred"):
				result["hundred"] = time
		await _steps(1)
		time += _tick


func _measure_brakes() -> void:
	var from: Dictionary = {}
	for i in 60 * 16:
		for car in _cars:
			car.set_controls(0.0, 0.0, 1.0, 0.0)
			var result: Dictionary = _results[car]
			var speed := _speed_of(car)
			if speed <= Drivetrain.reference_speed(car.spec) and not from.has(car):
				from[car] = car.global_position
			if speed < 0.3 and from.has(car) and not result.has("stop"):
				result["stop"] = car.global_position.distance_to(from[car])
		await _steps(1)


## Full lock at town speed: sideways grip and staying on the wheels.
func _measure_corner() -> void:
	for i in 60 * 14:
		for car in _cars:
			var speed := _speed_of(car)
			var target := minf(16.0, car.spec.top_speed * 0.6)
			var turning := i > 60 * 7
			car.set_controls(
				clampf((target - speed) * 0.4, 0.0, 1.0), 1.0 if turning else 0.0, 0.0, 0.0
			)
			if i > 60 * 10:
				var result: Dictionary = _results[car]
				var rate := absf(car.angular_velocity.y)
				result["corner"] = lerpf(result.get("corner", 0.0), rate * speed / 9.81, 0.02)
				result["lean"] = maxf(result.get("lean", 0.0), absf(car.global_rotation.z))
		await _steps(1)


## Handbrake with steering: how far the tail comes round in 1.5 s.
func _measure_slide() -> void:
	var yaw: Dictionary = {}
	for i in 60 * 12:
		for car in _cars:
			var speed := _speed_of(car)
			var target := minf(20.0, car.spec.top_speed * 0.7)
			var hand := i >= 60 * 9 and i < int(60 * 10.5)
			car.set_controls(
				0.0 if hand else clampf((target - speed) * 0.4, 0.0, 1.0),
				1.0 if hand else 0.0,
				0.0,
				1.0 if hand else 0.0
			)
			if i == 60 * 9:
				yaw[car] = car.global_rotation.y
			elif i == int(60 * 10.5):
				var turned := absf(angle_difference(yaw[car], car.global_rotation.y))
				_results[car]["slide"] = rad_to_deg(turned)
		await _steps(1)


## Left alone, every vehicle must stop, settle and go to rest.
func _measure_rest() -> void:
	for car in _cars:
		car.set_controls(0.0, 0.0, 1.0, 0.0)
	await _steps(60 * 9)
	for car in _cars:
		car.set_controls(0.0, 0.0, 0.0, 0.0)
	await _steps(60 * 3)
	for car in _cars:
		_results[car]["rest"] = car.mode == Vehicle.Mode.RESTING


func _report() -> void:
	print(
		(
			"%-22s %13s %11s %8s %6s %6s %6s %5s %5s"
			% ["vehicle", "0-ref s", "top km/h", "stop m", "corn g", "lean", "slide", "rest", "kW"]
		)
	)
	for car in _cars:
		var spec := car.spec
		var result: Dictionary = _results[car]
		var wanted := Drivetrain.reference_speed(spec) / spec.acceleration
		var sprint: float = result.get("sprint", 99.0)
		var top: float = result.get("top", 0.0)
		print(
			(
				"%-22s %5.1f /%5.1f %5.0f /%4.0f %8.1f %6.2f %6.1f %6.0f %5s %5.0f"
				% [
					spec.id,
					sprint,
					wanted,
					top * 3.6,
					spec.top_speed * 3.6,
					result.get("stop", 999.0),
					result.get("corner", 0.0),
					rad_to_deg(result.get("lean", 0.0)),
					result.get("slide", 0.0),
					result["rest"],
					car.chassis.train.power / 1000.0
				]
			)
		)
		_expect(absf(top - spec.top_speed) < spec.top_speed * 0.1, spec, "top speed")
		_expect(absf(sprint - wanted) < wanted * 0.25 + 0.4, spec, "sprint")
		var reference := Drivetrain.reference_speed(spec)
		var ideal := reference * reference / (2.0 * spec.braking)
		_expect(result.get("stop", 999.0) < ideal * 1.45 + 4.0, spec, "braking distance")
		_expect(result["up"] > 0.8, spec, "stays upright (%.2f)" % result["up"])
		_expect(result.get("corner", 0.0) > spec.grip * 0.55, spec, "cornering")
		_expect(result["rest"], spec, "comes to rest")
		_expect(car.global_position.is_finite() and car.linear_velocity.is_finite(), spec, "finite")
	for line in _failures:
		push_error("driving test: " + line)
	print("driving test: %s" % ("OK" if _failures.is_empty() else "%d problems" % _failures.size()))


func _expect(ok: bool, spec: VehicleSpec, what: String) -> void:
	if not ok:
		_failures.append("%s: %s" % [spec.id, what])
