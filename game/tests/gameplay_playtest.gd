extends SceneTree
## Plays the core loop with simulated input and checks real state: moving,
## climbing, swimming, driving, items, combat, going down and coming back,
## saving and loading. Ends with the measured feel numbers.
##   godot --headless --fixed-fps 60 --path game \
##       --script res://tests/gameplay_playtest.gd [-- --only=movement,items]
## Without --fixed-fps it runs in real time (about two minutes).

const TIMEOUT: float = 400.0
## Every script here gets run(driver, course).
const RUNS: Dictionary = {
	"movement": "res://tests/playtest/movement_run.gd",
	"camera": "res://tests/playtest/camera_run.gd",
	"water": "res://tests/playtest/water_run.gd",
	"vehicle": "res://tests/playtest/vehicle_run.gd",
	"items": "res://tests/playtest/items_run.gd",
	"combat": "res://tests/playtest/combat_run.gd",
	"npc": "res://tests/playtest/npc_run.gd",
	"gear": "res://tests/playtest/gear_run.gd",
	"status": "res://tests/playtest/status_run.gd",
	# Last: it replaces the course by the real game.
	"session": "res://tests/playtest/session_run.gd",
}

## Slow surveys, only when named.
const EXTRA: Dictionary = {"places": "res://tests/playtest/places_run.gd"}

var _elapsed: float = 0.0


func _initialize() -> void:
	_run.call_deferred()


func _process(delta: float) -> bool:
	_elapsed += delta
	if _elapsed > TIMEOUT:
		push_error("gameplay playtest: timed out")
		quit(1)
		return true
	return false


func _run() -> void:
	var log := TestErrorLog.start()
	# Autoloads exist only now, so everything that names them loads here.
	var driver: RefCounted = load("res://tests/playtest/driver.gd").new(self)
	var only: PackedStringArray = RUNS.keys()
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--only="):
			only = argument.trim_prefix("--only=").split(",")
	var course: Node3D = load("res://tests/playtest/course.gd").new()
	root.add_child(course)
	current_scene = course
	course.position = Vector3(0.0, 60.0, 0.0)
	course.call("build")
	var player: Node = load("res://characters/player/player.tscn").instantiate()
	course.add_child(player)
	driver.set("player", player)
	await physics_frame
	var runs := EXTRA.merged(RUNS)
	for id: String in runs:
		if id in only:
			print("playtest: ", id)
			await load(runs[id]).new().run(driver, course)
	driver.call("check", "no errors in the log", log.errors().is_empty(), log.errors().slice(0, 3))
	_report(driver)


func _report(driver: RefCounted) -> void:
	var numbers: Dictionary = driver.get("numbers")
	for id: String in numbers:
		print("  %-28s %s" % [id, numbers[id]])
	var failures: Array = driver.get("failures")
	print("gameplay playtest: %d passed, %d failed" % [driver.get("passed"), failures.size()])
	quit(0 if failures.is_empty() else 1)
