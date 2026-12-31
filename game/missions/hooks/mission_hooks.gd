class_name MissionHooks
extends RefCounted
## Objectives that do not fit a general step type. A hook is a MissionStep;
## mission data names it: {"type": &"custom", "hook": &"tune", ...}.

const SCRIPTS: Dictionary = {
	&"tune": preload("res://missions/hooks/hook_tune.gd"),
	&"rescue": preload("res://missions/hooks/hook_rescue.gd"),
}


static func has(hook: StringName) -> bool:
	return SCRIPTS.has(hook)


static func create(hook: StringName) -> MissionStep:
	return (SCRIPTS[hook] as GDScript).new()
