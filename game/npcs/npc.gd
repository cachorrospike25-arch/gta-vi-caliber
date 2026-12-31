class_name Npc
extends CharacterBody3D
## One inhabitant: strolls along the pavements, stops to chat or check the
## phone, runs from danger, stands up for themselves, falls and stays down.
## Groups "npcs" and "damageable". Missions and police steer the same body
## with set_scripted(), go_to() and rig actions.

signal downed(npc: Npc, by: Node3D)
signal arrived

const WALK_FAR: float = 48.0
const GRAVITY: float = 18.0
const REACH: float = 1.5
## Highest kerb a person steps onto without thinking.
const STEP_HEIGHT: float = 0.32
const BLOW: float = 6.0
const PAUSES: Array[StringName] = [&"phone_text", &"phone_call", &"arms_crossed", &"hands_behind"]
const SCREAMS: Array[String] = ["Socorro!", "Corre!", "Alguém chama a Guarda!", "Sai daqui!"]
const GRUMBLES: Array[String] = [
	"Olha por onde anda!", "Calma aí, meu amigo.", "Tá com pressa?", "Ei!"
]
const ANGER: Array[String] = ["Agora você vai ver!", "Mexeu com a pessoa errada!"]

var profile: CharacterProfile
var rig: CharacterRig
var health: float = 100.0
## &"wander", &"idle", &"talk", &"sit", &"shop", &"flee", &"cower",
## &"fight", &"held", &"downed", &"scripted"
var behaviour: StringName = &"wander"
## Distance to the player, kept by PopulationManager.
var distance: float = 0.0
## 0..1, share of people who hit back instead of running.
var courage: float = 0.2

var _walk: SidewalkWalk
var _pace: float = 1.35
var _target: Vector3 = Vector3.INF
var _speed: float = 0.0
var _moving: float = 0.0
var _wait: float = 0.0
var _mood_left: float = 0.0
var _enemy: Node3D = null
var _strike: float = 0.0
var _blocked: float = 0.0
## Seconds left of a sidestep around a post, and its angle.
var _detour: float = 0.0
var _detour_turn: float = 1.2
var _push: Vector3 = Vector3.ZERO
var _spoke: float = 0.0
var _dice: RandomNumberGenerator = RandomNumberGenerator.new()


static func create(new_profile: CharacterProfile) -> Npc:
	var npc := Npc.new()
	npc.profile = new_profile
	npc._dice.seed = hash([new_profile.face_seed, "npc"])
	npc._pace = npc._dice.randf_range(1.1, 1.6) * (1.0 - 0.25 * new_profile.age)
	npc.courage = npc._dice.randf()
	npc.rig = CharacterFactory.create(new_profile)
	npc.add_child(npc.rig)
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.3
	capsule.height = 1.78 * new_profile.height
	shape.shape = capsule
	shape.position.y = capsule.height * 0.5 + 0.02
	npc.add_child(shape)
	npc.collision_layer = Layers.NPC
	npc.collision_mask = Layers.WORLD | Layers.VEHICLE | Layers.PROP
	npc.floor_snap_length = 0.45
	npc.add_to_group("npcs")
	npc.add_to_group("damageable")
	return npc


## Makes this person stroll from where they stand.
func start_walk(walk: SidewalkWalk) -> void:
	_walk = walk
	behaviour = &"wander"
	_target = walk.advance()


## Stands for a while with an action (talk, listen, phone...).
func linger(action: StringName, seconds: float) -> void:
	behaviour = &"idle"
	_wait = seconds
	_target = Vector3.INF
	rig.play_action(action)


# --- orders ------------------------------------------------------------------


## Missions and police take manual control: disables autonomous behaviour.
func set_scripted(scripted: bool) -> void:
	behaviour = &"scripted" if scripted else &"wander"
	_target = Vector3.INF
	_speed = 0.0


## Walks or runs there in a straight line, sliding along obstacles.
func go_to(target: Vector3, speed: float = 1.5) -> void:
	_target = target if speed > 0.0 else Vector3.INF
	_speed = speed


## Caught in a net: stays on the spot for a while, then runs.
func immobilize(seconds: float) -> void:
	if health <= 0.0 or behaviour == &"scripted":
		return
	behaviour = &"held"
	_mood_left = seconds
	_target = Vector3.INF
	rig.play_action(&"cower")
	rig.set_expression(&"scared")


## Dazed by a shock or a loud buoy.
func stun(seconds: float) -> void:
	immobilize(seconds)


func say(text: String, seconds: float = 3.0) -> void:
	if distance < 12.0:
		Events.subtitle.emit("", text, seconds)
	rig.set_talking(true)
	get_tree().create_timer(minf(seconds, 2.0)).timeout.connect(_hush)


