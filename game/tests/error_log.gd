class_name TestErrorLog
extends Logger
## Collects the errors printed during a test run, from any thread, so that a
## run whose log has script errors can never end green.
##   var log := TestErrorLog.start()   ...   log.errors()

var _mutex := Mutex.new()
var _script_errors: PackedStringArray = []
var _other_errors: PackedStringArray = []


static func start() -> TestErrorLog:
	var log := TestErrorLog.new()
	OS.add_logger(log)
	return log


## Script and shader errors: always bugs.
func script_errors() -> PackedStringArray:
	_mutex.lock()
	var copy := _script_errors.duplicate()
	_mutex.unlock()
	return copy


## Every error, including push_error() and engine errors.
func errors() -> PackedStringArray:
	var copy := script_errors()
	_mutex.lock()
	copy.append_array(_other_errors)
	_mutex.unlock()
	return copy


func _log_error(
	function: String,
	file: String,
	line: int,
	code: String,
	rationale: String,
	_editor_notify: bool,
	error_type: int,
	_backtraces: Array[ScriptBacktrace]
) -> void:
	if error_type == ERROR_TYPE_WARNING:
		return
	var text := "%s (%s:%d %s)" % [rationale if rationale != "" else code, file, line, function]
	_mutex.lock()
	if error_type == ERROR_TYPE_SCRIPT or error_type == ERROR_TYPE_SHADER:
		_script_errors.append(text)
	else:
		_other_errors.append(text)
	_mutex.unlock()
