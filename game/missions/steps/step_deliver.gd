extends "res://missions/steps/step_drive.gd"
## Drive with a fragile load. Every bump costs some of it. Extra data:
## cargo (name on the meter), fragile (how much a crash hurts, 1 = normal),
## keep (share that must survive, default 0.2). run.counters["cargo"] keeps
## the final share for later dialogue and pay.

const BUMP_FLOOR: float = 3.2
const BUMP_SCALE: float = 0.055

var _cargo: float = 1.0
var _velocity: Vector3 = Vector3.ZERO
var _primed: bool = false


func _start() -> void:
	super()
	_cargo = 1.0


func _tick(delta: float) -> void:
	_feel_bumps()
	run.meter("%s  %d%%" % [data.get("cargo", "Carga"), roundi(_cargo * 100.0)], _cargo)
	if _cargo <= float(data.get("keep", 0.2)):
		fail(data.get("broken", "A carga não sobreviveu à viagem."))
		return
	super(delta)
	run.counters["cargo"] = _cargo


## Loss for a sudden change of speed within one tick. Pure, unit-tested.
static func bump_loss(velocity_change: float, fragility: float) -> float:
	return maxf(velocity_change - BUMP_FLOOR, 0.0) * BUMP_SCALE * fragility


func _feel_bumps() -> void:
	var car := MissionHero.vehicle_node()
	if car == null or not _aboard:
		_primed = false
		return
	var velocity := car.linear_velocity
	if _primed:
		var change := (velocity - _velocity).length()
		_cargo -= bump_loss(change, float(data.get("fragile", 1.0)))
	_velocity = velocity
	_primed = true


func _stop() -> void:
	run.meter("", -1.0)


func _autoplay_board() -> void:
	super()
	_primed = false


func _autoplay(delta: float) -> void:
	super(delta)
	_primed = false
