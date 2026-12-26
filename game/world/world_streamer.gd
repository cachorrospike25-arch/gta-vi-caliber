class_name WorldStreamer
extends Node3D
## Keeps the island built around the focus. Worker threads turn tile plans
## into arrays; this node attaches them within a time budget per frame:
## whole shapes in a wide ring, street detail and collision in a small one.
##
## Public API: focus, prepare_area(), is_ready_at(), area_ready, stats().

signal area_ready(center: Vector3)

const BASE := BuildSink.Level.BASE
const NEAR := BuildSink.Level.NEAR
## Distance (m) from the focus to a tile's edge, per quality level.
const BASE_REACH: PackedFloat32Array = [260.0, 380.0, 520.0, 700.0]
const NEAR_REACH: PackedFloat32Array = [120.0, 150.0, 175.0, 200.0]
## Tiles stay this much longer before they are freed.
const KEEP: float = 70.0
const BUDGET_MS: float = 2.0
const LOADING_BUDGET_MS: float = 24.0
const PIN_SECONDS: float = 12.0
const PIN_REACH: float = 70.0

## Node whose surroundings stay loaded (player, vehicle, or free camera).
var focus: Node3D = null

var _states: Dictionary = {}
var _jobs: TileJobs = TileJobs.new()
## [state, level, step] waiting for main-thread time.
var _steps: Array = []
var _next_step: int = 0
## Areas asked for by prepare_area: [position, expiry in ms].
var _pins: Array = []
var _loading: int = 0
var _last_position: Vector3 = Vector3.INF
var _heading: Vector3 = Vector3.ZERO
var _since_plan: float = INF
var _queue: Array = []
var _lamps: LampPool = LampPool.new()
var _spent_ms: float = 0.0
var _worst_ms: float = 0.0


func _ready() -> void:
	add_to_group("world")
	MapLayout.ensure_built()
	RoadIndex.ensure_built()
	WorldMaterials.ensure_built()
	PropLibrary.ensure_built()
	add_child(_lamps)
	Game.world = self


func _exit_tree() -> void:
	_jobs.finish()
	WorldMaterials.clear_mask()


func _process(delta: float) -> void:
	var began := Time.get_ticks_usec()
	_track(delta)
	WorldMaterials.update(_view_position())
	_lamps.update(delta, _view_position(), _heading)
	_since_plan += delta
	if _since_plan > 0.25 or _loading > 0:
		_since_plan = 0.0
		_plan()
	for output in _jobs.collect():
		_attach(output)
	_start_jobs()
	_run_steps(LOADING_BUDGET_MS if _loading > 0 else BUDGET_MS)
	_spent_ms = (Time.get_ticks_usec() - began) / 1000.0
	if _loading == 0:
		_worst_ms = maxf(_worst_ms * 0.995, _spent_ms)


## Loads everything needed to stand at `position`; returns when solid.
func prepare_area(position: Vector3) -> void:
	var expiry := Time.get_ticks_msec() + int(PIN_SECONDS * 1000.0)
	_pins.append([position, expiry])
	_loading += 1
	_since_plan = INF
	while is_inside_tree() and not _is_area_done(position):
		await get_tree().process_frame
	_loading -= 1
	if not is_inside_tree():
		return
	await get_tree().physics_frame
	area_ready.emit(position)


## True when collision exists under `position` (spawners must check this).
func is_ready_at(position: Vector3) -> bool:
	var state: TileState = _states.get(MapLayout.tile_of(position.x, position.z))
	return state != null and state.is_ready(NEAR)


## Numbers for the debug overlay and the performance probe.
func stats() -> Dictionary:
	var base := 0
	var near := 0
	for state: TileState in _states.values():
		base += int(state.is_ready(BASE))
		near += int(state.is_ready(NEAR))
	return {
		"tiles": base,
		"near": near,
		"jobs": _jobs.running(),
		"queued": _queue.size(),
		"steps": _steps.size() - _next_step,
		"ms": _spent_ms,
		"worst_ms": _worst_ms,
	}


# --- what should exist -------------------------------------------------------


func _track(delta: float) -> void:
	if focus == null or not is_instance_valid(focus) or not focus.is_inside_tree():
		return
	var at := focus.global_position
	if _last_position != Vector3.INF and delta > 0.0:
		var moved := (at - _last_position) / delta
		if moved.length() < 120.0:
			_heading = _heading.lerp(moved, clampf(delta * 3.0, 0.0, 1.0))
		else:
			_heading = Vector3.ZERO
	_last_position = at


func _view_position() -> Vector3:
	var camera := get_viewport().get_camera_3d() if is_inside_tree() else null
	if camera != null:
		return camera.global_position
	return _last_position if _last_position != Vector3.INF else Vector3.ZERO


func _reach(level: BuildSink.Level) -> float:
	var quality := clampi(int(Settings.value(&"quality")), 0, 3)
	var scale := clampf(float(Settings.value(&"view_distance")), 0.5, 2.0)
	return BASE_REACH[quality] * scale if level == BASE else NEAR_REACH[quality]


