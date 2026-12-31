extends MissionStep
## Walk with somebody who knows the way. Data: leader, route, speed, reach.
## The leader waits when the player falls behind.

var _leader: MissionPerson = null
var _waiting: bool = false


func _start() -> void:
	_leader = stage.person(data["leader"])
	_go()
	mark("leader", _leader.position, _leader.display_name(), MissionMarkers.PERSON, 0.0)


func _go() -> void:
	_leader.walk(MissionActions.points(data["route"]), float(data.get("speed", 1.7)))


func _tick(_delta: float) -> void:
	run.markers.follow(&"step_leader", _leader.position)
	var gap := flat_gap(_leader.position, MissionHero.position())
	var reach := float(data.get("reach", 14.0))
	if _leader.has_arrived() and not _waiting:
		if gap < reach:
			done()
		return
	if gap > reach and not _waiting:
		_waiting = true
		_leader.pause()
	elif gap < reach * 0.6 and _waiting:
		_waiting = false
		_leader.go_on()


func _autoplay(_delta: float) -> void:
	MissionHero.step_out()
	MissionHero.put(_leader.position + Vector3(1.5, 0.0, 1.5))
