extends SceneTree
## Boots the real game (main scene, new session) headless and checks that a
## playable session comes up, then saves, ends it and continues from the save.
##   godot --headless --path game --script res://tests/session_test.gd

const TIMEOUT: float = 120.0

var _elapsed: float = 0.0
var _log: TestErrorLog


func _initialize() -> void:
	_log = TestErrorLog.start()
	_run.call_deferred()


func _process(delta: float) -> bool:
	_elapsed += delta
	if _elapsed > TIMEOUT:
		push_error("session test: timed out")
		quit(1)
		return true
	return false


func _run() -> void:
	var game: Node = root.get_node("Game")
	var main: Node = load("res://systems/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	main.call("start_session", true)
	if not await _wait_playing(game):
		return
	for _i in 60:
		await physics_frame
	var player: CharacterBody3D = game.get("player")
	if not player.is_on_floor():
		_fail("player is not standing on the ground (y %.1f)" % player.global_position.y)
		return
	var position := player.global_position
	main.call("end_session")
	await process_frame
	await process_frame
	main.call("start_session", false)
	if not await _wait_playing(game):
		return
	player = game.get("player")
	if player.global_position.distance_to(position) > 2.0:
		_fail("continue did not restore the position")
		return
	main.call("end_session")
	for _i in 6:
		await process_frame
	# 3D nodes that outlive the session crash the exported game when it closes.
	for id in Node.get_orphan_node_ids():
		var left := instance_from_id(id)
		if left is Node3D and (left as Node3D).get_parent() == null:
			_fail("%s was left behind" % left)
			return
	if not _log.errors().is_empty():
		_fail("%d errors in the log, first: %s" % [_log.errors().size(), _log.errors()[0]])
		return
	print("session test: OK (%.1f s)" % _elapsed)
	quit(0)


func _wait_playing(game: Node) -> bool:
	while not game.call("is_playing"):
		if _elapsed > TIMEOUT:
			return false
		await process_frame
	return true


func _fail(message: String) -> void:
	push_error("session test: %s" % message)
	quit(1)