func _plan() -> void:
	var now := Time.get_ticks_msec()
	_pins = _pins.filter(func(pin: Array) -> bool: return pin[1] > now)
	var centers: Array = []
	if _last_position != Vector3.INF:
		centers.append([_last_position, _reach(BASE), _reach(NEAR), _heading * 2.5])
	for pin: Array in _pins:
		centers.append([pin[0], PIN_REACH + 60.0, PIN_REACH, Vector3.ZERO])
	_queue.clear()
	var wanted: Dictionary = {}
	for center: Array in centers:
		_want_around(center, wanted)
	for tile: Vector2i in _states.keys():
		_retire(_states[tile], centers)
	_queue.sort_custom(func(a: Array, b: Array) -> bool: return a[2] < b[2])


func _want_around(center: Array, wanted: Dictionary) -> void:
	var at: Vector3 = center[0]
	var ahead: Vector3 = at + center[3]
	var reach: float = center[1]
	var low := MapLayout.tile_of(at.x - reach, at.z - reach)
	var high := MapLayout.tile_of(at.x + reach, at.z + reach)
	for x in range(low.x, high.x + 1):
		for z in range(low.y, high.y + 1):
			var tile := Vector2i(x, z)
			if not MapLayout.is_valid_tile(tile):
				continue
			var gap := _gap(tile, at)
			if gap > reach:
				continue
			var score := minf(gap, _gap(tile, ahead) + 15.0)
			for level: BuildSink.Level in [BASE, NEAR]:
				if level == NEAR and gap > float(center[2]):
					continue
				var state: TileState = _states.get(tile)
				if state != null and state.phases[level] != TileState.Phase.NONE:
					continue
				var key := Vector3i(x, z, level)
				if wanted.has(key):
					continue
				wanted[key] = true
				_queue.append([tile, level, score + (40.0 if level == NEAR else 0.0)])


## Distance from a point to the nearest edge of a tile, 0 inside it.
func _gap(tile: Vector2i, at: Vector3) -> float:
	var origin := MapLayout.tile_origin(tile)
	var dx := maxf(maxf(origin.x - at.x, at.x - origin.x - MapLayout.TILE), 0.0)
	var dz := maxf(maxf(origin.y - at.z, at.z - origin.y - MapLayout.TILE), 0.0)
	return sqrt(dx * dx + dz * dz)


func _state(tile: Vector2i) -> TileState:
	var state: TileState = _states.get(tile)
	if state == null:
		state = TileState.new()
		state.tile = tile
		_states[tile] = state
	return state


func _retire(state: TileState, centers: Array) -> void:
	for level: BuildSink.Level in [BASE, NEAR]:
		if state.phases[level] != TileState.Phase.READY:
			continue
		var is_kept := false
		for center: Array in centers:
			var reach: float = center[1] if level == BASE else center[2]
			if _gap(state.tile, center[0]) <= reach + KEEP:
				is_kept = true
				break
		if not is_kept:
			state.roots[level].queue_free()
			state.roots[level] = null
			state.phases[level] = TileState.Phase.NONE
			if level == BASE:
				WorldMaterials.set_resident(state.tile, false)
			else:
				_lamps.drop(state.tile)
			return
	if state.is_idle():
		_states.erase(state.tile)


func _is_area_done(position: Vector3) -> bool:
	var low := MapLayout.tile_of(position.x - PIN_REACH, position.z - PIN_REACH)
	var high := MapLayout.tile_of(position.x + PIN_REACH, position.z + PIN_REACH)
	for x in range(low.x, high.x + 1):
		for z in range(low.y, high.y + 1):
			var tile := Vector2i(x, z)
			if not MapLayout.is_valid_tile(tile) or _gap(tile, position) > PIN_REACH:
				continue
			var state: TileState = _states.get(tile)
			if state == null or not state.is_ready(NEAR) or not state.is_ready(BASE):
				return false
	return true


# --- building ----------------------------------------------------------------


func _start_jobs() -> void:
	var limit := maxi(OS.get_processor_count(), 2) if _loading > 0 else 2
	while _jobs.running() < limit and not _queue.is_empty():
		if _steps.size() - _next_step > 60 and _loading == 0:
			return
		var item: Array = _queue.pop_front()
		var state := _state(item[0])
		if state.phases[item[1]] != TileState.Phase.NONE:
			continue
		state.phases[item[1]] = TileState.Phase.WORKING
		_jobs.start(state.tile, item[1], _loading > 0)


func _attach(output: TileOutput) -> void:
	var state := _state(output.tile)
	var root := Node3D.new()
	root.name = (
		"%s_%d_%d" % ["Near" if output.level == NEAR else "Tile", output.tile.x, output.tile.y]
	)
	state.roots[output.level] = root
	state.phases[output.level] = TileState.Phase.ATTACHING
	add_child(root)
	for step in TileAttacher.steps(output, root):
		_steps.append([state, output.level, step])
	_steps.append([state, output.level, Callable()])
	if output.level == NEAR:
		_lamps.set_lamps(output.tile, output.lamps)


func _run_steps(budget_ms: float) -> void:
	var deadline := Time.get_ticks_usec() + int(budget_ms * 1000.0)
	while _next_step < _steps.size() and Time.get_ticks_usec() < deadline:
		var item: Array = _steps[_next_step]
		_next_step += 1
		var step: Callable = item[2]
		if step.is_valid():
			step.call()
			continue
		var state: TileState = item[0]
		state.phases[item[1]] = TileState.Phase.READY
		if item[1] == BASE:
			WorldMaterials.set_resident(state.tile, true)
	if _next_step >= _steps.size():
		_steps.clear()
		_next_step = 0
