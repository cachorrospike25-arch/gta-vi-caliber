class_name Sight
extends RefCounted
## How noticeable the player is to one watcher (guard, officer, target of a
## tail). Pure math, shared by missions and police.

const NEAR: float = 4.0
const HALF_ANGLE: float = 62.0


## Notice per second, 0 when unseen. forward is where the watcher looks.
## reach: metres seen by day at eye level when the player stands.
static func exposure(
	watcher: Vector3, forward: Vector3, target: Vector3, reach: float, options: Dictionary = {}
) -> float:
	var gap := target - watcher
	var distance := Vector2(gap.x, gap.z).length()
	var seen_reach := reach * visibility(options)
	if distance > seen_reach:
		return 0.0
	# Steps right behind are heard, unless the player crouches.
	if distance < NEAR:
		return 2.4 if not options.get("crouching", false) or distance < 1.6 else 0.7
	if angle_to(watcher, forward, target) > HALF_ANGLE:
		return 0.0
	return lerpf(1.8, 0.35, clampf(distance / seen_reach, 0.0, 1.0))


## Share of the reach left by stance, darkness, rain and distance walked.
static func visibility(options: Dictionary) -> float:
	var share := 1.0
	if options.get("crouching", false):
		share *= 0.55
	if options.get("night", false):
		share *= 0.62
	share *= 1.0 - 0.25 * float(options.get("rain", 0.0))
	if options.get("fast", false):
		share *= 1.25
	return share


## Degrees between where the watcher looks and the target, flat.
static func angle_to(watcher: Vector3, forward: Vector3, target: Vector3) -> float:
	var flat := Vector2(target.x - watcher.x, target.z - watcher.z)
	var look := Vector2(forward.x, forward.z)
	if flat.length() < 0.01 or look.length() < 0.01:
		return 0.0
	return rad_to_deg(absf(look.angle_to(flat)))


## Current conditions of the player, for `options`.
static func conditions() -> Dictionary:
	return {
		"crouching": MissionHero.is_crouching() and not MissionHero.is_driving(),
		"night": Clock.is_night(),
		"rain": Weather.rain,
		"fast": MissionHero.speed() > 6.0,
	}
