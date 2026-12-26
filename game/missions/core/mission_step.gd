class_name MissionStep
extends RefCounted
## One objective. Subclasses in missions/steps override the underscored
## methods; this base adds what every step may use in its data:
##
##   text      objective shown on the HUD
##   if        condition; the step is skipped when it does not hold
##   checkpoint  retry starts here
##   spawn, remove, do, then   actors and actions around the step
##   say       radio scene played while the step runs
##   limit     seconds allowed (late = text when time is over)
##   music     &"mission" or &"chase"

enum Status { RUNNING, DONE, FAILED }

const TOUCH: float = 2.6

var data: Dictionary = {}
var run: MissionRun = null
var stage: MissionStage = null
var status: Status = Status.RUNNING
var reason: String = ""
var clock: float = 0.0

var _marks: Array[StringName] = []
var _limit_left: float = -1.0


func begin(owner: MissionRun, step_data: Dictionary) -> void:
	run = owner
	stage = owner.stage
	data = step_data
	stage.add_all(data.get("spawn", []))
	for id: StringName in data.get("remove", []):
		stage.remove(id)
	MissionActions.perform(data.get("do", []), run)
	_limit_left = float(data.get("limit", -1.0))
	if data.has("music"):
		Sound.set_music(data["music"])
	if data.has("say"):
		run.speak(data["say"], &"radio")
	_start()
	if data.has("text"):
		run.announce(objective())


func tick(delta: float) -> void:
	if status != Status.RUNNING:
		return
	clock += delta
	if _limit_left >= 0.0:
		_count_down(delta)
	if status == Status.RUNNING:
		_tick(delta)


## Cleans up; called once whatever the outcome.
func finish() -> void:
	_stop()
	for id in _marks:
		run.markers.drop(id)
	_marks.clear()
	if _limit_left >= 0.0 or data.has("meter"):
		run.meter("", -1.0)
	if status == Status.DONE:
		MissionActions.perform(data.get("then", []), run)


func objective() -> String:
	return _text(data.get("text", ""))


func done() -> void:
	if status == Status.RUNNING:
		status = Status.DONE


func fail(why: String) -> void:
	if status == Status.RUNNING:
		status = Status.FAILED
		reason = why


## Plays the step the way a player would, one small move per call. Used by
## the headless playthrough and by the in-game test bot.
func autoplay(delta: float) -> void:
	_autoplay(delta)


# --- helpers ---------------------------------------------------------------------


func mark(
	id: String, position: Vector3, label: String, color: Color, radius: float = 2.5
) -> StringName:
	var full := StringName("step_" + id)
	if full not in _marks:
		_marks.append(full)
	run.markers.put(full, position, label, color, radius)
	return full


func unmark(id: String) -> void:
	var full := StringName("step_" + id)
	_marks.erase(full)
	run.markers.drop(full)


func spot(text: String) -> Vector3:
	return MissionPlace.resolve(text).position


static func flat_gap(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func hero_near(position: Vector3, radius: float) -> bool:
	var hero := MissionHero.position()
	return flat_gap(hero, position) <= radius and absf(hero.y - position.y) < maxf(radius, 6.0)


func _text(source: String) -> String:
	return source


func _count_down(delta: float) -> void:
	if not (run.dialogue.active and run.dialogue.mode == &"scene"):
		_limit_left = maxf(_limit_left - delta, 0.0)
	var total := float(data["limit"])
	run.meter(
		"Tempo  %d:%02d" % [int(_limit_left) / 60, int(_limit_left) % 60], _limit_left / total
	)
	if _limit_left <= 0.0:
		fail(data.get("late", "O tempo acabou."))


# --- for subclasses ----------------------------------------------------------------


func _start() -> void:
	pass


func _tick(_delta: float) -> void:
	pass


func _stop() -> void:
	pass


func _autoplay(_delta: float) -> void:
	done()
