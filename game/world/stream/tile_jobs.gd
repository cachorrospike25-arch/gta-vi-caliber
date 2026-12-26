class_name TileJobs
extends RefCounted
## Runs tile builds on the engine's worker threads and hands finished
## outputs back to the main thread.

var _running: Dictionary = {}
var _finished: Array[TileOutput] = []
var _mutex: Mutex = Mutex.new()


func running() -> int:
	return _running.size()


## Starts one build. Urgent jobs may use every core (loading screens).
func start(tile: Vector2i, level: BuildSink.Level, urgent: bool) -> void:
	var key := Vector3i(tile.x, tile.y, level)
	_running[key] = WorkerThreadPool.add_task(_work.bind(tile, level), urgent, "world tile")


## Outputs finished since the last call. Main thread only.
func collect() -> Array[TileOutput]:
	_mutex.lock()
	var done := _finished
	_finished = []
	_mutex.unlock()
	for output in done:
		var key := Vector3i(output.tile.x, output.tile.y, output.level)
		WorkerThreadPool.wait_for_task_completion(_running[key])
		_running.erase(key)
	return done


## Blocks until every running job has ended (leaving the world).
func finish() -> void:
	for key: Vector3i in _running:
		WorkerThreadPool.wait_for_task_completion(_running[key])
	_running.clear()
	_finished.clear()


func _work(tile: Vector2i, level: BuildSink.Level) -> void:
	var output := TileBuilder.build(tile, level)
	_mutex.lock()
	_finished.append(output)
	_mutex.unlock()
