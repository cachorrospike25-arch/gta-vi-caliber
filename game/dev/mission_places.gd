extends SceneTree
## Dev tool: visits every place the missions name and reports the ones that
## are inside something solid, in the sea by mistake or far from any road.
##   godot --headless --fixed-fps 60 --path game --script res://dev/mission_places.gd -- 0 2

const PLACE_KEYS: Array[String] = ["at", "to", "center", "route", "gates", "path"]

var _places: Dictionary = {}


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var shard := int(args[0]) if args.size() > 0 else 0
	var shards := int(args[1]) if args.size() > 1 else 1
	root.get_node("Missions").set("auto_start", false)
	root.get_node("SaveSystem").set("autosave_enabled", false)
	for mission: Dictionary in load("res://missions/core/mission_db.gd").call("all"):
		_gather(mission, String(mission["id"]), "")
	var main: Node = load("res://systems/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	main.call("start_session", true)
	var game := root.get_node("Game")
	while not game.call("is_playing"):
		await process_frame
	var player: CharacterBody3D = game.get("player")
	player.set("held", true)
	var names := _places.keys()
	names.sort()
	var bad := 0
	for i in names.size():
		if i % shards == shard and not await _visit(names[i], player, game.get("world")):
			bad += 1
	print("mission places: %d of %d look wrong" % [bad, names.size()])
	quit(0 if bad == 0 else 1)


func _gather(value: Variant, mission: String, key: String) -> void:
	if value is Dictionary:
		for name: Variant in value:
			_gather(value[name], mission, String(name))
	elif value is Array:
		for entry: Variant in value:
			_gather(entry, mission, key)
	elif value is String and key in PLACE_KEYS and value != "":
		_places[value] = _places.get(value, "") + " " + mission


func _visit(place: String, player: CharacterBody3D, world: Node) -> bool:
	var spot: RefCounted = load("res://missions/core/mission_place.gd").call("resolve", place)
	var at: Vector3 = spot.get("position")
	player.call("teleport", at + Vector3.UP * 0.4, 0.0)
	await world.call("prepare_area", at)
	for _i in 4:
		await physics_frame
	var space := player.get_world_3d().direct_space_state
	var ray := PhysicsRayQueryParameters3D.create(
		at + Vector3.UP * 1.6, at + Vector3.DOWN * 6.0, Layers.WORLD
	)
	var hit := space.intersect_ray(ray)
	var floor_y: float = hit["position"].y if not hit.is_empty() else NAN
	var body := CapsuleShape3D.new()
	body.radius = 0.35
	body.height = 1.3
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = body
	query.collision_mask = Layers.WORLD
	query.transform = Transform3D(
		Basis(), Vector3(at.x, (at.y if is_nan(floor_y) else floor_y) + 1.1, at.z)
	)
	var problem := ""
	if not space.intersect_shape(query, 1).is_empty():
		problem += " solid"
	if is_nan(floor_y) and not place.begins_with("sea"):
		problem += " no floor"
	elif at.y < -0.5 and not (place.begins_with("deep") or place.begins_with("shore")):
		problem += " under water"
	if absf(floor_y - at.y) > 1.0 and not (place.begins_with("sea") or place.begins_with("deep")):
		problem += " floor at %.1f, place at %.1f" % [floor_y, at.y]
	if problem != "":
		print("  %s (%s):%s %s" % [place, _places[place].strip_edges(), problem, at.round()])
	return problem == ""