func _hush() -> void:
	if is_instance_valid(rig):
		rig.set_talking(false)


# --- things that happen to them -------------------------------------------------


## info keys: source (Node3D), kind (StringName), position, direction, speed.
func apply_damage(amount: float, info: Dictionary = {}) -> void:
	if health <= 0.0:
		return
	health = maxf(health - amount, 0.0)
	var way: Vector3 = info.get("direction", Vector3.ZERO)
	way.y = 0.0
	if info.get("kind") == &"vehicle":
		_push = way * clampf(float(info.get("speed", 6.0)) * 0.8, 2.0, 11.0)
	else:
		_push += way.normalized() * 1.8
	if health <= 0.0:
		_go_down(info.get("source"))
		return
	_voice(&"pain")
	rig.play_action(&"stumble" if amount > 24.0 else &"hit")
	rig.set_expression(&"pain")
	if behaviour != &"scripted":
		var source: Node3D = info.get("source")
		if courage > 0.72 and source != null and info.get("kind") == &"melee":
			_fight(source)
		else:
			flee_from(global_position - way * 3.0, 14.0)


## Someone ran into them.
func bump(push: Vector3) -> void:
	_push = push
	rig.play_action(&"stumble")
	if behaviour != &"scripted" and health > 0.0:
		_speak(GRUMBLES)


## Reacts to noise and violence nearby; intensity 0..1.
func frighten(at: Vector3, intensity: float) -> void:
	if health <= 0.0 or behaviour in [&"scripted", &"fight", &"cower", &"held"]:
		return
	if behaviour == &"flee":
		_mood_left = maxf(_mood_left, 6.0)
	elif intensity < 0.35:
		rig.look_at_point(at + Vector3.UP * 1.4)
		_mood_left = 3.0
	elif intensity > 0.8 and courage < 0.2 and global_position.distance_to(at) < 14.0:
		behaviour = &"cower"
		_mood_left = 8.0
		rig.play_action(&"cower")
		rig.set_expression(&"scared")
	else:
		flee_from(at, 8.0 + intensity * 8.0)


func flee_from(at: Vector3, seconds: float) -> void:
	behaviour = &"flee"
	_mood_left = seconds
	_speed = _dice.randf_range(4.2, 5.6)
	var away := (global_position - at).slide(Vector3.UP).normalized()
	if away == Vector3.ZERO:
		away = Vector3.FORWARD.rotated(Vector3.UP, _dice.randf() * TAU)
	_target = global_position + away * 60.0
	rig.play_action(&"flee")
	rig.set_expression(&"scared")
	if _dice.randf() < 0.3:
		_speak(SCREAMS, &"scared")


func _fight(enemy: Node3D) -> void:
	if behaviour != &"fight":
		_speak(ANGER)
	behaviour = &"fight"
	_enemy = enemy
	_mood_left = 18.0
	_strike = 0.5
	rig.set_expression(&"angry")


func _go_down(by: Node3D) -> void:
	behaviour = &"downed"
	_target = Vector3.INF
	rig.play_action(&"fall")
	rig.set_expression(&"pain")
	collision_layer = 0
	downed.emit(self, by)
	Events.npc_downed.emit(self, by)


func _voice(mood: StringName) -> void:
	Sound.voice(mood, profile.body == &"female", global_position + Vector3.UP * 1.6)


func _speak(lines: Array[String], mood: StringName = &"angry") -> void:
	if _spoke > 0.0:
		return
	_spoke = 6.0
	_voice(mood)
	say(lines[_dice.randi() % lines.size()], 2.4)


# --- every tick ------------------------------------------------------------------


func _physics_process(delta: float) -> void:
	_spoke = maxf(_spoke - delta, 0.0)
	match behaviour:
		&"wander":
			_wander(delta)
		&"idle":
			_wait -= delta
			if _wait <= 0.0:
				_resume()
		&"flee":
			_mood_left -= delta
			if _mood_left <= 0.0:
				_resume()
		&"cower", &"held":
			_mood_left -= delta
			if _mood_left <= 0.0:
				flee_from(global_position + basis.z * -2.0, 6.0)
		&"fight":
			_tick_fight(delta)
	_travel(delta)


func _wander(delta: float) -> void:
	# No city, no pavements to stroll along (test courses).
	if Game.world == null:
		return
	if _walk == null:
		_walk = SidewalkWalk.new(_dice)
		if not _walk.start_near(global_position):
			_walk = null
			linger(PAUSES[_dice.randi() % PAUSES.size()], 20.0)
			return
		_target = _walk.point()
	_speed = _pace
	if _mood_left > 0.0:
		_mood_left -= delta
		if _mood_left <= 0.0:
			rig.stop_looking()
	if _target == Vector3.INF:
		_target = _walk.advance()
		if _dice.randf() < 0.035:
			linger(PAUSES[_dice.randi() % PAUSES.size()], _dice.randf_range(6.0, 18.0))


