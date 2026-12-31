class_name PlayerVehicles
extends RefCounted
## Everything between the player and a vehicle: which one is in reach, doors,
## seats, locks, throwing the driver out, and a free spot to step out at.
## Optional Vehicle methods are listed in docs/modules/gameplay.md.

const REACH: float = 2.4

var player: Player
## Vehicle the player sits in, or null.
var current: Vehicle = null
var seat: int = 0
## The one driven most recently; may be gone already.
var last: Variant = null


func _init(owner: Player) -> void:
	player = owner


## Best vehicle to get into from here, or null. Distance is measured to the
## body, not the centre, so a bus door counts as close.
func nearest() -> Vehicle:
	var best: Vehicle = null
	var best_score := INF
	var forward := PlayerMotion.forward_of(player.camera.yaw)
	for node in player.get_tree().get_nodes_in_group("vehicles"):
		var car := node as Vehicle
		if car == null or not is_usable(car):
			continue
		var offset := car.global_position - player.global_position
		if offset.length_squared() > 144.0:
			continue
		var gap := gap_to(car)
		if gap > REACH:
			continue
		offset.y = 0.0
		var score := gap - forward.dot(offset.normalized()) * 0.6
		if score < best_score:
			best_score = score
			best = car
	return best


## Metres from the player to the vehicle's body box (0 when touching it).
func gap_to(car: Vehicle) -> float:
	var size := car.spec.size if car.spec != null else Vector3(1.9, 1.5, 4.3)
	var local := car.global_transform.affine_inverse() * player.global_position
	var out := Vector3(
		maxf(absf(local.x) - size.x * 0.5, 0.0),
		maxf(maxf(local.y - size.y, -1.4 - local.y), 0.0),
		maxf(absf(local.z) - size.z * 0.5, 0.0)
	)
	return out.length()


func is_usable(car: Vehicle) -> bool:
	if car.is_queued_for_deletion() or car.get_driver() == player:
		return false
	if car.health <= 0.0 or car.linear_velocity.length() > 7.0:
		return false
	return car.global_basis.y.y > -0.2 or not car.has_method(&"flip_upright")


func is_locked(car: Vehicle) -> bool:
	return not car.player_owned and car.get(&"locked") == true


func is_occupied(car: Vehicle) -> bool:
	if car.has_method(&"is_occupied"):
		return car.call(&"is_occupied")
	return car.has_driver()


## Prompt shown while standing next to a vehicle.
func prompt_for(car: Vehicle) -> String:
	if is_occupied(car) and not car.player_owned:
		return "Tomar o veículo"
	if is_locked(car):
		return "Abrir com a gazua" if Inventory.has(&"lockpick") else "Forçar a porta"
	return "Entrar"


## Where to stand to open the door, or INF when the vehicle does not say.
func door_position(car: Vehicle, door: int) -> Vector3:
	if car.has_method(&"door_position"):
		return car.call(&"door_position", door)
	return Vector3.INF


func has_seat(car: Vehicle) -> bool:
	return car.has_method(&"seat_transform")


func seat_transform(car: Vehicle, index: int) -> Transform3D:
	return car.call(&"seat_transform", index)


func unlock(car: Vehicle) -> void:
	if car.has_method(&"unlock"):
		car.call(&"unlock")
	elif &"locked" in car:
		car.set(&"locked", false)


## Puts whoever drives out on the street. Returns the person when there is
## one to see.
func eject_driver(car: Vehicle) -> Node3D:
	if car.has_method(&"eject_driver"):
		return (
			car.call(&"eject_driver", player) if _wants_argument(car) else car.call(&"eject_driver")
		)
	var driver := car.get_driver()
	if driver == null or driver == player:
		return null
	var spot := car.exit()
	driver.global_position = spot
	driver.visible = true
	return driver


func _wants_argument(car: Vehicle) -> bool:
	return car.get_method_argument_count(&"eject_driver") > 0


## Theft only matters to the law when it is somebody else's vehicle.
func report_theft(car: Vehicle, occupied: bool, locked: bool) -> void:
	if car.player_owned or not (occupied or locked):
		return
	var severity := 2 if occupied else 1
	Events.crime_committed.emit(&"theft", car.global_position, severity, player)
	Events.danger_raised.emit(car.global_position, 12.0, 0.5 if occupied else 0.25)
	Game.add_stat(&"vehicles_taken")


## Takes the wheel now.
func take(car: Vehicle, index: int) -> void:
	current = car
	last = car
	seat = index
	car.enter(player)
	player.body.set_solid(false)
	player.velocity = Vector3.ZERO
	Events.player_entered_vehicle.emit(car)


## Hands the vehicle back and moves the player to a free spot beside it.
func release() -> Vehicle:
	var car := current
	var view := player.camera.on_screen()
	current = null
	if not is_instance_valid(car):
		player.body.set_solid(true)
		player.camera.make_current()
		return null
	var wanted := car.exit()
	player.global_position = _free_spot(car, wanted)
	player.body.set_solid(true)
	player.camera.make_current(view)
	Events.player_exited_vehicle.emit(car)
	return car


## The vehicle's own exit point first, then the other side, the ends, the
## roof. Everything is tested with the real body.
func _free_spot(car: Vehicle, wanted: Vector3) -> Vector3:
	var size := car.spec.size if car.spec != null else Vector3(1.9, 1.5, 4.3)
	var side := car.global_basis.x.normalized()
	var ahead := -car.global_basis.z.normalized()
	var base := car.global_position + Vector3.UP * 0.1
	var away := side * (size.x * 0.5 + 0.55)
	var candidates: Array[Vector3] = [
		wanted,
		base - away,
		base + away,
		base - away - ahead,
		base + away - ahead,
		base - ahead * (size.z * 0.5 + 0.6),
		base + ahead * (size.z * 0.5 + 0.6),
	]
	for candidate in candidates:
		var spot := _settle(candidate, car)
		if player.body.fits(spot, PlayerTuning.STAND_HEIGHT):
			return spot
	return car.global_position + Vector3.UP * (size.y + 0.1)


## Feet on whatever is below the candidate, within a door sill's height.
func _settle(at: Vector3, car: Vehicle) -> Vector3:
	var query := PhysicsRayQueryParameters3D.create(
		at + Vector3.UP * 1.0, at + Vector3.DOWN * 1.6, Layers.WORLD | Layers.PROP, [car.get_rid()]
	)
	var hit := player.get_world_3d().direct_space_state.intersect_ray(query)
	return at if hit.is_empty() else hit["position"] + Vector3.UP * 0.03
