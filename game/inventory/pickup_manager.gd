class_name PickupManager
extends Node3D
## Puts pickups and containers into the world around the player and remembers
## what was taken. One per session, a sibling of the player. Without a world
## (test scenes) it only looks after dropped items.

const SCAN_SECONDS: float = 0.4
## Short enough that nobody sprints over a pickup between two looks.
const UNDERFOOT_SECONDS: float = 0.1
const SPAWN_RANGE: float = 90.0
const FORGET_RANGE: float = 120.0
const AUTO_RANGE: float = 1.1
## Random finds are reshuffled every so many days.
const RESHUFFLE_DAYS: int = 2
## Hours after which random finds may be there again.
const RANDOM_HOURS: float = 48.0

static var _current: PickupManager = null

var _player: Player
var _spots: Array[Dictionary] = []
## uid -> spawned node
var _live: Dictionary = {}
## uid -> game hour when it may come back (INF = never)
var _taken: Dictionary = {}
var _random_tiles: Dictionary = {}
var _timer: float = 0.0
var _underfoot_timer: float = 0.0


## Called by the player when it enters the tree.
static func attach(player: Player) -> void:
	if is_instance_valid(_current) and _current.get_parent() == player.get_parent():
		_current._player = player
		return
	_current = PickupManager.new()
	_current.name = "Pickups"
	_current._player = player
	SaveSystem.register("pickups", _current)
	player.get_parent().add_child.call_deferred(_current)


## Drops something at the feet of the player, a step ahead.
static func drop(id: StringName, amount: int, by: Node3D) -> ItemPickup:
	var pickup := ItemPickup.place(id, amount)
	pickup.auto_collect = false
	by.get_parent().add_child(pickup)
	var at := by.global_position - by.global_basis.z * 0.9
	pickup.global_position = _ground_under(at + Vector3.UP, by, at)
	return pickup


static func _ground_under(from: Vector3, near: Node3D, fallback: Vector3) -> Vector3:
	var query := PhysicsRayQueryParameters3D.create(
		from, from + Vector3.DOWN * 5.0, Layers.WORLD | Layers.PROP
	)
	var hit := near.get_world_3d().direct_space_state.intersect_ray(query)
	return fallback if hit.is_empty() else hit["position"]


static func now() -> float:
	return float(Clock.day) * 24.0 + Clock.hour()


## Seen from outside: is this catalogue entry gone right now?
## The pickup or container standing at a spot right now, or null.
static func find(uid: StringName) -> Node3D:
	if not is_instance_valid(_current) or not is_instance_valid(_current._live.get(uid)):
		return null
	return _current._live[uid]


func is_taken(uid: StringName) -> bool:
	return float(_taken.get(uid, -INF)) > now()


func live_count() -> int:
	return _live.size()


func _physics_process(delta: float) -> void:
	if not is_instance_valid(_player):
		return
	_underfoot_timer -= delta
	if _underfoot_timer <= 0.0:
		_underfoot_timer = UNDERFOOT_SECONDS
		_collect_underfoot()
	_timer -= delta
	if _timer > 0.0:
		return
	_timer = SCAN_SECONDS
	if Game.world == null or Game.state == Game.State.LOADING:
		return
	if _spots.is_empty():
		_spots = PickupCatalog.spots()
	var centre := _player.global_position
	_drop_far(centre)
	_refresh_random(centre)
	for spot in _spots:
		if _wants(spot, centre):
			_spawn(spot)
			return
	for tile: Vector2i in _random_tiles:
		for spot: Dictionary in _random_tiles[tile]:
			if _wants(spot, centre):
				_spawn(spot)
				return


func _wants(spot: Dictionary, centre: Vector3) -> bool:
	var at: Vector3 = spot["position"]
	if Vector2(at.x - centre.x, at.z - centre.z).length_squared() > SPAWN_RANGE * SPAWN_RANGE:
		return false
	if _live.has(spot["uid"]) or spot.get("blocked", false) or is_taken(spot["uid"]):
		return false
	return Game.world.is_ready_at(at)


func _drop_far(centre: Vector3) -> void:
	for uid: StringName in _live.keys():
		var node := _live[uid] as Node3D if is_instance_valid(_live[uid]) else null
		if node == null:
			_live.erase(uid)
		elif node.global_position.distance_squared_to(centre) > FORGET_RANGE * FORGET_RANGE:
			node.queue_free()
			_live.erase(uid)


func _spawn(spot: Dictionary) -> void:
	var at := _settle(spot["position"])
	if at == Vector3.INF:
		# Something solid stands here; the spot stays out until next session.
		spot["blocked"] = true
		return
	var what: StringName = spot["what"]
	var uid: StringName = spot["uid"]
	if LootContainer.KINDS.has(what):
		var box := LootContainer.build(what, uid)
		add_child(box)
		box.global_position = at
		box.rotation.y = float(hash(uid) % 628) / 100.0
		box.opened.connect(func(_box: LootContainer) -> void: _remember(uid, spot["hours"]))
		_live[uid] = box
		return
	var pickup := ItemPickup.place(what, spot["quantity"], uid)
	add_child(pickup)
	pickup.global_position = at
	pickup.taken.connect(func(_pickup: ItemPickup) -> void: _remember(uid, spot["hours"]))
	_live[uid] = pickup


