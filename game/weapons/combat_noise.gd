class_name CombatNoise
extends RefCounted
## Turns combat into world events: who gets scared and what the police hear
## about. Bursts are merged so ten shots are one report.

const REPORT_SECONDS: float = 1.2
const WITNESS_RADIUS: float = 45.0

static var _last_danger: Dictionary = {}
static var _last_crime: Dictionary = {}


## A shot went off. Only the player's shots are crimes, and only with people
## around to notice.
static func shot(shooter: Node3D, position: Vector3, loudness: float = 1.0) -> void:
	if not _due(_last_danger, shooter, 0.35):
		return
	Events.danger_raised.emit(position, 48.0 * loudness, 0.9)
	if shooter is Player and has_witness(shooter, position, WITNESS_RADIUS * loudness):
		crime(shooter, &"shooting", position, 3)


static func crime(
	offender: Node3D, kind: StringName, position: Vector3, severity: int
) -> void:
	if offender is Player and _due(_last_crime, kind, REPORT_SECONDS):
		Events.crime_committed.emit(kind, position, severity, offender)


## Anybody (other than the offender) close enough to notice?
static func has_witness(offender: Node3D, position: Vector3, radius: float) -> bool:
	if not offender.is_inside_tree():
		return false
	var limit := radius * radius
	for node in offender.get_tree().get_nodes_in_group("npcs"):
		var person := node as Node3D
		if person == null or person == offender:
			continue
		if person.global_position.distance_squared_to(position) > limit:
			continue
		if float(person.get("health") if &"health" in person else 1.0) > 0.0:
			return true
	return false


static func _due(times: Dictionary, key: Variant, pause: float) -> bool:
	var id: Variant = (key as Object).get_instance_id() if key is Object else key
	var now := Time.get_ticks_msec() / 1000.0
	if now - float(times.get(id, -100.0)) < pause:
		return false
	if times.size() > 64:
		times.clear()
	times[id] = now
	return true
