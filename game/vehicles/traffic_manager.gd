class_name TrafficManager
extends Node3D
## Every vehicle around the player that nobody placed by hand: traffic on the
## lanes, parked vehicles, and those other modules ask for.

const PARK_SECONDS: float = 0.25

var ambient: AmbientTraffic
var parked: ParkedCars

var _wait: float = 1.0
var _filled: bool = false


func _ready() -> void:
	Game.traffic = self
	ambient = AmbientTraffic.new(self)
	parked = ParkedCars.new(self, ambient.sim.map)
	Events.danger_raised.connect(_on_danger)


func _physics_process(delta: float) -> void:
	if Game.player == null or not Game.player.is_inside_tree():
		return
	var center: Vector3 = Game.player.global_position
	if not _filled:
		_filled = true
		ambient.fill(center)
	ambient.tick(delta, center)
	_wait -= delta
	if _wait <= 0.0:
		_wait = PARK_SECONDS
		parked.refresh(center)


## Spawns a vehicle the pool will not recycle (missions, garage, police).
func spawn_persistent(
	spec_id: StringName, position: Vector3, yaw: float = 0.0, custom: Dictionary = {}
) -> Vehicle:
	var vehicle := VehicleFactory.create(spec_id, custom)
	add_child(vehicle)
	vehicle.global_transform = Transform3D(Basis(Vector3.UP, yaw), position + Vector3.UP * 0.3)
	return vehicle


## Puts an AI at the wheel following roads to `target` (police, missions).
## style: &"calm", &"fast", &"chase". Returns the driver controller.
func drive_to(vehicle: Vehicle, target: Vector3, style: StringName = &"calm") -> Node:
	return RoadPilot.attach(vehicle, target, style)


## Removes ambient and parked vehicles near a point (mission staging).
func clear_area(center: Vector3, radius: float) -> void:
	ambient.clear(center, radius)
	parked.clear(center, radius)


func _on_danger(at: Vector3, radius: float, _intensity: float) -> void:
	ambient.scare(at, radius)
