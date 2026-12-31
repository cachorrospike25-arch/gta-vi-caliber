extends Node
## Vehicles the player owns (autoload `Garage`). Each entry: {"uid": int,
## "spec": StringName, "custom": Dictionary, "health": float,
## "garage": StringName, "state": &"stored" | &"out" | &"destroyed" |
## &"impounded"}. The node of a vehicle on the street carries the metadata
## `garage_uid`.

const CAPACITY: Dictionary = {&"home_workshop": 4}
const DEFAULT_CAPACITY: int = 6

var vehicles: Array[Dictionary] = []

var _next_uid: int = 1
## uid -> Vehicle on the street
var _nodes: Dictionary = {}


func _ready() -> void:
	SaveSystem.register("garage", self)
	Events.vehicle_destroyed.connect(_on_vehicle_destroyed)


func add_vehicle(spec_id: StringName, custom: Dictionary, garage_id: StringName) -> int:
	var uid := _next_uid
	_next_uid += 1
	(
		vehicles
		. append(
			{
				"uid": uid,
				"spec": spec_id,
				"custom": custom,
				"health": 100.0,
				"garage": garage_id,
				"state": &"stored",
			}
		)
	)
	Events.garage_changed.emit()
	return uid


func entry(uid: int) -> Dictionary:
	for item in vehicles:
		if item["uid"] == uid:
			return item
	return {}


func capacity(garage_id: StringName) -> int:
	return CAPACITY.get(garage_id, DEFAULT_CAPACITY)


func stored_in(garage_id: StringName) -> Array[Dictionary]:
	return vehicles.filter(func(item: Dictionary) -> bool: return item["garage"] == garage_id)


func has_room(garage_id: StringName) -> bool:
	return stored_in(garage_id).size() < capacity(garage_id)


## 0 when the vehicle is not the player's.
func uid_of(vehicle: Node3D) -> int:
	return int(vehicle.get_meta(&"garage_uid", 0)) if is_instance_valid(vehicle) else 0


## Puts a stored vehicle on the street beside `place`. Null when impossible.
func bring_out(uid: int, place: Vector3) -> Vehicle:
	var item := entry(uid)
	if item.is_empty() or item["state"] != &"stored" or Game.traffic == null:
		return null
	var spot := kerb_near(place)
	Game.traffic.clear_area(spot.origin, 5.0)
	var car := Game.traffic.spawn_persistent(
		item["spec"], spot.origin, spot.basis.get_euler().y, item["custom"]
	)
	car.health = item["health"]
	_adopt(car, item)
	return car


## Puts a vehicle from the street into a garage; stolen ones become Ravi's.
func put_away(vehicle: Vehicle, garage_id: StringName) -> bool:
	var item := entry(uid_of(vehicle))
	var is_guest: bool = item.is_empty() or item["garage"] != garage_id
	if is_guest and not has_room(garage_id):
		return false
	if item.is_empty():
		item = entry(add_vehicle(vehicle.spec.id, vehicle.customization, garage_id))
	item["custom"] = vehicle.customization
	item["health"] = maxf(vehicle.health, 1.0)
	item["garage"] = garage_id
	item["state"] = &"stored"
	_nodes.erase(item["uid"])
	if vehicle.driven_by_player():
		Game.player.leave_vehicle()
	vehicle.queue_free()
	Events.garage_changed.emit()
	return true


func sell(uid: int) -> int:
	var item := entry(uid)
	if item.is_empty():
		return 0
	var worth := value_of(item)
	if is_instance_valid(_nodes.get(uid)):
		var car: Vehicle = _nodes[uid]
		if car.driven_by_player():
			Game.player.leave_vehicle()
		car.queue_free()
	_nodes.erase(uid)
	vehicles.erase(item)
	Economy.earn(worth, "Venda de veículo")
	Events.garage_changed.emit()
	return worth


func value_of(item: Dictionary) -> int:
	var spec := VehicleCatalog.get_spec(item["spec"])
	return roundi(spec.price * 0.55 * lerpf(0.4, 1.0, float(item["health"]) / 100.0))


## Pays to get a towed or wrecked vehicle back into its garage.
func recover(uid: int) -> bool:
	var item := entry(uid)
	if item.is_empty() or item["state"] not in [&"destroyed", &"impounded"]:
		return false
	var is_wreck: bool = item["state"] == &"destroyed"
	var fee := Services.tow_fee(VehicleCatalog.get_spec(item["spec"]), is_wreck)
	if not Economy.spend(fee, "Reboque"):
		return false
	item["state"] = &"stored"
	item["health"] = 100.0 if is_wreck else item["health"]
	Events.garage_changed.emit()
	return true


## The Guard tows the vehicle away (arrest).
func impound(vehicle: Vehicle) -> void:
	var item := entry(uid_of(vehicle))
	if not item.is_empty():
		item["state"] = &"impounded"
		item["custom"] = vehicle.customization
		item["health"] = maxf(vehicle.health, 1.0)
		_nodes.erase(item["uid"])
		Events.garage_changed.emit()
	vehicle.queue_free()


## Free place at the kerb of the nearest road, pointing along the lane.
static func kerb_near(place: Vector3) -> Transform3D:
	var edge := MapLayout.roads().nearest_edge(place, 3)
	if edge == null:
		return Transform3D(Basis.IDENTITY, place)
	var along := clampf(edge.closest_distance(place), 8.0, maxf(edge.length - 8.0, 8.0))
	var way := edge.direction(along)
	var middle := edge.sample(along)
	var right := way.cross(Vector3.UP).normalized()
	if (place - middle).dot(right) < 0.0:
		way = -way
		right = -right
	var at := middle + right * maxf(edge.width * 0.5 - 1.4, 1.0)
	return Transform3D(Basis(Vector3.UP, atan2(-way.x, -way.z)), at)


func _adopt(car: Vehicle, item: Dictionary) -> void:
	car.player_owned = true
	car.locked = false
	car.set_meta(&"garage_uid", item["uid"])
	item["state"] = &"out"
	_nodes[item["uid"]] = car
	Events.garage_changed.emit()


func _on_vehicle_destroyed(vehicle: Node3D) -> void:
	var item := entry(uid_of(vehicle))
	if item.is_empty():
		return
	item["state"] = &"destroyed"
	_nodes.erase(item["uid"])
	Events.notify.emit("Seu veículo foi destruído. A oficina resgata a carcaça.", &"warning")
	Events.garage_changed.emit()


func reset_state() -> void:
	vehicles.clear()
	_nodes.clear()
	_next_uid = 1


## A vehicle left on the street is back in its garage after loading.
func save_data() -> Dictionary:
	var list: Array[Dictionary] = []
	for item in vehicles:
		var copy := item.duplicate(true)
		var node: Variant = _nodes.get(item["uid"])
		if is_instance_valid(node):
			copy["health"] = maxf((node as Vehicle).health, 1.0)
			copy["custom"] = (node as Vehicle).customization.duplicate(true)
		if copy["state"] == &"out":
			copy["state"] = &"stored"
		list.append(copy)
	return {"vehicles": list, "next_uid": _next_uid}


func load_data(data: Dictionary) -> void:
	_nodes.clear()
	vehicles.assign(data.get("vehicles", []))
	for item in vehicles:
		item["state"] = item.get("state", &"stored")
	_next_uid = data.get("next_uid", 1)
	Events.garage_changed.emit()
