class_name VehicleSeats
extends RefCounted
## Seats and doors: where to stand, where to sit, which door opens, and a free
## spot to step out at. Seat 0 is the driver (left side).

const DOOR_ANGLE: float = 1.12
const DOOR_SPEED: float = 3.4
## A seated rig (stances drive, sit, ride) has its origin this far below the
## hips; seat_transform() already subtracts it.
const HIP_HEIGHT: float = 0.48
## Door parts by seat.
const DOORS: Array[StringName] = [&"door_fl", &"door_fr", &"door_rl", &"door_rr"]

var vehicle: Vehicle
## Seat index -> person placed there (passengers; the driver places itself).
var passengers: Dictionary = {}

var _marks: Array
var _wanted: Dictionary = {}
var _open: Dictionary = {}
var _close_in: Dictionary = {}


func _init(owner: Vehicle, model: VehicleModel) -> void:
	vehicle = owner
	_marks = model.spots("seat")


func count() -> int:
	return maxi(_marks.size(), 1)


func is_moto() -> bool:
	return vehicle is Bike


## Hip point of a seat in vehicle space.
func hip(index: int) -> Vector3:
	if _marks.is_empty():
		return Vector3(0.0, 0.5, 0.0)
	return _marks[clampi(index, 0, _marks.size() - 1)]


## Where a rig sitting there goes, in vehicle space.
func local_place(index: int) -> Transform3D:
	var at := hip(index) + Vector3.UP * (vehicle.visual.lift - HIP_HEIGHT)
	return Transform3D(Basis(), at)


func place(index: int) -> Transform3D:
	return vehicle.global_transform * local_place(index)


func door_of(index: int) -> StringName:
	var spot := hip(index)
	var rear := index >= 2
	var part: StringName = &"door_rl" if rear else &"door_fl"
	if spot.x > 0.05:
		part = &"door_rr" if rear else &"door_fr"
	if not vehicle.visual.has_part(part):
		part = &"door_fl" if spot.x <= 0.05 else &"door_fr"
	return part if vehicle.visual.has_part(part) else &""


## Where to stand (feet) to open the door, in world space.
func door_position(index: int) -> Vector3:
	var spot := hip(index)
	var side := -1.0 if spot.x <= 0.05 else 1.0
	var half := vehicle.spec.size.x * 0.5
	var out := 0.42 if is_moto() else 0.55
	var at := Vector3(side * (half + out), 0.0, spot.z + (0.0 if is_moto() else 0.12))
	return vehicle.global_transform * at


func swing(index: int, open_for: float = 0.9) -> void:
	var part := door_of(index)
	if part == &"":
		return
	_wanted[part] = DOOR_ANGLE
	_close_in[part] = open_for


func set_door(part: StringName, open: bool) -> void:
	_wanted[part] = DOOR_ANGLE if open else 0.0
	_close_in.erase(part)


func is_moving() -> bool:
	return not _wanted.is_empty()


func tick(delta: float) -> void:
	for part: StringName in _wanted.keys():
		if _close_in.has(part):
			_close_in[part] -= delta
			if _close_in[part] <= 0.0:
				_wanted[part] = 0.0
				_close_in.erase(part)
		var angle: float = _open.get(part, 0.0)
		angle = move_toward(angle, _wanted[part], DOOR_SPEED * delta)
		_open[part] = angle
		vehicle.visual.set_open(part, angle)
		if angle == 0.0 and _wanted[part] == 0.0:
			_wanted.erase(part)
			_open.erase(part)
			Sound.play_at(&"door_close", vehicle.global_position, -5.0)


# --- passengers -----------------------------------------------------------------------


## Seats a person (Npc, rig holder). Returns the seat or -1 when full.
func board(person: Node3D, wanted: int = -1) -> int:
	var index := wanted
	if index < 0:
		for i in range(1, count()):
			if not passengers.has(i):
				index = i
				break
	if index < 0 or index >= count():
		return -1
	passengers[index] = person
	if person.has_method(&"set_scripted"):
		person.call(&"set_scripted", true)
	if person is CollisionObject3D:
		vehicle.add_collision_exception_with(person)
	return index


func leave(person: Node3D) -> Vector3:
	for index: int in passengers.keys():
		if passengers[index] == person:
			passengers.erase(index)
			swing(index)
			if person is CollisionObject3D:
				vehicle.remove_collision_exception_with(person)
			return free_spot(index)
	return door_position(1)


func place_passengers() -> void:
	for index: int in passengers.keys():
		var person: Variant = passengers[index]
		if not is_instance_valid(person):
			passengers.erase(index)
			continue
		(person as Node3D).global_transform = vehicle.seat_transform(index)
		var rig: Variant = (person as Node3D).get(&"rig")
		if rig is CharacterRig:
			(rig as CharacterRig).set_locomotion(0.0, vehicle.seat_stance(index), 0.0)


# --- getting out ------------------------------------------------------------------------


## First free place: own door, other side, behind, ahead, roof.
func free_spot(index: int) -> Vector3:
	var size := vehicle.spec.size
	var base := vehicle.global_transform
	var own := door_position(index)
	var other := base * (base.affine_inverse() * own * Vector3(-1.0, 1.0, 1.0))
	var candidates: Array[Vector3] = [
		own,
		other,
		base * Vector3(0.0, 0.0, size.z * 0.5 + 0.7),
		base * Vector3(0.0, 0.0, -size.z * 0.5 - 0.7)
	]
	for candidate in candidates:
		var spot := _settle(candidate)
		if spot != Vector3.INF:
			return spot
	return vehicle.global_position + Vector3.UP * (size.y + 0.15)


## Ground below the candidate when a person fits there, else INF.
func _settle(at: Vector3) -> Vector3:
	if not vehicle.is_inside_tree():
		return at
	var space := vehicle.get_world_3d().direct_space_state
	var ray := PhysicsRayQueryParameters3D.create(
		at + Vector3.UP * 1.1, at + Vector3.DOWN * 2.2, Layers.SOLID, [vehicle.get_rid()]
	)
	var hit := space.intersect_ray(ray)
	if hit.is_empty():
		return Vector3.INF if not vehicle is Boat else at
	var spot: Vector3 = hit["position"]
	var body := CapsuleShape3D.new()
	body.radius = 0.26
	body.height = 1.6
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = body
	query.collision_mask = Layers.SOLID
	query.exclude = [vehicle.get_rid()]
	query.transform = Transform3D(Basis(), spot + Vector3.UP * 0.95)
	if not space.intersect_shape(query, 1).is_empty():
		return Vector3.INF
	# A wall between the seat and the spot also rules it out.
	var from := vehicle.global_transform * (hip(0) + Vector3.UP * 0.3)
	var wall := PhysicsRayQueryParameters3D.create(
		from, spot + Vector3.UP * 0.9, Layers.WORLD, [vehicle.get_rid()]
	)
	return spot + Vector3.UP * 0.03 if space.intersect_ray(wall).is_empty() else Vector3.INF
