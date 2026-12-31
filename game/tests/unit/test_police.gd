extends RefCounted
## Wanted levels: heat adds up to stars, hiding makes them go away.


func _police() -> Node:
	return (Engine.get_main_loop() as SceneTree).root.get_node("Police")


func test_heat_becomes_stars() -> bool:
	var police := _police()
	police.call("reset_state")
	police.call("add_heat", 1.0)
	var calm: int = police.get("level")
	police.call("add_heat", 1.5)
	var one: int = police.get("level")
	police.call("add_heat", 11.0)
	var three: int = police.get("level")
	police.call("clear")
	return calm == 0 and one == 1 and three == 3 and police.get("level") == 0


func test_hiding_ends_the_search() -> bool:
	var police := _police()
	police.call("reset_state")
	police.call("set_level", 1)
	for _i in 100:
		police.call("tick", 0.1)
	var searching: bool = police.get("state") == &"search" and police.get("level") == 1
	var progress: float = police.call("escape_progress")
	for _i in 300:
		police.call("tick", 0.1)
	return searching and progress > 0.1 and police.get("level") == 0


func test_being_seen_restarts_the_search() -> bool:
	var police := _police()
	police.call("reset_state")
	police.call("set_level", 2)
	for _i in 120:
		police.call("tick", 0.1)
	police.call("spotted", Vector3(5, 0, 5))
	var ok: bool = police.get("state") == &"pursuit" and police.get("hidden_seconds") == 0.0
	police.call("clear")
	return ok


func test_switched_off_police_forget() -> bool:
	var police := _police()
	police.call("set_level", 4)
	police.set("enabled", false)
	var ok: bool = police.get("level") == 0
	police.set("enabled", true)
	return ok
