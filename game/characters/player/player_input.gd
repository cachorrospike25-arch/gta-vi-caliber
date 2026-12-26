class_name PlayerInput
extends RefCounted
## What the player wants to do this physics tick. States, equipment and the
## camera read this object instead of `Input`, so control can be switched off
## in one place and a script (playtest, cutscene) can drive the character.

const SLOT_ACTIONS: Array[StringName] = [
	&"slot_1", &"slot_2", &"slot_3", &"slot_4", &"slot_5", &"slot_6", &"slot_7", &"slot_8"
]

## Left stick / WASD, y is -1 for forward. Length 0..1.
var move: Vector2 = Vector2.ZERO
var sprint: bool = false
var jump_pressed: bool = false
var jump_held: bool = false
var crouch_pressed: bool = false
var crouch_held: bool = false
var aim: bool = false
var fire_pressed: bool = false
var fire_held: bool = false
var reload_pressed: bool = false
var melee_pressed: bool = false
var interact_pressed: bool = false
var vehicle_pressed: bool = false
var quick_item_pressed: bool = false
var look_behind_pressed: bool = false
var look_behind_held: bool = false
var camera_mode_pressed: bool = false
## 0..7 when a quick slot key went down this tick, else -1.
var slot: int = -1
## +1 next item, -1 previous, 0 none.
var cycle: int = 0
## Crouch lasts while the key is down instead of switching on and off.
var holds_crouch: bool = false

var _aim_latched: bool = false
var _sprint_latched: bool = false


## A setting that an older settings file may not have.
static func pref(key: StringName, fallback: Variant) -> Variant:
	var value: Variant = Settings.value(key)
	return fallback if value == null else value


## Reads the Input singleton. With control off everything is neutral, so held
## keys never leak into a cutscene.
func poll(enabled: bool) -> void:
	if not enabled:
		clear()
		return
	move = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	_read_latches()
	holds_crouch = not pref(&"toggle_crouch", true)
	jump_pressed = Input.is_action_just_pressed("jump")
	jump_held = Input.is_action_pressed("jump")
	crouch_pressed = Input.is_action_just_pressed("crouch")
	crouch_held = Input.is_action_pressed("crouch")
	fire_pressed = Input.is_action_just_pressed("fire")
	fire_held = Input.is_action_pressed("fire")
	reload_pressed = Input.is_action_just_pressed("reload")
	melee_pressed = Input.is_action_just_pressed("melee")
	interact_pressed = Input.is_action_just_pressed("interact")
	vehicle_pressed = Input.is_action_just_pressed("enter_vehicle")
	quick_item_pressed = Input.is_action_just_pressed("use_quick_item")
	look_behind_pressed = Input.is_action_just_pressed("look_behind")
	look_behind_held = Input.is_action_pressed("look_behind")
	camera_mode_pressed = Input.is_action_just_pressed("camera_mode")
	slot = -1
	for index in SLOT_ACTIONS.size():
		if Input.is_action_just_pressed(SLOT_ACTIONS[index]):
			slot = index
	cycle = 0
	if Input.is_action_just_pressed("item_next"):
		cycle += 1
	if Input.is_action_just_pressed("item_previous"):
		cycle -= 1


## Sprint and aim either follow the key or switch on and off, by setting.
func _read_latches() -> void:
	sprint = Input.is_action_pressed("sprint")
	if pref(&"toggle_sprint", false):
		if Input.is_action_just_pressed("sprint"):
			_sprint_latched = not _sprint_latched
		if move.length() < 0.3:
			_sprint_latched = false
		sprint = _sprint_latched
	aim = Input.is_action_pressed("aim")
	if pref(&"toggle_aim", false):
		if Input.is_action_just_pressed("aim"):
			_aim_latched = not _aim_latched
		elif Input.is_action_just_pressed("sprint"):
			_aim_latched = false
		aim = _aim_latched


## Forgets switched-on aim and sprint (hands full, new situation).
func release_latches() -> void:
	_aim_latched = false
	_sprint_latched = false


func clear() -> void:
	release_latches()
	move = Vector2.ZERO
	sprint = false
	jump_pressed = false
	jump_held = false
	crouch_pressed = false
	crouch_held = false
	aim = false
	fire_pressed = false
	fire_held = false
	reload_pressed = false
	melee_pressed = false
	interact_pressed = false
	vehicle_pressed = false
	quick_item_pressed = false
	look_behind_pressed = false
	look_behind_held = false
	camera_mode_pressed = false
	slot = -1
	cycle = 0


func wants_to_move() -> bool:
	return not move.is_zero_approx()
