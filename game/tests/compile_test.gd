extends SceneTree
## Loads every script, scene, shader and resource of the game. A script that
## nothing references yet is otherwise never compiled, so its errors stay
## hidden until another module starts using it.
##   godot --headless --path game --script res://tests/compile_test.gd

const EXTENSIONS: PackedStringArray = ["gd", "tscn", "tres", "gdshader", "material"]
const SKIPPED: PackedStringArray = ["res://addons", "res://bin", "res://.godot"]


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var log := TestErrorLog.start()
	var failures: PackedStringArray = []
	var paths := _files("res://")
	for path in paths:
		var resource := load(path)
		if resource == null:
			failures.append("%s does not load" % path)
		elif resource is GDScript and (resource as GDScript).get_script_method_list().is_empty():
			if not (resource as GDScript).can_instantiate() and not _is_abstract(path):
				failures.append("%s does not compile" % path)
	for error in log.script_errors():
		failures.append(error)
	if failures.is_empty():
		print("compile test: OK (%d files)" % paths.size())
		quit(0)
		return
	for failure in failures:
		printerr("compile test: %s" % failure)
	print("compile test: FAILED (%d problems)" % failures.size())
	quit(1)


func _is_abstract(path: String) -> bool:
	return FileAccess.get_file_as_string(path).contains("@abstract")


func _files(folder: String) -> PackedStringArray:
	var found: PackedStringArray = []
	if folder.trim_suffix("/") in SKIPPED:
		return found
	for file in DirAccess.get_files_at(folder):
		if file.get_extension() in EXTENSIONS:
			found.append(folder.path_join(file))
	for child in DirAccess.get_directories_at(folder):
		found.append_array(_files(folder.path_join(child)))
	return found
