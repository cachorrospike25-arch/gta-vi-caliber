extends SceneTree
## Stands on a street with N stars and prints what the police do. Dev tool:
##   godot --headless --fixed-fps 60 --path game --script res://dev/police_soak.gd -- 2 70


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var stars := int(args[0]) if args.size() > 0 else 2
	var seconds := int(args[1]) if args.size() > 1 else 60
	root.get_node("Missions").set("auto_start", false)
	root.get_node("SaveSystem").set("autosave_enabled", false)
	var main: Node = load("res://systems/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	main.call("start_session", true)
	var game := root.get_node("Game")
	while not game.call("is_playing"):
		await process_frame
	var police := root.get_node("Police")
	var player: Node3D = game.get("player")
	for _i in 180:
		await physics_frame
	police.call("set_level", stars)
	for second in seconds:
		for _i in 60:
			await physics_frame
		if second % 4 != 0:
			continue
		var director: Node = root.find_child("PoliceDirector", true, false)
		if director == null:
			for node in root.find_children("*", "Node3D", true, false):
				if node.get_script() == load("res://police/police_director.gd"):
					director = node
		var lines: Array = []
		for patrol: Node in director.get("patrols"):
			var car: Node3D = patrol.get("car")
			var spots: Array = []
			for officer: Node3D in patrol.get("officers"):
				if is_instance_valid(officer):
					spots.append(
						"%.0f" % officer.global_position.distance_to(player.global_position)
					)
			lines.append(
				(
					"%s%.0fm %.0fkm/h of%s"
					% [
						"~" if patrol.get("is_cruising") else "!",
						car.global_position.distance_to(player.global_position),
						car.call("speed_kmh"),
						spots
					]
				)
			)
		print(
			(
				"%3d L%d %s hid%.0f hp%.0f $%d | %s"
				% [
					second,
					police.get("level"),
					police.get("state"),
					police.get("hidden_seconds"),
					player.get("health"),
					root.get_node("Economy").get("cash"),
					" / ".join(lines)
				]
			)
		)
	quit()
