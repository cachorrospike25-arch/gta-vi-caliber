extends RefCounted
## Visits every hand-placed pickup in the real city and checks that it finds
## free ground. Slow, so it only runs when asked for (--only=places): run it
## after the map changes.

const Driver := preload("res://tests/playtest/driver.gd")
const Course := preload("res://tests/playtest/course.gd")
const WAIT_SECONDS: float = 6.0
## Further than this from the intended place it is worth a look.
const MOVED_FAR: float = 2.0

var _d: Driver


func run(driver: Driver, course: Course) -> void:
	_d = driver
	_d.release_all()
	_d.player = null
	course.queue_free()
	await _d.ticks(2)
	var main: Node = load("res://systems/main.tscn").instantiate()
	_d.tree.root.add_child(main)
	await _d.tree.process_frame
	main.call("start_session", true)
	for _i in 7200:
		if Game.is_playing():
			break
		await _d.tree.process_frame
	_d.player = Game.player
	_d.player.held = true
	var moved := PackedStringArray()
	for spot in PickupCatalog.spots():
		var offset := await _visit(spot)
		if offset > MOVED_FAR:
			moved.append("%s %.1f m" % [spot["uid"], offset])
	print("  moved aside: ", ", ".join(moved) if not moved.is_empty() else "none")
	_d.player.held = false
	main.call("end_session")
	await _d.ticks(2)
	main.queue_free()
	await _d.ticks(2)


## Returns how far from the intended place it settled.
func _visit(spot: Dictionary) -> float:
	var wanted: Vector3 = spot["position"]
	_d.player.teleport(wanted + Vector3.UP * 25.0, 0.0)
	await Game.world.prepare_area(wanted)
	var found := func() -> bool: return PickupManager.find(spot["uid"]) != null
	var is_there := await _d.until(found, WAIT_SECONDS)
	var where: String = MapLayout.region_at(wanted.x, wanted.z)["id"]
	_d.check("%s lies in the city" % spot["uid"], is_there, [spot["what"], wanted, where])
	if not is_there:
		return 0.0
	var at := PickupManager.find(spot["uid"]).global_position
	return Vector2(at.x - wanted.x, at.z - wanted.z).length()