func _remember(uid: StringName, hours: float) -> void:
	_taken[uid] = INF if hours <= 0.0 else now() + hours


## Free ground near a wanted point, or INF. Roofs do not count: the ground
## has to be close to the terrain height.
func _settle(wanted: Vector3) -> Vector3:
	var space := get_world_3d().direct_space_state
	var probe := SphereShape3D.new()
	probe.radius = 0.32
	var room := PhysicsShapeQueryParameters3D.new()
	room.shape = probe
	room.collision_mask = Layers.SOLID
	for index in 13:
		var ring := 0.0 if index == 0 else (1.3 if index < 7 else 2.6)
		var angle := float(index) * TAU / 6.0
		var at := wanted + Vector3(cos(angle) * ring, 0.0, sin(angle) * ring)
		var ground := MapLayout.height_at(at.x, at.z)
		var query := PhysicsRayQueryParameters3D.create(
			Vector3(at.x, ground + 2.2, at.z), Vector3(at.x, ground - 3.0, at.z), Layers.WORLD
		)
		var hit := space.intersect_ray(query)
		if hit.is_empty() or hit["normal"].y < 0.75 or absf(hit["position"].y - ground) > 1.2:
			continue
		room.transform = Transform3D(Basis.IDENTITY, hit["position"] + Vector3.UP * 0.45)
		if space.intersect_shape(room, 1).is_empty():
			return hit["position"]
	return Vector3.INF


## Money and ammunition do not need a key press.
func _collect_underfoot() -> void:
	if not _player.state.allows_interaction():
		return
	for node in get_tree().get_nodes_in_group("auto_pickups"):
		var pickup := node as ItemPickup
		if pickup == null or not pickup.auto_collect:
			continue
		if pickup.global_position.distance_to(_player.global_position) < AUTO_RANGE:
			pickup.collect(_player)


# --- random finds ------------------------------------------------------------


func _refresh_random(centre: Vector3) -> void:
	var middle := MapLayout.tile_of(centre.x, centre.z)
	for tile: Vector2i in _random_tiles.keys():
		if absi(tile.x - middle.x) > 2 or absi(tile.y - middle.y) > 2:
			_random_tiles.erase(tile)
	for dx in range(-1, 2):
		for dz in range(-1, 2):
			var tile := middle + Vector2i(dx, dz)
			if MapLayout.is_valid_tile(tile) and not _random_tiles.has(tile):
				_random_tiles[tile] = random_spots(tile, Clock.day / RESHUFFLE_DAYS)
				return


## The same tile and period always give the same finds.
static func random_spots(tile: Vector2i, period: int) -> Array[Dictionary]:
	var random := RandomNumberGenerator.new()
	random.seed = hash([MapLayout.tile_seed(tile), period])
	var spots: Array[Dictionary] = []
	var edges := MapLayout.roads().edges_in_tile(tile)
	if edges.is_empty() or random.randf() > 0.55:
		return spots
	var edge: RoadEdge = MapLayout.roads().edges[edges[random.randi_range(0, edges.size() - 1)]]
	if edge.sidewalk <= 0.5 or edge.length < 40.0:
		return spots
	var side := 1 if random.randf() < 0.5 else -1
	var along := random.randf_range(16.0, edge.length - 16.0)
	var at := edge.sidewalk_point(side, along)
	var away := (at - edge.sample(along)).normalized()
	at += away * (edge.sidewalk * 0.5 - 0.5)
	var style: StringName = MapLayout.region_at(at.x, at.z).get("style", &"")
	var uid := StringName("find_%d_%d_%d" % [tile.x, tile.y, period])
	if PickupCatalog.RANDOM_BOX.has(style) and random.randf() < 0.3:
		spots.append(PickupCatalog._spot(uid, PickupCatalog.RANDOM_BOX[style], 1, at, RANDOM_HOURS))
		return spots
	var table := &"shore" if style == &"beach" else &"street"
	var loot := LootTable.roll(table, random)
	if not loot.is_empty():
		var entry := loot[0]
		spots.append(PickupCatalog._spot(uid, entry["id"], entry["quantity"], at, RANDOM_HOURS))
	return spots


# --- persistence -------------------------------------------------------------


func save_data() -> Dictionary:
	var kept := {}
	for uid: StringName in _taken:
		if is_taken(uid):
			kept[uid] = _taken[uid]
	return {"taken": kept}


func load_data(data: Dictionary) -> void:
	_taken = data.get("taken", {}).duplicate()
	for uid: StringName in _live.keys():
		if is_taken(uid) and is_instance_valid(_live[uid]):
			(_live[uid] as Node).queue_free()
			_live.erase(uid)


func _exit_tree() -> void:
	if _current == self:
		_current = null
