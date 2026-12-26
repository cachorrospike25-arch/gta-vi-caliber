class_name Player
extends CharacterBody3D
## The protagonist's body. Owner: Gameplay.
##
## This node only wires parts together: PlayerInput (intent), one PlayerState
## at a time (movement), PlayerVitals (numbers), PlayerVisual (looks),
## OrbitCamera, EquipmentController (hands), PlayerInteraction and
## PlayerVehicles. The API for other modules is in docs/modules/gameplay.md.

signal interaction_prompt_changed(text: String)
signal state_changed(state: StringName)
## angle: where the damage came from relative to the camera; 0 = ahead,
## +PI/2 = right.
signal damaged(amount: float, angle: float)
signal low_health_changed(strength: float)
signal breath_changed(ratio: float)
signal photo_taken(photo: Dictionary)
signal respawning(place: String, fee: int)

const DEFAULT_LOOK: StringName = &"ravi"

var input: PlayerInput = PlayerInput.new()
var vitals: PlayerVitals = PlayerVitals.new()
var jump_clock: JumpClock = JumpClock.new()
var vehicles: PlayerVehicles
var body: PlayerBody
var interaction: PlayerInteraction
var impacts: VehicleImpact
var crowd: PlayerCrowd
var state: PlayerState

var health: float:
	get:
		return vitals.health
	set(value):
		vitals.health = clampf(value, 0.0, vitals.max_health)
		Events.player_health_changed.emit(vitals.health, vitals.max_health)
var max_health: float:
	get:
		return vitals.max_health
	set(value):
		vitals.max_health = maxf(value, 1.0)
var armor: float:
	get:
		return vitals.armor
	set(value):
		vitals.add_armor(value - vitals.armor)
var profile: CharacterProfile = CharacterFactory.named_profile(DEFAULT_LOOK):
	set(value):
		profile = value
		if is_node_ready():
			visual.rebuild(value)
## Current vehicle or null.
var vehicle: Vehicle:
	get:
		return vehicles.current if vehicles != null else null
var interaction_prompt: String:
	get:
		return interaction.prompt if interaction != null else ""
var interaction_action: StringName:
	get:
		return interaction.action if interaction != null else &"interact"
## Yaw the body looks at. The camera has its own.
var facing: float = 0.0
## Metres of water above the feet, refreshed every tick (-INF when dry).
var water_depth: float = -INF
## 0..1 while a timed action runs (picking a lock); the HUD draws a ring.
var action_progress: float = 0.0
## Frozen in place by the respawn flow while the world streams in.
var held: bool = false
var invulnerable: bool = false

var _control_enabled: bool = true
var _states: Dictionary = {}
var _snap_pending: bool = false
var _walked: float = 0.0
var _rescue_timer: float = 0.0
## set_profile() already rebuilt the body; its own event must not repeat it.
var _dressing: bool = false

@onready var camera: OrbitCamera = $CameraRig
@onready var visual: PlayerVisual = $Visual
@onready var equipment: EquipmentController = $Equipment


func _ready() -> void:
	add_to_group("damageable")
	vehicles = PlayerVehicles.new(self)
	body = PlayerBody.new(self, $Collision)
	interaction = PlayerInteraction.new(self)
	impacts = VehicleImpact.new(self)
	crowd = PlayerCrowd.new(self)
	body.set_solid(true)
	_build_states()
	visual.setup(self)
	visual.rebuild(profile)
	equipment.setup(self)
	camera.setup(self)
	_connect_signals()
	Game.player = self
	SaveSystem.register("player", self)
	PickupManager.attach(self)
	Events.player_spawned.emit(self)


func _build_states() -> void:
	_states = {
		&"ground": PlayerGroundState.new(self, &"ground"),
		&"air": PlayerAirState.new(self, &"air"),
		&"slide": PlayerSlideState.new(self, &"slide"),
		&"ledge": PlayerLedgeState.new(self, &"ledge"),
		&"ladder": PlayerLadderState.new(self, &"ladder"),
		&"swim": PlayerSwimState.new(self, &"swim"),
		&"glide": PlayerGlideState.new(self, &"glide"),
		&"dodge": PlayerDodgeState.new(self, &"dodge"),
		&"knock": PlayerKnockState.new(self, &"knock"),
		&"vehicle": PlayerVehicleState.new(self, &"vehicle"),
		&"downed": PlayerDownedState.new(self, &"downed"),
	}
	state = _states[&"ground"]


