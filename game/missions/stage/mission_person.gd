class_name MissionPerson
extends MissionActor
## A person of the story. Data keys: cast (story id) or role + variant,
## at/pos, face, pose (idle action), hostile, tough (health multiplier).

enum Mode { STAND, WALK, FOLLOW, RIDE, FIGHT, FLEE }

const WALK_SPEED: float = 1.6
const RUN_SPEED: float = 4.6
const REPATH_SECONDS: float = 0.5

var mode: Mode = Mode.STAND
var speed: float = WALK_SPEED
## Vehicle this person rides in (mission vehicle) while mode is RIDE.
var carrier: MissionVehicle = null
## RIDE inside whatever the player drives.
var rides_with_hero: bool = false
var foe: MissionFoe = null

var _path: Array[Vector3] = []
var _loop: bool = false
var _path_index: int = 0
var _follow_gap: float = 2.5
var _repath: float = 0.0
var _paused: bool = false


func npc() -> Npc:
	return node as Npc


func profile() -> CharacterProfile:
	if data.has("cast"):
		return Cast.profile(data["cast"])
	return Cast.extra(data.get("role", &"civilian"), data.get("variant", hash(id) % 997))


func display_name() -> String:
	return Cast.display_name(data["cast"]) if data.has("cast") else data.get("name", "")


# --- orders --------------------------------------------------------------------


func stand() -> void:
	mode = Mode.STAND
	_path.clear()
	if is_live():
		npc().go_to(npc().global_position, 0.0)


## Walks through the points; with `loop` it patrols back and forth.
func walk(points: Array[Vector3], pace: float = WALK_SPEED, loop: bool = false) -> void:
	if points.is_empty():
		return
	_path = points.duplicate()
	_loop = loop
	_path_index = 0
	speed = pace
	_repath = 0.0
	_paused = false
	mode = Mode.WALK


func has_arrived() -> bool:
	return mode != Mode.WALK


## Waits in the middle of a walk; go_on() continues to the same point.
func pause() -> void:
	_paused = true
	if is_live():
		npc().go_to(npc().global_position, 0.0)


func go_on() -> void:
	_paused = false
	_repath = 0.0


## Keeps close to the player, rides along when they drive.
func follow(gap: float = 2.5) -> void:
	_follow_gap = gap
	mode = Mode.FOLLOW


func ride(car: MissionVehicle) -> void:
	carrier = car
	rides_with_hero = car == null
	mode = Mode.RIDE
	hide_node()


func get_out(beside: Vector3 = Vector3.INF) -> void:
	if mode != Mode.RIDE:
		return
	var from := carrier.position if carrier != null else MissionHero.position()
	position = beside if beside != Vector3.INF else from + Vector3(2.2, 0.0, 1.2)
	position.y = maxf(MapLayout.height_at(position.x, position.z), position.y - 1.0)
	carrier = null
	rides_with_hero = false
	mode = Mode.STAND


func fight(style: StringName = &"brawl") -> void:
	mode = Mode.FIGHT
	foe = MissionFoe.new(self, style)


## Gives up without a scratch: hands up, no longer a threat.
func surrender() -> void:
	down = true
	foe = null
	mode = Mode.STAND
	if is_live():
		NpcBridge.act(npc(), &"hands_up")


func run_away(from: Vector3) -> void:
	var away := (position - from).slide(Vector3.UP).normalized() * 70.0
	walk([MissionPlace.ground(position.x + away.x, position.z + away.z)], RUN_SPEED)
	mode = Mode.FLEE


func act(action: StringName) -> void:
	if is_live():
		NpcBridge.act(npc(), action)


func look_at_point(target: Vector3) -> void:
	yaw = MissionPlace.yaw_toward(position, target)
	if is_live():
		node.rotation.y = yaw


# --- node ----------------------------------------------------------------------


func _create_node() -> Node3D:
	if Game.population == null:
		return null
	var spawned := Game.population.spawn_persistent(profile(), _snap(position), yaw)
	if spawned == null:
		return null
	spawned.set_scripted(true)
	spawned.health *= float(data.get("tough", 1.0))
	spawned.downed.connect(_on_downed)
	if down:
		NpcBridge.act.call_deferred(spawned, &"hands_up")
	elif data.has("pose"):
		NpcBridge.act.call_deferred(spawned, data["pose"])
	_repath = 0.0
	return spawned


