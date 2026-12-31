class_name TrafficRules
extends RefCounted
## Pure maths of ambient traffic: how hard to press which pedal, how many
## vehicles belong where, and who goes first.

## Gap (m) kept to a standing vehicle, and seconds to a moving one.
const STAND_GAP: float = 2.1
const HEADWAY: float = 1.25
## Comfortable and hardest braking (m/s^2).
const EASY_BRAKE: float = 2.4
const HARD_BRAKE: float = 9.0
## Braking planned for stop lines.
const LINE_BRAKE: float = 1.9
## Vehicles around the player by quality setting, for a density of 1.
const CAP: Array[int] = [14, 26, 40, 54]
const RANKS: Dictionary = {&"highway": 6, &"avenue": 6, &"road": 4, &"street": 4, &"dirt": 2}


## Acceleration on a free road: strong at first, none at the wanted speed.
static func cruise(speed: float, wanted: float, pep: float) -> float:
	if speed > wanted:
		return maxf((wanted - speed) * 1.5, -4.5)
	return pep * (1.0 - pow(speed / maxf(wanted, 0.1), 4.0))


## Intelligent driver model: acceleration behind a leader `gap` metres ahead
## (bumper to bumper) that moves at `lead` m/s.
static func follow(speed: float, gap: float, lead: float, pep: float) -> float:
	var closing := speed * (speed - lead) / (2.0 * sqrt(pep * EASY_BRAKE))
	var wish := STAND_GAP + maxf(speed * HEADWAY + closing, 0.0)
	var ratio := wish / maxf(gap, 0.2)
	return clampf(pep * (1.0 - ratio * ratio), -HARD_BRAKE, pep)


## Steady braking that ends exactly at a line `gap` metres ahead.
static func halt(speed: float, gap: float, pep: float) -> float:
	if gap < 0.12:
		return -speed * 6.0
	var need := speed * speed / (2.0 * gap)
	if need > LINE_BRAKE:
		return -minf(need, HARD_BRAKE)
	return pep * (1.0 - speed / sqrt(2.0 * LINE_BRAKE * gap))


## Seconds to cover `distance` from `speed` with acceleration `pep`, up to
## `top` m/s.
static func travel_time(distance: float, speed: float, pep: float, top: float) -> float:
	var fast := maxf(top, speed + 0.1)
	var run := (fast * fast - speed * speed) / (2.0 * pep)
	if run >= distance:
		return (sqrt(speed * speed + 2.0 * pep * distance) - speed) / pep
	return (fast - speed) / pep + (distance - run) / fast


## Number of ambient vehicles around the player. `share` is the traffic of the
## place and hour (0..1), `setting` the player's slider (1 = normal).
static func target(quality: int, setting: float, share: float) -> int:
	return roundi(CAP[clampi(quality, 0, 3)] * clampf(setting, 0.0, 1.5) * clampf(share, 0.0, 1.0))


## Traffic of a region at an hour, 0..1.
static func share_of(region: Dictionary, hour: float) -> float:
	return float(region["car"]) * MapLayout.activity_at(region["style"], hour)


## Who goes first where nobody shows a light: bigger roads before smaller
## ones, going on before turning left, the road that goes on before one that
## ends here.
static func rank(turn: TrafficLane, ends_here: bool) -> int:
	var result: int = RANKS.get(turn.from.edge.type, 4)
	if turn.angle > LaneMap.AHEAD_ANGLE:
		result -= 1
	if ends_here:
		result -= 1
	return result