func _connect_signals() -> void:
	vitals.health_changed.connect(_on_health_changed)
	vitals.armor_changed.connect(func() -> void: Events.player_armor_changed.emit(vitals.armor))
	vitals.stamina_changed.connect(
		func(ratio: float) -> void: Events.player_stamina_changed.emit(ratio)
	)
	vitals.breath_changed.connect(func(ratio: float) -> void: breath_changed.emit(ratio))
	vitals.ran_out.connect(_on_ran_out)
	interaction.prompt_changed.connect(
		func(text: String) -> void: interaction_prompt_changed.emit(text)
	)
	Events.outfit_changed.connect(_on_outfit_changed)
	Events.vehicle_destroyed.connect(_on_vehicle_destroyed)


func _physics_process(delta: float) -> void:
	if _is_frozen():
		velocity = Vector3.ZERO
		visual.after_tick(delta)
		return
	if _snap_pending:
		snap_to_ground()
	input.poll(_control_enabled)
	water_depth = WaterProbe.depth_at(global_position)
	jump_clock.tick(delta, is_on_floor(), input.jump_pressed)
	state.tick(delta)
	if state.id == &"ground":
		crowd.tick()
	impacts.tick(delta)
	var resting := velocity.length_squared() < 9.0
	vitals.tick(delta, _is_submerged(), resting)
	interaction.tick(delta)
	equipment.tick(delta)
	_track_distance(delta)
	_rescue(delta)
	visual.after_tick(delta)


## True while there is no world to stand on yet.
func _is_frozen() -> bool:
	if held or Game.state == Game.State.LOADING:
		return true
	if Game.world == null or vehicle != null or is_on_floor() or water_depth > 0.5:
		return false
	return not Game.world.is_ready_at(global_position)


## Leaves the current state and enters another; args go to its enter().
func change_state(next: StringName, args: Dictionary = {}) -> void:
	if health <= 0.0 and next != &"downed":
		return
	var previous := state
	previous.exit(next)
	state = _states[next]
	state.enter(previous.id, args)
	state_changed.emit(next)


func state_id() -> StringName:
	return state.id


# --- damage ------------------------------------------------------------------


## info keys: source (Node3D), kind, position, direction.
func apply_damage(amount: float, info: Dictionary = {}) -> void:
	if health <= 0.0 or amount <= 0.0 or invulnerable:
		return
	if state is PlayerDodgeState and (state as PlayerDodgeState).is_safe():
		return
	var kind: StringName = info.get("kind", &"unknown")
	amount = equipment.reduce_damage(amount, info)
	var lost := vitals.hurt(amount, kind)
	if kind != &"drown":
		_react_to_hit(amount, kind, info)
	if lost > 0.0:
		Game.add_stat(&"damage_taken", lost)


func _react_to_hit(amount: float, kind: StringName, info: Dictionary) -> void:
	damaged.emit(amount, _damage_angle(info))
	camera.shake(clampf(amount / 45.0, 0.08, 0.6))
	if health <= 0.0 or kind == &"fall":
		return
	visual.express(&"pain")
	if amount > 6.0 and state.allows_equipment() and not equipment.is_busy():
		visual.play(&"hit")


## Screen direction of an attack, for the HUD's damage arc.
func _damage_angle(info: Dictionary) -> float:
	var toward := Vector3.ZERO
	var source: Variant = info.get("source")
	if is_instance_valid(source) and source is Node3D and source != self:
		toward = (source as Node3D).global_position - global_position
	elif info.has("direction"):
		toward = -(info["direction"] as Vector3)
	return PlayerMotion.screen_angle(camera.yaw, toward)


func heal(amount: float) -> void:
	vitals.heal(amount)


## Full tumble, thrown with `push`.
func knock_down(push: Vector3) -> void:
	if state.id not in [&"vehicle", &"downed"]:
		change_state(&"knock", {"velocity": push})


# --- queries -----------------------------------------------------------------


func is_in_vehicle() -> bool:
	return vehicle != null


func is_down() -> bool:
	return health <= 0.0


func is_crouching() -> bool:
	return state is PlayerGroundState and (state as PlayerGroundState).crouching


func is_swimming() -> bool:
	return state.id == &"swim"


func is_control_enabled() -> bool:
	return _control_enabled


func _is_submerged() -> bool:
	return state is PlayerSwimState and (state as PlayerSwimState).is_submerged()


## Distance at which somebody would hear the player now.
func noise_radius() -> float:
	if is_in_vehicle():
		return 30.0
	var speed := Vector2(velocity.x, velocity.z).length()
	if speed < 0.4:
		return 1.0
	if is_crouching():
		return 2.0
	return lerpf(4.0, 14.0, clampf(speed / PlayerTuning.SPRINT_SPEED, 0.0, 1.0))


## Injuries and heavy gear slow the player a little.
func speed_scale() -> float:
	var hurt := 0.88 if health < max_health * 0.2 else 1.0
	return hurt * equipment.speed_scale() * crowd.drag


func eye_position() -> Vector3:
	return global_position + Vector3.UP * (body.height() - 0.16)


func turn_toward(yaw: float, rate: float, delta: float) -> void:
	facing = rotate_toward(facing, yaw, rate * delta)
	rotation.y = facing


