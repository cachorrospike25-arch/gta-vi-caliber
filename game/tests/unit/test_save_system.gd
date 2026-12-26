extends RefCounted


class Counter:
	extends RefCounted
	var value: int = 0

	func save_data() -> Dictionary:
		return {"value": value}

	func load_data(data: Dictionary) -> void:
		value = data["value"]


func _system() -> Node:
	return (Engine.get_main_loop() as SceneTree).root.get_node("SaveSystem")


func test_round_trip() -> bool:
	var counter := Counter.new()
	_system().register("t_counter", counter)
	counter.value = 41
	_system().save("unit_test")
	counter.value = 0
	var loaded: bool = _system().load_slot("unit_test")
	_system().unregister("t_counter")
	_system().delete_slot("unit_test")
	return loaded and counter.value == 41


func test_damaged_file_falls_back_to_backup() -> bool:
	var counter := Counter.new()
	_system().register("t_counter", counter)
	counter.value = 1
	_system().save("unit_bad")
	counter.value = 2
	_system().save("unit_bad")
	var file := FileAccess.open("user://saves/unit_bad.sav", FileAccess.WRITE)
	file.store_string("garbage garbage garbage garbage garbage garbage garbage")
	file.close()
	var loaded: bool = _system().load_slot("unit_bad")
	_system().unregister("t_counter")
	_system().delete_slot("unit_bad")
	return loaded and counter.value == 1
