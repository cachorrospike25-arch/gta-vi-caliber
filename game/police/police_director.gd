class_name PoliceDirector
extends Node3D
## Decides how many patrols are on the street and where they come from: one
## cruises in quiet times, more answer as the stars rise.

const UNITS: Array[int] = [1, 2, 3, 4, 5, 6]
const NEAR: float = 85.0
const FAR: float = 190.0
const FORGET: float = 320.0
const STUCK_SECONDS: float = 10.0
## Seconds between arrivals, by level.
const ARRIVAL: Array[float] = [20.0, 5.0, 4.5, 4.0, 3.5, 3.0]

var patrols: Array[Patrol] = []

var _wait: float = 6.0
var _tidy_left: float = 1.0
var _dice: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	_dice.randomize()
	Events.wanted_level_changed.connect(_on_level_changed)


func _on_level_changed(level: int) -> void:
	if level <= 0:
		return
	_wait = minf(_wait, 1.5)
	for patrol in patrols:
		if patrol.is_cruising:
			patrol.chase()


func _physics_process(delta: float) -> void:
	_wait -= delta
	_tidy_left -= delta
	if _tidy_left <= 0.0 and Game.player != null:
		_tidy_left = 0.5
		_tidy()
	if _wait > 0.0 or Game.player == null or Game.traffic == null:
		return
	_wait = ARRIVAL[Police.level]
	if not Police.enabled and Police.level == 0:
		return
	if patrols.size() < UNITS[Police.level]:
		_send_one()


## Lets go of wrecks and of patrols nobody can see any more.
func _tidy() -> void:
	var here := Game.player.global_position
	var most := UNITS[Police.level] + 2
	for patrol: Patrol in patrols.duplicate():
		var is_far := patrol.position().distance_to(here) > FORGET or patrol.is_off_the_map()
		var is_spent := patrol.is_lost() and patrol.officers.is_empty()
		if is_spent:
			patrols.erase(patrol)
			patrol.queue_free()
		elif is_far or patrol.stuck_seconds > STUCK_SECONDS or patrols.size() > most:
			patrols.erase(patrol)
			patrol.remove()


func _send_one() -> void:
	var spot: Variant = _find_spot()
	if spot == null:
		_wait = 1.0
		return
	var patrol := Patrol.create(self, spot, _dice)
	patrols.append(patrol)
	if Police.level > 0:
		patrol.chase()
	else:
		patrol.cruise(Game.player.global_position)


## A lane out of the player's sight, neither too close nor too far.
func _find_spot() -> Variant:
	var center := Police.last_seen if Police.state == &"search" else Game.player.global_position
	var camera := get_viewport().get_camera_3d()
	for attempt in 12:
		var way := Vector3.FORWARD.rotated(Vector3.UP, _dice.randf() * TAU)
		var near := center + way * _dice.randf_range(NEAR, FAR)
		var edge := MapLayout.roads().nearest_edge(near, 2)
		if edge == null or edge.length < 30.0:
			continue
		var along := clampf(edge.closest_distance(near), 12.0, edge.length - 12.0)
		var forward := _dice.randf() < 0.5
		var at := edge.lane_point(forward, 0, along)
		if at.distance_to(center) < NEAR * 0.8 or not Game.world.is_ready_at(at):
			continue
		if camera != null and camera.is_position_in_frustum(at) and at.distance_to(center) < 130.0:
			continue
		var heading := edge.direction(along) * (1.0 if forward else -1.0)
		Game.traffic.clear_area(at, 9.0)
		return Transform3D(Basis(Vector3.UP, atan2(-heading.x, -heading.z)), at)
	return null
