extends MissionStep
## Take a vehicle somewhere. Data: to; vehicle (mission vehicle id, or
## absent for any vehicle); category (when any, e.g. &"taxi"); radius;
## stop (default true: stand still inside the marker).

const STOP_SPEED: float = 2.2

var _aboard: bool = false


func _start() -> void:
	_refresh(true)


func _tick(_delta: float) -> void:
	var aboard := _is_aboard()
	if aboard != _aboard:
		_refresh(aboard)
	if not aboard:
		if _car() != null:
			run.markers.follow(&"step_car", _car().position)
		return
	if hero_near(spot(data["to"]), _radius()):
		if not data.get("stop", true) or MissionHero.speed() < STOP_SPEED:
			done()


func _refresh(aboard: bool) -> void:
	_aboard = aboard and _is_aboard()
	if _aboard:
		unmark("car")
		mark("goal", spot(data["to"]), data.get("label", data["text"]), run.color(), _radius())
		run.announce(objective())
		return
	unmark("goal")
	var car := _car()
	if car != null:
		mark("car", car.position, "Seu veículo", MissionMarkers.PERSON, 0.0)
	run.announce(data.get("board", _board_hint()))


func _board_hint() -> String:
	if _car() != null and _car().is_water():
		return "Suba no barco"
	return "Entre no veículo" if _car() != null else "Consiga um veículo"


func _car() -> MissionVehicle:
	return stage.vehicle(data["vehicle"]) if data.has("vehicle") else null


func _is_aboard() -> bool:
	if data.has("vehicle"):
		return MissionHero.rides(_car())
	return MissionHero.is_driving()


func _radius() -> float:
	return float(data.get("radius", 7.0))


func _autoplay(_delta: float) -> void:
	if not _is_aboard():
		_autoplay_board()
		return
	MissionHero.put(spot(data["to"]) + Vector3.UP * 0.2)


func _autoplay_board() -> void:
	var car := _car()
	if car == null:
		car = stage.vehicle(&"bot_car")
	if car == null:
		car = stage.add({"id": &"bot_car", "car": &"sedan", "pos": MissionHero.position()})
	if not car.is_live() and MissionHero.is_real():
		MissionHero.put(car.position + Vector3(3.0, 0.0, 0.0))
		return
	MissionHero.board(car)
