class_name DialogueShots
extends RefCounted
## Camera framing for conversations. Pure geometry: two people in, one shot
## out. Heights assume adults of about 1.8 m with the origin at the feet.

const EYES: float = 1.58
const FOV: Dictionary = {&"wide": 48.0, &"two": 40.0, &"over": 34.0, &"close": 26.0}


## shot: &"two" (both in profile), &"over" (over the listener's shoulder),
## &"close" (face of the speaker), &"wide" (place and people).
## side: +1 or -1, which side of the line between them the camera stays on.
## Keep it constant during a scene or people swap sides of the screen.
static func frame(
	shot: StringName, speaker: Vector3, listener: Vector3, side: float = 1.0
) -> Dictionary:
	var line := (listener - speaker).slide(Vector3.UP)
	if line.length() < 0.3:
		line = Vector3.FORWARD * 1.8
	var gap := line.length()
	var toward := line.normalized()
	var across := toward.cross(Vector3.UP) * side
	var middle := (speaker + listener) * 0.5
	var eye := Vector3.UP * EYES
	var from := Vector3.ZERO
	var look := Vector3.ZERO
	match shot:
		&"over":
			from = listener + toward * 0.75 + across * 0.55 + eye + Vector3.UP * 0.12
			look = speaker + eye - Vector3.UP * 0.1 + across * 0.12
		&"close":
			from = speaker + toward * 1.45 + across * 0.55 + eye
			look = speaker + eye - Vector3.UP * 0.06
		&"wide":
			from = middle + across * (gap * 1.3 + 4.2) - toward * 1.6 + Vector3.UP * 2.3
			look = middle + Vector3.UP * 1.1
		_:
			from = middle + across * (gap * 0.9 + 2.1) + Vector3.UP * 1.62
			look = middle + Vector3.UP * 1.36
	return {"from": from, "look": look, "fov": float(FOV.get(shot, 40.0))}


## Shot for a line: opens wide enough to place people, then follows whoever
## speaks, with a close-up on strong emotions and on the player's decisions.
static func pick(
	line_number: int, mood: StringName, is_question: bool, same_speaker: bool
) -> StringName:
	if line_number == 0:
		return &"two"
	if is_question or mood in [&"sad", &"scared", &"surprised", &"pain"]:
		return &"close"
	if same_speaker and line_number % 3 == 2:
		return &"close"
	return &"two" if line_number % 6 == 5 else &"over"


## Pulls the camera in front of a wall instead of inside it.
static func clear_of_walls(world: World3D, shot: Dictionary) -> Vector3:
	var look: Vector3 = shot["look"]
	var from: Vector3 = shot["from"]
	if world == null:
		return from
	var query := PhysicsRayQueryParameters3D.create(look, from, Layers.WORLD | Layers.VEHICLE)
	var hit := world.direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return from
	return (hit["position"] as Vector3).move_toward(look, 0.25)
