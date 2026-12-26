# gdlint: disable=max-public-methods
class_name Vehicle
extends VehicleBody3D
## One road vehicle: body, motion, seats, lamps, damage and saved look. The
## player drives with input, everyone else with set_controls(). Created by
## VehicleFactory, or placed in a scene with `spec_id` set.
##
## Motion does not use VehicleWheel3D: Chassis casts one ray per wheel and
## applies suspension and tyre forces itself. Groups "vehicles", "damageable".

signal crashed(strength: float, at: Vector3)
signal damage_changed

enum Mode { PHYSICAL, KINEMATIC, RESTING }

const SOLID_MASK: int = Layers.WORLD | Layers.VEHICLE | Layers.PROP
const WATCH_SECONDS: float = 0.24
## Velocity change in one tick (m/s) that counts as a crash.
const CRASH_CHANGE: float = 2.6
## Fuel burnt compared with a real vehicle; a tank lasts about an hour.
const FUEL_HUNGER: float = 7.0

## Catalogue id for vehicles placed by hand in a scene.
@export var spec_id: StringName = &""
@export var max_health: float = 100.0

var health: float = 100.0
var spec: VehicleSpec = null
## Saved look and upgrades, see VehicleCustomization.
var customization: Dictionary = {}
## True once the player bought it (kept by the garage, not theft).
var player_owned: bool = false
var locked: bool = false
## AI input: throttle (negative = reverse), steer (+ left), brake, handbrake.
var ai_controls: Vector4 = Vector4.ZERO
## Tank share 0..1.
var fuel: float = 1.0
var mode: Mode = Mode.PHYSICAL
var visual: VehicleVisual
var chassis: Chassis
var controls: VehicleControls = VehicleControls.new()
var seats: VehicleSeats
var lamps: VehicleLamps
var sounds: VehicleSounds
var wear: VehicleWear
## Person at the wheel of an ambient vehicle (no node of their own).
var crew: AmbientDriver = null
## VehicleDriver steering it, or null.
var pilot: Node = null
## Distance to the camera at the last check.
var view_distance: float = INF

var headlights_on: bool:
	get:
		return lamps != null and lamps.headlights
	set(value):
		set_headlights(value)
var gear: int:
	get:
		return chassis.train.gear if chassis != null else 0
var rpm: float:
	get:
		return chassis.train.rpm if chassis != null and engine_on else 0.0
var engine_on: bool = false
## Engine killed for a while, see stall().
var is_stalled: bool:
	get:
		return _stalled > 0.0

var _driver: Node3D = null
var _camera: VehicleCamera = null
var _watch_left: float = 0.0
var _still: float = 0.0
var _stalled: float = 0.0
var _tilted: float = 0.0
var _last_velocity: Vector3 = Vector3.ZERO
var _settle_ticks: int = 8
var _turn_input: float = 0.0

# --- creation ---------------------------------------------------------------------------


## Called once by the factory, before the vehicle enters the tree.
func setup(new_spec: VehicleSpec, custom: Dictionary = {}) -> void:
	spec = new_spec
	spec_id = spec.id
	max_health = spec.build.get("health", 100.0)
	health = max_health
	visual = VehicleVisual.new()
	visual.name = "Visual"
	add_child(visual)
	visual.setup(spec)
	VehicleShape.build(self, visual.model)
	collision_layer = Layers.VEHICLE
	collision_mask = SOLID_MASK
	can_sleep = false
	contact_monitor = true
	max_contacts_reported = 3
	seats = VehicleSeats.new(self, visual.model)
	lamps = VehicleLamps.new(self)
	sounds = VehicleSounds.new(self)
	wear = VehicleWear.new(self)
	chassis = _make_chassis()
	chassis.setup(self, visual.model)
	apply_customization(custom)


func _make_chassis() -> Chassis:
	return Chassis.new()


func _enter_tree() -> void:
	if spec == null:
		var found := VehicleCatalog.get_spec(spec_id if spec_id != &"" else &"sedan")
		setup(found, {"plate": "ILH 0A01"})
	add_to_group("vehicles")
	add_to_group("damageable")


func _ready() -> void:
	_watch_left = randf() * WATCH_SECONDS
	lamps.refresh()


func _exit_tree() -> void:
	lamps.drop_cone()
	sounds.silence()


## Merges the given keys into the saved look and applies all of it.
func apply_customization(custom: Dictionary) -> void:
	customization.merge(custom, true)
	VehicleCustomization.apply(self)


# --- people -------------------------------------------------------------------------------


func has_driver() -> bool:
	return _driver != null or crew != null


