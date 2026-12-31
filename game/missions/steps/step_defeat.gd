extends MissionStep
## Make a group give up. Data: foes: [actor info], style (&"brawl" or
## &"stun"). Foes surrender or run; nobody is hurt for real.

const FLED_RANGE: float = 130.0

var _foes: Array[MissionPerson] = []


func _start() -> void:
	_foes = MissionWaves.spawn(stage, data["foes"], data.get("style", &"brawl"))
	for foe in _foes:
		mark(String(foe.id), foe.position, "Oponente", MissionMarkers.DANGER, 0.0)
	Sound.set_music(&"chase")


func _text(source: String) -> String:
	return "%s (%d/%d)" % [source, _beaten(), _foes.size()] if _foes.size() > 1 else source


func _beaten() -> int:
	return _foes.filter(func(foe: MissionPerson) -> bool: return foe.down).size()


func _tick(_delta: float) -> void:
	for foe in _foes:
		if foe.down:
			if run.markers.has(StringName("step_" + String(foe.id))):
				unmark(String(foe.id))
				run.announce(objective())
		else:
			run.markers.follow(StringName("step_" + String(foe.id)), foe.position)
			if foe.is_live() and foe.distance_to_hero() > FLED_RANGE:
				foe.down = true
	if _beaten() == _foes.size():
		done()


func _stop() -> void:
	Sound.set_music(&"mission")


func _autoplay(_delta: float) -> void:
	for foe in _foes:
		if not foe.down:
			MissionHero.put(foe.position + Vector3(1.5, 0.0, 0.0))
			foe.surrender()
			return