func _on_downed(_npc: Npc, _by: Node3D) -> void:
	down = true
	foe = null
	mode = Mode.STAND
	stage.actor_downed.emit(self)


func _may_show() -> bool:
	return mode != Mode.RIDE


func _live_tick(delta: float) -> void:
	yaw = node.rotation.y
	if down or _paused:
		return
	match mode:
		Mode.WALK, Mode.FLEE:
			_walk_live(delta)
		Mode.FOLLOW:
			_follow_live(delta)
		Mode.FIGHT:
			foe.tick(delta)


func _far_tick(delta: float) -> void:
	if _paused:
		return
	match mode:
		Mode.RIDE:
			position = MissionHero.position() if carrier == null else carrier.position
			if rides_with_hero and not MissionHero.is_driving():
				get_out()
				follow(_follow_gap)
		Mode.WALK, Mode.FLEE:
			if _path_index < _path.size():
				position = position.move_toward(_path[_path_index], speed * delta)
				_check_arrival(0.05)
		Mode.FOLLOW:
			var hero := MissionHero.position()
			if position.distance_to(hero) > _follow_gap:
				position = position.move_toward(hero, RUN_SPEED * 1.6 * delta)
			_board_with_hero()


func _walk_live(delta: float) -> void:
	if _path_index >= _path.size():
		return
	_repath -= delta
	if _repath <= 0.0:
		_repath = REPATH_SECONDS
		npc().go_to(_path[_path_index], speed)
	NpcBridge.move_stub(npc(), _path[_path_index], speed, delta)
	_check_arrival(1.3)


func _check_arrival(tolerance: float) -> void:
	var gap := position - _path[_path_index]
	if Vector2(gap.x, gap.z).length() > tolerance:
		return
	_path_index += 1
	_repath = 0.0
	if _path_index < _path.size():
		return
	if _loop:
		_path.reverse()
		_path_index = mini(1, _path.size() - 1)
	else:
		stand()


func _follow_live(delta: float) -> void:
	_board_with_hero()
	if not is_live():
		return
	var hero := MissionHero.position()
	var gap := position.distance_to(hero)
	_repath -= delta
	if gap < _follow_gap:
		return
	var pace := RUN_SPEED if gap > _follow_gap * 2.0 else WALK_SPEED * 1.4
	if _repath <= 0.0:
		_repath = REPATH_SECONDS
		npc().go_to(hero, pace)
	NpcBridge.move_stub(npc(), hero, pace, delta)
	# Never lost behind a fence: catches up when far and out of sight.
	if gap > 45.0:
		var behind := hero - MissionHero.facing() * 7.0
		place(_snap(MissionPlace.ground(behind.x, behind.z)), yaw)


## Gets in when the player is in a vehicle that stands still next to them.
func _board_with_hero() -> void:
	if MissionHero.is_driving() and MissionHero.speed() < 3.0:
		if position.distance_to(MissionHero.position()) < 9.0:
			ride(null)


## Real floor below the point: pavements and floors are above the terrain.
func _snap(point: Vector3) -> Vector3:
	if not stage.is_inside_tree():
		return point
	var from := point + Vector3.UP * 1.6
	var query := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 6.0, Layers.WORLD)
	var hit := stage.get_world_3d().direct_space_state.intersect_ray(query)
	return point if hit.is_empty() else hit["position"]


func to_save() -> Dictionary:
	var saved := super()
	saved["mode"] = mode
	saved["path"] = _path.duplicate()
	saved["loop"] = _loop
	saved["speed"] = speed
	saved["with_hero"] = rides_with_hero
	saved["carrier"] = carrier.id if carrier != null else &""
	return saved


func from_save(saved: Dictionary) -> void:
	super(saved)
	_path.assign(saved.get("path", []))
	_loop = saved.get("loop", false)
	speed = saved.get("speed", WALK_SPEED)
	mode = saved.get("mode", Mode.STAND)
	rides_with_hero = saved.get("with_hero", false)
	carrier = stage.find(saved.get("carrier", &"")) as MissionVehicle
	if mode == Mode.FIGHT and not down:
		fight()