func get_driver() -> Node3D:
	return _driver


func is_occupied() -> bool:
	return has_driver()


## Somebody or something is driving, visible or not.
func is_controlled() -> bool:
	return has_driver() or pilot != null or ai_controls != Vector4.ZERO


func driven_by_player() -> bool:
	return _driver is Player


## Puts someone at the wheel. The camera only follows the player.
func enter(driver: Node3D) -> void:
	if crew != null:
		dismiss_crew()
	_driver = driver
	locked = false
	engine_on = true
	controls.clear()
	seats.swing(0)
	if driver is CollisionObject3D:
		add_collision_exception_with(driver)
	set_physical()
	if driven_by_player():
		visual.set_near(true)
		_camera = VehicleCamera.new()
		_camera.name = "Camera"
		add_child(_camera)
		_camera.setup(self)
		if Clock.is_night():
			set_headlights(true)
		on_camera_mode(_camera.mode())


## Releases the driver and returns a free world position to step out at.
func exit() -> Vector3:
	var spot := seats.free_spot(0)
	if _driver is CollisionObject3D and is_instance_valid(_driver):
		remove_collision_exception_with(_driver)
	if _camera != null:
		on_camera_mode(&"")
		_camera.queue_free()
		_camera = null
	_driver = null
	engine_on = false
	ai_controls = Vector4.ZERO
	seats.swing(0)
	return spot


## Throws out whoever drives, on behalf of `_by`. Returns the person now
## standing outside, or null when the seat was empty.
func eject_driver(_by: Node3D = null) -> Node3D:
	seats.swing(0, 1.6)
	if pilot != null and pilot.has_method(&"stop"):
		pilot.call(&"stop")
	if crew != null:
		var person := crew.step_out(self, seats.free_spot(0))
		dismiss_crew()
		return person
	var driver := _driver
	if driver == null:
		return null
	driver.global_position = exit()
	driver.visible = true
	return driver


func dismiss_crew() -> void:
	if crew != null:
		crew.release()
		crew = null


## Global feet position beside the door of a seat (0 = driver).
func door_position(seat: int) -> Vector3:
	return seats.door_position(seat)


## Global transform for a rig sitting there; see VehicleSeats.HIP_HEIGHT.
func seat_transform(seat: int) -> Transform3D:
	return seats.place(seat)


func seat_stance(seat: int) -> StringName:
	return &"drive" if seat == 0 else &"sit"


func unlock() -> void:
	if locked:
		locked = false
		lamps.wink()


# --- driving ------------------------------------------------------------------------------


func speed_kmh() -> float:
	return linear_velocity.length() * 3.6


func rpm_ratio() -> float:
	return chassis.train.rpm_ratio() if engine_on else 0.0


## 0 rolling .. 1 sliding, the worst wheel.
func slide() -> float:
	return chassis.slide if mode == Mode.PHYSICAL else 0.0


## AI input: throttle -1..1 (negative reverses), steer -1..1 (+1 left),
## brake and handbrake 0..1.
func set_controls(throttle: float, steer: float, brake_amount: float, hand: float) -> void:
	ai_controls = Vector4(throttle, steer, brake_amount, hand)
	if mode == Mode.RESTING and absf(throttle) > 0.02:
		set_physical()


## Kills the engine for a while (electric pulse, empty tank, water).
func stall(seconds: float) -> void:
	_stalled = maxf(_stalled, seconds)
	engine_on = false
	set_headlights(false)


func refuel(share: float) -> void:
	fuel = clampf(fuel + share, 0.0, 1.0)


func tank_litres() -> float:
	return spec.build.get("tank", 48.0)


func set_headlights(on: bool) -> void:
	if lamps != null and lamps.headlights != on:
		lamps.headlights = on
		lamps.refresh()


func horn() -> void:
	sounds.horn()


## Puts the vehicle back on its wheels where it is.
func flip_upright() -> void:
	var yaw := global_rotation.y
	if absf(global_basis.z.y) > 0.9:
		yaw = atan2(global_basis.y.x, global_basis.y.z)
	set_physical()
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	global_transform = Transform3D(
		Basis(Vector3.UP, yaw), global_position + Vector3.UP * (spec.size.y * 0.5 + 0.25)
	)
	_settle_ticks = 20
	_tilted = 0.0


# --- damage -------------------------------------------------------------------------------


## info: source, kind, position, direction (see docs/CONTRACTS.md).
func apply_damage(amount: float, info: Dictionary = {}) -> void:
	if amount <= 0.0:
		return
	wear.take(amount, info)


