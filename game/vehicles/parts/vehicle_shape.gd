class_name VehicleShape
extends RefCounted
## Collision shapes and mass properties made from the model.

## Lowest point of the hull above the ground: kerbs pass below it.
const CLEARANCE: float = 0.27


static func build(vehicle: Vehicle, model: VehicleModel) -> void:
	var spec := vehicle.spec
	vehicle.mass = spec.mass
	var size := spec.size
	var clearance: float = spec.build.get("clearance", CLEARANCE)
	_add_hull(vehicle, model.hull_low, clearance)
	_add_hull(vehicle, model.hull_high, clearance)
	var height: float = spec.build.get("com", size.y * 0.36)
	var shift: float = spec.build.get("com_z", _axle_middle(model))
	vehicle.center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	vehicle.center_of_mass = Vector3(0.0, height, shift)
	var m := spec.mass / 12.0
	var pitch := m * (size.y * size.y + size.z * size.z)
	var yaw := m * (size.x * size.x + size.z * size.z)
	var roll := m * (size.x * size.x + size.y * size.y) * 1.25
	vehicle.inertia = Vector3(pitch, yaw, roll) * float(spec.build.get("inertia", 0.92))
	vehicle.linear_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	vehicle.linear_damp = 0.0
	vehicle.angular_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	vehicle.angular_damp = 0.0
	var surface := PhysicsMaterial.new()
	surface.friction = 0.32
	surface.bounce = 0.08
	vehicle.physics_material_override = surface


static func _axle_middle(model: VehicleModel) -> float:
	var low := INF
	var high := -INF
	for spot: Vector3 in model.spots("wheels"):
		low = minf(low, spot.z)
		high = maxf(high, spot.z)
	return 0.0 if low == INF else (low + high) * 0.5


static func _add_hull(vehicle: Vehicle, points: PackedVector3Array, clearance: float) -> void:
	if points.size() < 4:
		return
	var raised := PackedVector3Array()
	for point in points:
		raised.append(Vector3(point.x, maxf(point.y, clearance), point.z))
	var hull := ConvexPolygonShape3D.new()
	hull.points = raised
	hull.margin = 0.02
	var node := CollisionShape3D.new()
	node.shape = hull
	vehicle.add_child(node)
