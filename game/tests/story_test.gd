extends SceneTree
## Plays every mission from start to finish in the real game: the bot takes
## each step the way a player would (goes there, uses, chooses), and every
## mission has to end by itself. Two shards take different story choices.
##   godot --headless --fixed-fps 60 --path game --script res://tests/story_test.gd -- 0

const TIMEOUT_FRAMES: int = 60 * 150
## Physics frames between two moves of the bot.
const PACE: int = 12

var _missions: Node
var _game: Node
var _shard: int = 0
var _failures: int = 0
var _log: TestErrorLog


func _initialize() -> void:
	_log = TestErrorLog.start()
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	_shard = int(args[0]) if args.size() > 0 else 0
	var only := args[1] if args.size() > 1 else ""
	_missions = root.get_node("Missions")
	_game = root.get_node("Game")
	_missions.set("auto_start", false)
	root.get_node("SaveSystem").set("autosave_enabled", false)
	var main: Node = load("res://systems/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	main.call("start_session", true)
	while not _game.call("is_playing"):
		await process_frame
	for _i in 60:
		await physics_frame
	_game.get("player").set("invulnerable", true)
	for mission: Dictionary in load("res://missions/core/mission_db.gd").call("all"):
		var id: StringName = mission["id"]
		if only != "" and String(id) != only:
			(_missions.get("completed") as Array).append(id)
			continue
		await _play(id)
	main.call("end_session")
	await process_frame
	var errors := _log.errors()
	for i in mini(errors.size(), 12):
		print("  error: %s" % errors[i])
	print("story test %d: %d failed, %d errors" % [_shard, _failures, errors.size()])
	quit(0 if _failures == 0 and errors.is_empty() else 1)


func _play(id: StringName) -> void:
	if not _missions.call("can_start", id):
		_fail(id, "cannot start")
		return
	_missions.call("start", id)
	var frames := 0
	var last := -1
	while _missions.get("active") == id:
		await physics_frame
		frames += 1
		var run: RefCounted = _missions.get("run")
		if run == null:
			continue
		if int(run.get("index")) != last:
			last = run.get("index")
		if int(run.get("state")) == 1:
			_fail(id, "step %d failed: %s" % [last, run.get("fail_reason")])
			_missions.call("abandon")
			return
		if frames > TIMEOUT_FRAMES:
			var step: RefCounted = run.get("step")
			var what := str(step.get("data")).left(160) if step != null else "?"
			_fail(id, "stuck in step %d: %s" % [last, what])
			_missions.call("abandon")
			return
		if frames % 600 == 0:
			_report(run)
		if frames % PACE == 0:
			_move(run)
	if not _missions.call("is_completed", id):
		_fail(id, "ended without completing")
		return
	print("  ok   %s (%.0f s)" % [id, frames / 60.0])


## Where everybody is, for steps that take long.
func _report(run: RefCounted) -> void:
	if not OS.is_stdout_verbose() and "trace" not in OS.get_cmdline_user_args():
		return
	var actors: Dictionary = run.get("stage").get("actors")
	var line := (
		"    step %d hero %s"
		% [run.get("index"), (_game.get("player") as Node3D).global_position.round()]
	)
	for id: StringName in actors:
		line += " %s %s" % [id, (actors[id].get("position") as Vector3).round()]
	print(line)


func _move(run: RefCounted) -> void:
	var dialogue: Object = _missions.get("dialogue")
	if dialogue.get("active"):
		var choices: Array = dialogue.get("choices")
		if choices.is_empty():
			dialogue.call("skip")
		else:
			dialogue.call("choose", mini(_shard, choices.size() - 1))
		return
	var step: RefCounted = run.get("step")
	if step != null and not run.get("stage").get("busy"):
		step.call("autoplay", PACE / 60.0)


func _fail(id: StringName, why: String) -> void:
	_failures += 1
	print("  FAIL %s: %s" % [id, why])