# --- session -----------------------------------------------------------------


## Cuts player input. The body keeps obeying physics.
func set_control_enabled(enabled: bool) -> void:
	_control_enabled = enabled
	if not enabled:
		input.clear()


## Safe at any time, even before the node entered the tree.
func teleport(destination: Vector3, yaw: float = 0.0) -> void:
	velocity = Vector3.ZERO
	facing = yaw
	if not is_inside_tree():
		position = destination
		rotation.y = yaw
		return
	if vehicle != null:
		change_state(&"ground")
	global_position = destination
	rotation.y = yaw
	water_depth = -INF
	camera.look(yaw, -0.12)
	visual.jump_to_body()
	camera.snap()


## Drops onto the collision below (after streaming finished).
func snap_to_ground() -> void:
	if not is_inside_tree():
		_snap_pending = true
		return
	_snap_pending = false
	var hit := _ground_ray(global_position + Vector3.UP * 1.2)
	if hit.is_empty():
		hit = _ground_ray(global_position + Vector3.UP * 30.0)
	if hit.is_empty():
		return
	global_position = hit["position"] + Vector3.UP * 0.01
	visual.jump_to_body()
	camera.snap()


func _ground_ray(from: Vector3) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(
		from, from + Vector3.DOWN * 80.0, Layers.WORLD | Layers.PROP
	)
	return get_world_3d().direct_space_state.intersect_ray(query)


func enter_vehicle(car: Vehicle, seat: int = 0) -> void:
	if car != null and vehicle != car and health > 0.0:
		change_state(&"vehicle", {"vehicle": car, "seat": seat, "instant": true})


func leave_vehicle() -> void:
	if vehicle != null:
		(state as PlayerVehicleState).step_out()


func set_profile(new_profile: CharacterProfile) -> void:
	profile = new_profile
	_dressing = true
	Events.outfit_changed.emit(new_profile.outfit)
	_dressing = false


func set_outfit(outfit: Dictionary) -> void:
	Events.outfit_changed.emit(outfit)


func save_data() -> Dictionary:
	var at := vehicle.global_position if vehicle != null else global_position
	var data := vitals.to_dict()
	data["position"] = at
	data["yaw"] = camera.yaw
	data["profile"] = profile.to_dict()
	return data


func load_data(data: Dictionary) -> void:
	teleport(data.get("position", global_position), data.get("yaw", 0.0))
	vitals.from_dict(data)
	if data.has("profile"):
		profile = CharacterProfile.from_dict(data["profile"])


# --- reactions ---------------------------------------------------------------


func _on_health_changed() -> void:
	Events.player_health_changed.emit(vitals.health, vitals.max_health)
	low_health_changed.emit(vitals.low_health_strength())


func _on_ran_out(cause: StringName) -> void:
	if state.id != &"downed":
		change_state(&"downed", {"velocity": velocity})
		Events.player_downed.emit(cause)


func _on_outfit_changed(outfit: Dictionary) -> void:
	if _dressing:
		return
	profile.outfit = outfit
	visual.rebuild(profile)


func _on_vehicle_destroyed(wreck: Node3D) -> void:
	if wreck != vehicle or vehicle == null:
		return
	var push := vehicle.linear_velocity * 0.6 + Vector3.UP * 5.0
	vehicles.release()
	change_state(&"knock", {"velocity": push})
	apply_damage(40.0, {"kind": &"explosion", "source": wreck})


func _track_distance(delta: float) -> void:
	var step := velocity.length() * delta
	if is_in_vehicle():
		return
	if state.id in [&"ground", &"swim"] and step > 0.005:
		_walked += step
	if _walked >= 10.0:
		var key := &"distance_swum" if state.id == &"swim" else &"distance_walked"
		Game.add_stat(key, _walked)
		_walked = 0.0


## Last resort against falling out of the world.
func _rescue(delta: float) -> void:
	_rescue_timer -= delta
	if _rescue_timer > 0.0 or is_in_vehicle() or is_on_floor():
		return
	_rescue_timer = 0.5
	if Game.world == null:
		if global_position.y < -40.0:
			teleport(Vector3(global_position.x, 3.0, global_position.z), camera.yaw)
		return
	var ground := MapLayout.height_at(global_position.x, global_position.z)
	if global_position.y < ground - 12.0:
		push_warning("player fell through the world at %s" % global_position)
		teleport(Vector3(global_position.x, ground + 1.0, global_position.z), camera.yaw)
		snap_to_ground()


func _unhandled_input(event: InputEvent) -> void:
	# Test scenes have no menu to free the mouse.
	if Game.state == Game.State.MENU and event.is_action_pressed("ui_cancel"):
		var captured := Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if captured else Input.MOUSE_MODE_CAPTURED
