class_name Boat
extends Vehicle
## Motor boats: float on the waves (BoatHull), stay in the water, moor.

var _wake: GPUParticles3D = null


func _make_chassis() -> Chassis:
	return BoatHull.new()


func seat_stance(seat: int) -> StringName:
	var stance: StringName = spec.build.get("stance", &"drive")
	return stance if seat == 0 else &"sit"


func steer_limit() -> float:
	return spec.max_steer


## Boats always bob; they only stop simulating far from the camera.
func _check_rest(_delta: float, _throttle: float) -> void:
	pass


func set_resting() -> void:
	super()


func _show(delta: float, stop: float) -> void:
	super(delta, stop)
	var speed := absf(chassis.forward_speed)
	if _wake == null and view_distance < 120.0 and speed > 2.0:
		_wake = VehicleFx.attach(&"wake", visual, Vector3(0.0, 0.0, spec.size.z * 0.46))
	if _wake != null:
		_wake.emitting = speed > 1.5
		_wake.amount_ratio = clampf(speed / 14.0, 0.15, 1.0)


func _watch() -> void:
	super()
	if mode == Mode.PHYSICAL and not has_driver() and pilot == null and view_distance > 160.0:
		set_resting()
	elif mode == Mode.RESTING and view_distance < 130.0:
		set_physical()