## Called by the wear once the vehicle blew up.
func on_destroyed() -> void:
	engine_on = false
	locked = true
	var driver := _driver
	if driver_can_be_thrown(driver):
		driver.call(&"leave_vehicle")
	elif crew != null:
		crew.release()
		crew = null
	if pilot != null and pilot.has_method(&"stop"):
		pilot.call(&"stop")


static func driver_can_be_thrown(driver: Node3D) -> bool:
	return is_instance_valid(driver) and driver.has_method(&"leave_vehicle")


## Camera kick, 0..1.
func shake_view(strength: float) -> void:
	if _camera != null:
		_camera.shake(strength)


func repair(amount: float) -> void:
	health = minf(health + amount, max_health)
	wear.mend(health >= max_health * 0.98)
	damage_changed.emit()


# --- modes --------------------------------------------------------------------------------


func set_physical() -> void:
	if mode == Mode.PHYSICAL and not freeze:
		return
	var motion := linear_velocity
	mode = Mode.PHYSICAL
	freeze = false
	linear_velocity = motion
	_last_velocity = motion
	_still = 0.0
	_settle_ticks = 4
	chassis.reset()


## Moved by the traffic: no physics of its own, still solid for others.
func set_kinematic() -> void:
	mode = Mode.KINEMATIC
	freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	freeze = true


## Parked: solid and free of cost until someone needs it.
func set_resting() -> void:
	mode = Mode.RESTING
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	freeze_mode = RigidBody3D.FREEZE_MODE_STATIC
	freeze = true
	sounds.silence()


## Current steering lock limit in radians for this speed.
func steer_limit() -> float:
	return Tyre.steer_limit(
		absf(chassis.forward_speed),
		spec.max_steer,
		chassis.wheelbase,
		chassis.grip * chassis.firm,
		chassis.peak_slip
	)


# --- ticking ------------------------------------------------------------------------------


func _physics_process(delta: float) -> void:
	_watch_left -= delta
	if _watch_left <= 0.0:
		_watch_left = WATCH_SECONDS
		_watch()
	if seats.is_moving():
		seats.tick(delta)
	match mode:
		Mode.RESTING:
			if linear_velocity.length_squared() > 0.02:
				set_physical()
		Mode.PHYSICAL:
			_drive(delta)
	wear.tick(delta)


func _integrate_forces(state: PhysicsDirectBodyState3D) -> void:
	if state.get_contact_count() > 0:
		wear.note_contact(state.get_contact_local_position(0))


func _drive(delta: float) -> void:
	_stalled = maxf(_stalled - delta, 0.0)
	var speed := -linear_velocity.dot(global_basis.z)
	_steer_and_pedal(delta, speed)
	var throttle := controls.throttle * _engine_share(delta)
	var stop := controls.brake
	var hand := controls.hand
	if controls.reversing != (chassis.train.gear < 0):
		if controls.reversing:
			chassis.train.gear = -1
		else:
			chassis.train.match_speed(absf(speed))
	if throttle < 0.02 and stop < 0.02 and absf(speed) < 0.6:
		stop = 0.35
	if not is_controlled():
		stop = 0.4 if absf(speed) < 0.8 else 0.0
	var grounded := _move(delta, throttle, stop, controls.steer + wear.pull, hand)
	_check_upright(delta, grounded)
	_check_rest(delta, throttle)
	_track_crash()
	if view_distance < 90.0:
		_show(delta, stop)


## Advances the physics; motorcycles and boats replace it. Returns whether
## anything touches the ground.
func _move(delta: float, throttle: float, stop: float, steer: float, hand: float) -> bool:
	var grounded := chassis.tick(delta, throttle, stop, steer, hand)
	if not grounded:
		# In the air the driver may trim the attitude a little.
		var lean := Vector3(controls.brake - controls.throttle, controls.wheel, 0.0)
		apply_torque(global_basis * (lean * inertia * 0.9))
		apply_torque(-angular_velocity * inertia.y * 0.5)
	return grounded


func _steer_and_pedal(delta: float, speed: float) -> void:
	if not driven_by_player():
		_turn_input = ai_controls.y
		controls.update_ai(delta, ai_controls, speed, steer_limit(), chassis.side_slip)
		return
	if Input.is_action_pressed("horn"):
		horn()
	if Input.is_action_just_pressed("headlights"):
		set_headlights(not headlights_on)
	var raw := VehicleControls.from_player()
	_turn_input = raw.z
	var help := 0.55 if controls.hand < 0.4 else 0.25
	controls.update(delta, raw, speed, steer_limit(), chassis.side_slip, help)


