class_name RigActions
extends RefCounted
## What each action plays and which part of the body it takes over.

## The whole body, whatever the legs were doing.
const WHOLE := 0
## Head, torso and arms; the legs join in while standing still.
const GESTURE := 1
## Added on top of the current pose.
const EXTRA := 2

## Action -> settings. All are optional:
## clip (default: the action's name), part (GESTURE), seconds (length of the
## clip), from (skipped seconds of the clip), fade_in, fade_out, then (loop
## that follows until stop_action or another action). Clips made as loops run
## until they are stopped.
const LIST: Dictionary = {
	# Movement of the player and anybody else who climbs, jumps or falls.
	&"jump": {"part": WHOLE, "from": 0.13, "fade_in": 0.07},
	&"land": {"fade_in": 0.06, "seconds": 0.42},
	&"roll": {"part": WHOLE, "seconds": 0.66, "fade_in": 0.07, "fade_out": 0.16},
	&"vault": {"part": WHOLE, "seconds": 0.64, "fade_in": 0.08, "fade_out": 0.16},
	&"climb_up": {"part": WHOLE, "seconds": 0.88, "fade_in": 0.12, "fade_out": 0.16},
	&"stumble": {"part": WHOLE, "seconds": 0.72, "fade_in": 0.08, "fade_out": 0.2},
	&"fall": {"part": WHOLE, "seconds": 0.85, "fade_in": 0.08, "then": &"lie"},
	&"get_up": {"part": WHOLE, "seconds": 1.15, "fade_in": 0.2, "fade_out": 0.2},
	&"enter_vehicle": {"part": WHOLE, "seconds": 1.0, "fade_out": 0.12},
	&"exit_vehicle": {"part": WHOLE, "seconds": 0.8, "fade_in": 0.05},
	# Fighting and handling things.
	&"punch": {"fade_in": 0.06},
	&"punch_left": {"fade_in": 0.06},
	&"kick": {"part": WHOLE, "seconds": 0.62, "fade_in": 0.08},
	&"swing": {"fade_in": 0.07},
	&"block": {"fade_in": 0.06},
	&"hit": {"fade_in": 0.05},
	&"fire": {"part": EXTRA},
	&"reload": {"fade_in": 0.15},
	&"reload_two": {"fade_in": 0.15},
	&"equip": {"fade_in": 0.12},
	&"throw": {"fade_in": 0.1},
	&"interact": {"fade_in": 0.12},
	&"pickup": {"part": WHOLE, "seconds": 0.95, "fade_in": 0.14},
	&"drink": {},
	&"wave": {},
	# Loops: they last until stop_action or the next action.
	&"talk": {},
	&"talk_b": {},
	&"listen": {},
	&"phone_text": {"fade_in": 0.35},
	&"phone_call": {"fade_in": 0.35},
	&"arms_crossed": {"fade_in": 0.4},
	&"hands_behind": {"fade_in": 0.4},
	&"umbrella": {"fade_in": 0.3},
	&"carry": {"fade_in": 0.3},
	&"flee": {"fade_in": 0.2},
	&"typing": {"fade_in": 0.3},
	&"sit_talk": {"fade_in": 0.3},
	&"sit_phone": {"fade_in": 0.3},
	&"cheer": {},
	&"counter": {"fade_in": 0.4},
	&"hands_up": {},
	&"lean": {"part": WHOLE, "fade_in": 0.4},
	&"sweep": {"part": WHOLE, "fade_in": 0.3},
	&"dance": {"part": WHOLE, "fade_in": 0.3},
	&"cower": {"part": WHOLE, "fade_in": 0.25},
	&"lie": {"part": WHOLE, "fade_in": 0.3},
	&"sunbathe": {"part": WHOLE, "fade_in": 0.3},
}
## Other names for the same thing.
const ALIASES: Dictionary = {
	&"phone": &"phone_text",
	&"call": &"phone_call",
	&"punch_right": &"punch",
	&"melee": &"swing",
	&"fall_down": &"fall",
	&"die": &"fall",
	&"open": &"interact",
	&"use": &"interact",
	&"eat": &"drink",
}


static func resolve(action: StringName) -> StringName:
	return ALIASES.get(action, action)


static func has(action: StringName) -> bool:
	return LIST.has(resolve(action))


static func clip_of(action: StringName) -> StringName:
	return LIST[resolve(action)].get("clip", resolve(action))
