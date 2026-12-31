extends RefCounted
## Changing keys: swaps, situations that may share a key, and going back.


func _key(code: Key) -> InputEventKey:
	var event := InputEventKey.new()
	event.physical_keycode = code
	return event


func _uses(action: StringName, code: Key) -> bool:
	return InputMap.event_is_action(_key(code), action)


func test_every_action_exists() -> bool:
	for row: Array in KeyBindings.ACTIONS:
		if not InputMap.has_action(row[0]) or KeyBindings.current(row[0]) == null:
			return false
	return true


func test_defaults_do_not_clash() -> bool:
	for row: Array in KeyBindings.ACTIONS:
		var other := KeyBindings.holder(row[0], KeyBindings.current(row[0]))
		if other != &"":
			push_error("%s and %s share a key" % [row[0], other])
			return false
	return true


func test_new_key_is_used_stored_and_restored() -> bool:
	KeyBindings.assign(&"reload", _key(KEY_T))
	var works := _uses(&"reload", KEY_T) and not _uses(&"reload", KEY_R)
	var stored: Dictionary = UiPrefs.read(&"bindings")
	works = works and stored.get("reload", "") == "key:%d" % KEY_T
	KeyBindings._replace(&"reload", _key(KEY_R))
	KeyBindings.restore()
	works = works and _uses(&"reload", KEY_T)
	KeyBindings.reset()
	return works and _uses(&"reload", KEY_R) and not _uses(&"reload", KEY_T)


func test_taken_key_swaps() -> bool:
	var other := KeyBindings.assign(&"reload", _key(KEY_Q))
	var works := other == &"melee" and _uses(&"melee", KEY_R) and _uses(&"reload", KEY_Q)
	KeyBindings.reset()
	return works and _uses(&"melee", KEY_Q)


func test_foot_and_vehicle_share_keys() -> bool:
	return KeyBindings.holder(&"horn", _key(KEY_R)) == &""


func test_gamepad_stays() -> bool:
	var pads := func() -> int:
		return (
			InputMap
			. action_get_events(&"reload")
			. filter(func(e: InputEvent) -> bool: return KeyBindings.encode(e) == "")
			. size()
		)
	var before: int = pads.call()
	KeyBindings.assign(&"reload", _key(KEY_T))
	var after: int = pads.call()
	KeyBindings.reset()
	return before == after