func _resume() -> void:
	rig.stop_action()
	rig.set_expression(&"neutral")
	behaviour = &"wander"
	_enemy = null
	_mood_left = 0.0
	_walk = null
	_target = Vector3.INF


func _tick_fight(delta: float) -> void:
	_mood_left -= delta
	if _mood_left <= 0.0 or not is_instance_valid(_enemy):
		_resume()
		return
	var gap := _enemy.global_position - global_position
	_strike -= delta
	if gap.length() > REACH:
		go_to(_enemy.global_position, 4.2)
		return
	_target = Vector3.INF
	_face(gap, delta)
	if _strike <= 0.0:
		_strike = _dice.randf_range(1.0, 1.7)
		rig.play_action([&"punch", &"punch_left", &"kick"][_dice.randi() % 3])
		if _enemy.has_method(&"apply_damage"):
			var info := {"source": self, "kind": &"melee", "direction": gap.normalized()}
			_enemy.call(&"apply_damage", BLOW, info)


## Walks toward the target. Close to the player with real collision, further
## away along the pavement heights.
func _travel(delta: float) -> void:
	var wanted := Vector3.ZERO
	if _target != Vector3.INF:
		var way := _target - global_position
		way.y = 0.0
		if way.length() < 0.35 + _speed * 0.08:
			_target = Vector3.INF
			arrived.emit()
		else:
			if _detour > 0.0:
				_detour -= delta
				way = way.rotated(Vector3.UP, _detour_turn)
			wanted = way.normalized() * _speed
			_face(way, delta)
	_push = _push.move_toward(Vector3.ZERO, delta * 9.0)
	var near := distance < WALK_FAR or behaviour == &"scripted" or _push != Vector3.ZERO
	if near:
		_walk_solid(wanted, delta)
	elif wanted != Vector3.ZERO:
		global_position += wanted * delta
		global_position.y = move_toward(global_position.y, _target.y, delta * 1.5)
		_moving = _speed
	else:
		_moving = 0.0
	if health > 0.0:
		rig.set_locomotion(_moving, &"stand", 0.0)


func _walk_solid(wanted: Vector3, delta: float) -> void:
	var standing := wanted == Vector3.ZERO and _push == Vector3.ZERO
	if standing and is_on_floor():
		_moving = 0.0
		velocity = Vector3.ZERO
		return
	var now := Vector3(velocity.x, 0.0, velocity.z)
	now = now.move_toward(wanted + _push, delta * 14.0)
	velocity = Vector3(now.x, velocity.y - GRAVITY * delta, now.z)
	if is_on_floor():
		velocity.y = maxf(velocity.y, -1.0)
	elif Game.world != null and not Game.world.is_ready_at(global_position):
		velocity.y = 0.0
	move_and_slide()
	if is_on_wall() and wanted != Vector3.ZERO:
		_step_up(wanted.normalized())
	var real := get_real_velocity()
	_moving = Vector2(real.x, real.z).length()
	if wanted == Vector3.ZERO:
		return
	_blocked = _blocked + delta if _moving < _speed * 0.25 else 0.0
	if _blocked > (0.4 if behaviour == &"scripted" else 1.2):
		_blocked = 0.0
		_go_round()


## Kerbs and doorsteps: lifts the body when there is room above the edge.
func _step_up(way: Vector3) -> void:
	var raised := global_transform.translated(Vector3.UP * STEP_HEIGHT)
	if test_move(global_transform, Vector3.UP * STEP_HEIGHT) or test_move(raised, way * 0.2):
		return
	global_position += Vector3.UP * STEP_HEIGHT + way * 0.06


## Something is in the way: a side step, or the other direction.
func _go_round() -> void:
	if behaviour == &"wander" and _walk != null:
		_walk.offset = clampf(-_walk.offset + _dice.randf_range(-0.4, 0.4), -1.0, 1.0)
		if _dice.randf() < 0.5:
			_walk.turn_round()
		_target = _walk.advance()
	elif behaviour == &"flee":
		var turn := deg_to_rad(_dice.randf_range(60.0, 120.0) * (1 if _dice.randf() < 0.5 else -1))
		_target = global_position + (_target - global_position).rotated(Vector3.UP, turn)
	else:
		_detour = _dice.randf_range(0.5, 1.1)
		_detour_turn = -signf(_detour_turn) * _dice.randf_range(1.1, 1.9)


func _face(way: Vector3, delta: float) -> void:
	rotation.y = lerp_angle(rotation.y, atan2(-way.x, -way.z), 1.0 - exp(-9.0 * delta))
