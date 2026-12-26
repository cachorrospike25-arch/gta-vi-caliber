class_name PlayerInteraction
extends RefCounted
## Finds what the interact and vehicle keys would do right now and keeps the
## on-screen prompt up to date. Runs a few times per second, not every tick.

signal prompt_changed(text: String)

const SCAN_SECONDS: float = 0.1
## Arm's reach as a standing cylinder: a box on the floor counts like a shelf.
const REACH: float = 0.75
const REACH_HEIGHT: float = 1.8

var prompt: String = ""
## Which key the prompt belongs to: &"interact" or &"enter_vehicle".
var action: StringName = &"interact"
var candidate: Interactable = null
var vehicle: Vehicle = null

var _player: Player
var _timer: float = 0.0
var _query: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()


func _init(player: Player) -> void:
	_player = player
	var probe := CylinderShape3D.new()
	probe.radius = REACH
	probe.height = REACH_HEIGHT
	_query.shape = probe
	_query.collision_mask = Layers.INTERACTABLE
	_query.collide_with_areas = true
	_query.collide_with_bodies = false


func tick(delta: float) -> void:
	_timer -= delta
	if _timer <= 0.0:
		_timer = SCAN_SECONDS
		scan()
	if _player.input.interact_pressed:
		_use()
	elif _player.input.vehicle_pressed and _player.state.allows_interaction():
		_board()


func scan() -> void:
	candidate = null
	vehicle = null
	if _player.state.allows_interaction() and _player.is_control_enabled():
		candidate = _best_interactable()
		vehicle = _player.vehicles.nearest()
	var text := ""
	if candidate != null and (candidate.priority > 0 or vehicle == null):
		text = candidate.prompt
		action = &"interact"
	elif vehicle != null:
		text = _player.vehicles.prompt_for(vehicle)
		action = &"enter_vehicle"
	if text != prompt:
		prompt = text
		prompt_changed.emit(prompt)


func _best_interactable() -> Interactable:
	var chest := _player.global_position + Vector3.UP * 0.9
	_query.transform = Transform3D(Basis.IDENTITY, chest)
	var view := PlayerMotion.forward_of(_player.camera.yaw)
	var body := PlayerMotion.forward_of(_player.facing)
	var best: Interactable = null
	var best_score := -INF
	for hit in _player.get_world_3d().direct_space_state.intersect_shape(_query, 12):
		var item := hit["collider"] as Interactable
		if item == null or not item.enabled:
			continue
		var offset := item.global_position - chest
		var flat := Vector3(offset.x, 0.0, offset.z)
		var way := flat.normalized() if flat.length() > 0.25 else body
		var score := score_of(item.priority, offset.length(), view.dot(way), body.dot(way))
		if score > best_score:
			best_score = score
			best = item
	return best


## Priority decides first; then what is close and in front of the camera and
## of the body.
static func score_of(priority: int, distance: float, seen: float, faced: float) -> float:
	return float(priority) * 4.0 + seen * 1.4 + faced * 0.6 - distance


func _use() -> void:
	if candidate == null:
		return
	if not is_instance_valid(candidate) or not candidate.enabled:
		scan()
		return
	var target := candidate
	var offset := target.global_position - _player.global_position
	offset.y = 0.0
	if offset.length() > 0.4 and _player.state.id == &"ground":
		_player.facing = PlayerMotion.yaw_of(offset.normalized())
	_player.visual.play(&"pickup" if target is ItemPickup else &"interact")
	target.interact(_player)
	_timer = 0.0


func _board() -> void:
	var car := _player.vehicles.nearest()
	if car != null:
		_player.change_state(&"vehicle", {"vehicle": car})
		_timer = 0.0
