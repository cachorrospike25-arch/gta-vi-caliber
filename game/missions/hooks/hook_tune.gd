extends MissionStep
## Turn a dial, an antenna or a telescope until the signal is clean. Data:
## at (place), prop, prompt, target (degrees), width (degrees that count as
## clean), hold (seconds on the signal). Left/right turn it.

const TURN_SPEED: float = 46.0

var _device: MissionProp = null
var _angle: float = 0.0
var _locked: float = 0.0
var _using: bool = false


func _start() -> void:
	var id := StringName("tune_%d" % run.index)
	_device = (
		stage.add({"id": id, "prop": data.get("prop", &"antenna"), "at": data["at"], "reach": 2.8})
		as MissionProp
	)
	_device.set_prompt(data.get("prompt", "Ajustar a antena"), _take_control)
	_angle = fposmod(float(data["target"]) + 140.0, 360.0)
	mark("goal", _device.position, data.get("label", "Antena"), run.color(), 1.8)


func _tick(delta: float) -> void:
	if not _using:
		return
	var turn := Input.get_axis("move_left", "move_right")
	_angle = fposmod(_angle + turn * TURN_SPEED * delta, 360.0)
	if _device.is_live():
		_device.node.rotation.y = _device.yaw - deg_to_rad(_angle)
	var signal_level := clarity(_angle, float(data["target"]), float(data.get("width", 14.0)))
	run.meter(data.get("meter_text", "Sinal  ·  esquerda e direita giram"), signal_level)
	_locked = _locked + delta if signal_level > 0.92 else 0.0
	if _locked > float(data.get("hold", 1.6)):
		done()
	elif Input.is_action_just_pressed("ui_cancel"):
		_release()


## 1 inside the clean window, falling to 0 half a turn away. Pure.
static func clarity(angle: float, target: float, width: float) -> float:
	var off := absf(wrapf(angle - target, -180.0, 180.0))
	if off <= width * 0.5:
		return 1.0
	return pow(clampf(1.0 - (off - width * 0.5) / 150.0, 0.0, 1.0), 1.7) * 0.9


func _take_control() -> void:
	_using = true
	_device.clear_prompt()
	if MissionHero.is_real():
		Game.player.set_control_enabled(false)


func _release() -> void:
	_using = false
	run.meter("", -1.0)
	_device.set_prompt(data.get("prompt", "Ajustar a antena"), _take_control)
	if MissionHero.is_real():
		Game.player.set_control_enabled(true)


func _stop() -> void:
	run.meter("", -1.0)
	_device.clear_prompt()
	if _using and MissionHero.is_real():
		Game.player.set_control_enabled(true)
	_using = false


func _autoplay(_delta: float) -> void:
	if not _using:
		MissionHero.step_out()
		MissionHero.put(_device.position)
		_device.press()
	_angle = float(data["target"])
