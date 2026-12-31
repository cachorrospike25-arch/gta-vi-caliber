class_name UiSound
extends RefCounted
## The interface's few sounds, by meaning. Ids are in environment.md.

## Moves of the focus made by the code itself stay silent for a moment.
static var _quiet_until: int = 0


static func hush(msec: int = 140) -> void:
	_quiet_until = Time.get_ticks_msec() + msec


static func move() -> void:
	if Time.get_ticks_msec() >= _quiet_until:
		Sound.play(&"ui_move", -8.0)


static func accept() -> void:
	Sound.play(&"ui_accept")


static func back() -> void:
	Sound.play(&"ui_back")


static func error() -> void:
	Sound.play(&"ui_error")


static func opened() -> void:
	Sound.play(&"ui_open", -3.0)


static func closed() -> void:
	Sound.play(&"ui_close", -3.0)
