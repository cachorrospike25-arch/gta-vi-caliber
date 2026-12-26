class_name StoryState
extends RefCounted
## Where conditions read from. Flags chosen inside the running mission live
## in `draft` and reach Game.flags only when the mission is completed, so a
## retry or an abandoned mission never leaves half a decision behind.

static var draft: Dictionary = {}


## Prefixes: done:<mission>, rep:<region>, stat:<counter>, key:<key item>,
## count:<number of the running mission>, race:<best place in a race>.
## Bare words: hour, night, weather, day, or a story flag.
static func value_of(key: String) -> Variant:
	if key.contains(":"):
		return _prefixed(key.get_slice(":", 0), StringName(key.get_slice(":", 1)))
	match key:
		"hour":
			return Clock.hour()
		"night":
			return Clock.is_night()
		"day":
			return Clock.day
		"weather":
			return Weather.current
	return flag(StringName(key))


static func check(expression: String) -> bool:
	return StoryConditions.check(expression, value_of)


static func flag(key: StringName) -> Variant:
	return draft[key] if draft.has(key) else Game.flag(key)


## Publishes the draft to the save file's flags.
static func commit() -> void:
	for key: StringName in draft:
		Game.set_flag(key, draft[key])
	draft.clear()


static func _prefixed(prefix: String, key: StringName) -> Variant:
	var value: Variant = null
	match prefix:
		"done":
			value = Missions.is_completed(key)
		"rep":
			value = Reputation.of(key)
		"stat":
			value = Game.stats.get(key, 0.0)
		"key":
			value = Missions.key_items.get(key, 0)
		"count":
			value = Missions.run.counters.get(String(key), 0.0) if Missions.run != null else 0.0
		"race":
			value = Missions.journal.races.get(key, {}).get("place", 0)
		_:
			push_warning("unknown condition prefix: %s" % prefix)
	return value