## Engine output 0..1 after damage, stalling and fuel.
func _engine_share(delta: float) -> float:
	if health <= 0.0 or _stalled > 0.0:
		engine_on = false
		return 0.0
	engine_on = is_controlled()
	if not engine_on:
		return 0.0
	if fuel <= 0.0:
		engine_on = false
		return 0.0
	if driven_by_player():
		# 0.25 l per kWh at full power, scaled by FUEL_HUNGER.
		var work := chassis.train.power * (0.06 + 0.5 * controls.throttle) / 3.6e6
		fuel = maxf(fuel - work * 0.25 * FUEL_HUNGER * delta / tank_litres(), 0.0)
		if fuel <= 0.0:
			Events.notify.emit("Tanque vazio. Procure um posto.", &"warning")
	return VehicleDamage.engine_multiplier(health, max_health, 0.35)


func _check_upright(delta: float, grounded: bool) -> void:
	var up := global_basis.y.y
	if up > 0.45 or linear_velocity.length() > 2.5 or grounded and up > 0.2:
		_tilted = 0.0
		return
	_tilted += delta
	var pressing := absf(_turn_input) > 0.3 or controls.throttle > 0.3
	if has_driver() and (_tilted > 3.0 or _tilted > 0.9 and pressing):
		flip_upright()


func _check_rest(delta: float, throttle: float) -> void:
	var idle := not is_controlled() and throttle < 0.01
	if idle and linear_velocity.length() < 0.12 and angular_velocity.length() < 0.1:
		_still += delta
		if _still > 0.7:
			controls.clear()
			_show(delta, 0.0)
			set_resting()
			wear.offer_help()
	else:
		_still = 0.0


## Finds crashes as sudden changes of velocity between two ticks.
func _track_crash() -> void:
	var change := linear_velocity - _last_velocity
	_last_velocity = linear_velocity
	if _settle_ticks > 0:
		_settle_ticks -= 1
		return
	# Springs bottoming out push along the body's up axis: worth half.
	var lift := global_basis.y * change.dot(global_basis.y)
	change -= lift * 0.5
	var strength := change.length()
	if strength > CRASH_CHANGE:
		wear.crash(change)
		on_crash(change)
	wear.sweep()


## Hook for vehicles that react to a crash (motorcycles).
func on_crash(_change: Vector3) -> void:
	pass


func _show(delta: float, stop: float) -> void:
	for i in chassis.wheels.size():
		var wheel := chassis.wheels[i]
		visual.set_wheel(i, wheel.height, wheel.steer, -wheel.spin)
	if visual.is_near:
		visual.set_steering(controls.wheel * 1.9)
		visual.set_gauges(
			Vector4(
				clampf(absf(chassis.forward_speed) / 72.0, 0.0, 1.0),
				rpm_ratio(),
				fuel,
				absf(chassis.forward_speed) * 3.6
			)
		)
	lamps.brake = stop if has_driver() else 0.0
	lamps.reverse = chassis.train.gear < 0 and engine_on
	lamps.cabin = engine_on
	lamps.tick(delta)
	sounds.update(delta, view_distance < VehicleSounds.LOOP_RANGE, engine_on)
	if chassis.train.shifted:
		sounds.gear()


## Decides a few times per second how much of the vehicle is worth showing.
func _watch() -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		view_distance = INF
	else:
		view_distance = camera.global_position.distance_to(global_position)
	var limit := visual.near_distance()
	if view_distance < limit * 1.1:
		visual.request_near()
	elif view_distance > limit * 1.35 and visual.is_near and not driven_by_player():
		visual.set_near(false)
	lamps.update_cone(view_distance)
	if crew != null:
		crew.watch(self, view_distance)
	wear.weather(WATCH_SECONDS)
	if mode == Mode.PHYSICAL and linear_velocity.length_squared() > 4.0:
		_wake_neighbours()


## Parked cars in the way become physical just before they are touched.
func _wake_neighbours() -> void:
	var reach := spec.size.z + 2.5 + linear_velocity.length() * WATCH_SECONDS * 1.6
	for node in get_tree().get_nodes_in_group("vehicles"):
		var other := node as Vehicle
		if other == null or other == self or other.mode != Mode.RESTING:
			continue
		if other.global_position.distance_squared_to(global_position) < reach * reach:
			other.set_physical()


## Called by the camera: the cabin view hides the driver's head.
func on_camera_mode(view: StringName) -> void:
	if not is_instance_valid(_driver):
		return
	var body: Variant = _driver.get(&"visual")
	if body is Node and (body as Node).has_method(&"set_shadow_only"):
		(body as Node).call(&"set_shadow_only", view == &"cabin" or view == &"hood")
