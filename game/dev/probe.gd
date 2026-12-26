extends Node
## Dev tool: starts a real session and travels fast along real roads in
## several districts, measuring what each frame costs on the main thread.
##   godot --headless --path game res://dev/probe.tscn -- [--speed=40]
##     [--seconds=6] [--legs=centro,serra]
## Under tools/shot.sh (SCENE=res://dev/probe.tscn) it also reports draw calls,
## primitives and video memory. Prints one row per leg.

const LEGS: Dictionary = {
	"centro": [Vector3(-600, 0, 700), Vector3(700, 0, 760)],
	"orla": [Vector3(1088, 0, 1650), Vector3(-1200, 0, 1900)],
	"porto": [Vector3(1400, 0, 1500), Vector3(2200, 0, 1000)],
	"aeroporto": [Vector3(1900, 0, 250), Vector3(2700, 0, 250)],
	"serra": [Vector3(0, 0, -640), Vector3(250, 0, -2600)],
	"campo": [Vector3(-2300, 0, -100), Vector3(-2550, 0, -2200)],
}
const TIMEOUT: float = 240.0


class Tick:
	extends Node
	## Two of these, first and last in the tree order of callbacks, bracket the
	## script work of every frame.
	var probe: Node
	var is_start: bool

	func _process(_delta: float) -> void:
		probe.call("mark", 0, is_start)

	func _physics_process(_delta: float) -> void:
		probe.call("mark", 1, is_start)


var _options: Dictionary = {"speed": "40", "seconds": "6", "legs": ""}
var _begin: PackedInt64Array = [0, 0]
var _costs: Array[PackedFloat32Array] = [PackedFloat32Array(), PackedFloat32Array()]
var _elapsed: float = 0.0


func _ready() -> void:
	for argument in OS.get_cmdline_user_args():
		var parts := argument.trim_prefix("--").split("=", true, 1)
		_options[parts[0]] = parts[1] if parts.size() > 1 else "1"
	for start: bool in [true, false]:
		var tick := Tick.new()
		tick.probe = self
		tick.is_start = start
		tick.process_priority = -100000 if start else 100000
		tick.process_physics_priority = tick.process_priority
		add_child(tick)
	Engine.max_fps = 60
	_run.call_deferred()


func _process(delta: float) -> void:
	_elapsed += delta
	if _elapsed > TIMEOUT:
		push_error("probe: timed out")
		get_tree().quit(1)


func mark(kind: int, is_start: bool) -> void:
	if is_start:
		_begin[kind] = Time.get_ticks_usec()
	elif _begin[kind] > 0:
		_costs[kind].append((Time.get_ticks_usec() - _begin[kind]) / 1000.0)


func _run() -> void:
	var main: Main = load("res://systems/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	var began := Time.get_ticks_msec()
	main.start_session(true)
	while not Game.is_playing():
		await get_tree().process_frame
	print("probe: session ready in %.1f s" % ((Time.get_ticks_msec() - began) / 1000.0))
	print(
		(
			"%-10s %6s | %-22s | %-22s | %7s %7s %8s | %6s %9s %7s"
			% [
				"trecho",
				"quadros",
				"_process ms md/p95/max",
				"_physics ms md/p95/max",
				"nos",
				"objetos",
				"mem MB",
				"draws",
				"triang.",
				"VRAM MB"
			]
		)
	)
	var wanted := String(_options["legs"]).split(",", false)
	for leg: String in LEGS:
		if wanted.is_empty() or leg in wanted:
			await _travel(leg, LEGS[leg][0], LEGS[leg][1])
	get_tree().quit()


func _travel(leg: String, from: Vector3, to: Vector3) -> void:
	var route := MapLayout.roads().find_route_points(from, to)
	if route.size() < 2:
		push_error("probe: no route for %s" % leg)
		return
	var player := Game.player
	player.set_control_enabled(false)
	player.teleport(route[0] + Vector3.UP, 0.0)
	await Game.world.prepare_area(route[0])
	for _i in 30:
		await get_tree().process_frame
	for samples in _costs:
		samples.clear()
	var peak: Dictionary = {}
	var travelled := 0.0
	var began := Time.get_ticks_msec()
	while Time.get_ticks_msec() - began < float(_options["seconds"]) * 1000.0:
		await get_tree().physics_frame
		travelled += float(_options["speed"]) / Engine.physics_ticks_per_second
		var spot := _along(route, travelled)
		player.global_position = spot + Vector3.UP * 0.6
		player.velocity = Vector3.ZERO
		_note_peaks(peak)
	print(
		(
			"%-10s %6d | %-22s | %-22s | %7d %7d %8.0f | %6d %9d %7.0f"
			% [
				leg,
				_costs[0].size(),
				_summary(_costs[0]),
				_summary(_costs[1]),
				peak.get("nodes", 0),
				peak.get("objects", 0),
				peak.get("memory", 0.0) / 1048576.0,
				peak.get("draws", 0),
				peak.get("triangles", 0),
				peak.get("video", 0.0) / 1048576.0
			]
		)
	)


func _note_peaks(peak: Dictionary) -> void:
	var monitors := {
		"nodes": Performance.OBJECT_NODE_COUNT,
		"objects": Performance.OBJECT_COUNT,
		"memory": Performance.MEMORY_STATIC,
		"draws": Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME,
		"triangles": Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME,
		"video": Performance.RENDER_VIDEO_MEM_USED,
	}
	for key: String in monitors:
		peak[key] = maxf(peak.get(key, 0.0), Performance.get_monitor(monitors[key]))


func _summary(samples: PackedFloat32Array) -> String:
	if samples.is_empty():
		return "-"
	var sorted := samples.duplicate()
	sorted.sort()
	var total := 0.0
	for value in sorted:
		total += value
	return (
		"%5.2f /%6.2f /%6.2f"
		% [total / sorted.size(), sorted[int((sorted.size() - 1) * 0.95)], sorted[-1]]
	)


func _along(route: PackedVector3Array, distance: float) -> Vector3:
	var left := distance
	for i in route.size() - 1:
		var step := route[i].distance_to(route[i + 1])
		if left <= step and step > 0.0:
			return route[i].lerp(route[i + 1], left / step)
		left -= step
	return route[-1]
