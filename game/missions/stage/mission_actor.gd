class_name MissionActor
extends RefCounted
## One person, vehicle or prop put in the world by a mission, an event or the
## police. It is data first: position and motion go on while nothing is
## loaded around it; a real node exists only near the player.

const SHOW_RANGE: float = 190.0
const HIDE_RANGE: float = 290.0
const PROMPT_RADIUS: float = 2.2

var id: StringName = &""
## Creation data, plain values only: the actor can be rebuilt from it.
var data: Dictionary = {}
var stage: MissionStage = null
var node: Node3D = null
var position: Vector3 = Vector3.ZERO
var yaw: float = 0.0
## Defeated, wrecked or used up.
var down: bool = false
var prompt_text: String = ""

var _prompt_call: Callable = Callable()
var _prompt: Interactable = null


func setup(new_id: StringName, new_data: Dictionary, owner_stage: MissionStage) -> void:
	id = new_id
	data = new_data
	stage = owner_stage
	if data.has("pos"):
		position = data["pos"]
		yaw = data.get("yaw", 0.0)
	else:
		var place := MissionPlace.resolve(data.get("at", ""))
		position = place.position
		yaw = place.yaw
	if data.has("face"):
		yaw = MissionPlace.yaw_toward(position, MissionPlace.resolve(data["face"]).position)
	_on_setup()


func is_live() -> bool:
	return is_instance_valid(node) and node.is_inside_tree()


func tick(delta: float) -> void:
	if node != null and not is_live():
		node = null
	if is_live():
		position = node.global_position
		_live_tick(delta)
	else:
		_far_tick(delta)


## Creates or frees the node depending on the distance to the player.
## Returns true when it did something expensive (the stage does one a tick).
func update_presence(focus: Vector3) -> bool:
	var gap := Vector2(position.x - focus.x, position.z - focus.z).length()
	if is_live():
		if gap > HIDE_RANGE and _may_hide():
			hide_node()
			return true
		return false
	if gap > SHOW_RANGE or not _may_show():
		return false
	if Game.world == null or not Game.world.is_ready_at(position):
		return false
	show_node()
	return true


func show_node() -> void:
	node = _create_node()
	if is_live() and not prompt_text.is_empty():
		_attach_prompt()


func hide_node() -> void:
	if is_live():
		position = node.global_position
		_before_free()
		node.queue_free()
	node = null
	_prompt = null


## Moves the actor at once, loaded or not.
func place(new_position: Vector3, new_yaw: float) -> void:
	position = new_position
	yaw = new_yaw
	if is_live():
		node.global_position = new_position
		node.rotation.y = new_yaw


func distance_to_hero() -> float:
	return position.distance_to(MissionHero.position())


# --- interaction ---------------------------------------------------------------


## Shows a prompt on the actor; `callback` runs when the player uses it.
func set_prompt(text: String, callback: Callable) -> void:
	prompt_text = text
	_prompt_call = callback
	if is_live():
		_attach_prompt()


func clear_prompt() -> void:
	prompt_text = ""
	_prompt_call = Callable()
	if is_instance_valid(_prompt):
		_prompt.queue_free()
	_prompt = null


## Same as the player pressing the interact key here (used by tests).
func press() -> void:
	if _prompt_call.is_valid():
		_prompt_call.call()


func _attach_prompt() -> void:
	if not is_instance_valid(_prompt):
		_prompt = Interactable.create(prompt_text, float(data.get("reach", PROMPT_RADIUS)))
		_prompt.priority = 5
		_prompt.position = Vector3.UP * 0.9
		_prompt.interacted.connect(func(_by: Node3D) -> void: press())
		node.add_child(_prompt)
	_prompt.prompt = prompt_text


# --- save ----------------------------------------------------------------------


func to_save() -> Dictionary:
	if is_live():
		position = node.global_position
	return {"id": id, "data": data, "pos": position, "yaw": yaw, "down": down}


func from_save(saved: Dictionary) -> void:
	position = saved["pos"]
	yaw = saved["yaw"]
	down = saved["down"]


# --- for subclasses --------------------------------------------------------------


func _on_setup() -> void:
	pass


func _create_node() -> Node3D:
	return null


func _before_free() -> void:
	pass


func _may_show() -> bool:
	return true


func _may_hide() -> bool:
	return true


func _live_tick(_delta: float) -> void:
	pass


func _far_tick(_delta: float) -> void:
	pass
