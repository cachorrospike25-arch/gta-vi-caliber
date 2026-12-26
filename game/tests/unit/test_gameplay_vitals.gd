extends RefCounted
## Health, armour, stamina and breath.


func _wait(vitals: PlayerVitals, seconds: float, underwater: bool = false) -> void:
	for _i in ceili(seconds * 20.0):
		vitals.tick(0.05, underwater)


func test_vest_soaks_shots_but_not_falls() -> bool:
	var shot := PlayerVitals.split_damage(40.0, 50.0, &"shot")
	var fall := PlayerVitals.split_damage(40.0, 50.0, &"fall")
	return is_equal_approx(shot.x + shot.y, 40.0) and shot.y > shot.x and fall.y == 0.0


func test_a_worn_vest_soaks_only_what_is_left() -> bool:
	return PlayerVitals.split_damage(40.0, 5.0, &"shot").is_equal_approx(Vector2(35.0, 5.0))


func test_health_comes_back_to_a_third_only() -> bool:
	var vitals := PlayerVitals.new()
	vitals.hurt(90.0)
	_wait(vitals, 2.0)
	var early := vitals.health
	_wait(vitals, 60.0)
	var ceiling := vitals.max_health * PlayerTuning.REGEN_SHARE
	return is_equal_approx(early, 10.0) and is_equal_approx(vitals.health, ceiling)


func test_healing_stops_at_the_top_and_never_revives() -> bool:
	var vitals := PlayerVitals.new()
	vitals.hurt(10.0)
	var restored := vitals.heal(50.0)
	vitals.hurt(500.0)
	return is_equal_approx(restored, 10.0) and vitals.heal(50.0) == 0.0 and vitals.health == 0.0


func test_running_out_reports_once() -> bool:
	var vitals := PlayerVitals.new()
	var calls: Array[StringName] = []
	vitals.ran_out.connect(func(kind: StringName) -> void: calls.append(kind))
	vitals.hurt(500.0, &"shot")
	vitals.hurt(500.0, &"shot")
	return calls == [&"shot"]


func test_winded_until_rested() -> bool:
	var vitals := PlayerVitals.new()
	while vitals.drain(100.0, 0.1):
		pass
	var tired := not vitals.drain(1.0, 0.1) and vitals.winded
	_wait(vitals, 8.0)
	return tired and not vitals.winded and vitals.drain(1.0, 0.1)


func test_an_energy_drink_pays_for_effort() -> bool:
	var vitals := PlayerVitals.new()
	vitals.stamina = 1.0
	vitals.boost_left = 5.0
	return vitals.spend(50.0) and is_equal_approx(vitals.stamina, 1.0)


func test_drowning_starts_when_air_runs_out() -> bool:
	var vitals := PlayerVitals.new()
	_wait(vitals, PlayerTuning.BREATH_SECONDS - 1.0, true)
	var before := vitals.health
	_wait(vitals, 4.0, true)
	return is_equal_approx(before, 100.0) and vitals.health < 90.0


func test_vitals_round_trip() -> bool:
	var vitals := PlayerVitals.new()
	vitals.hurt(33.0)
	vitals.add_armor(20.0)
	var copy := PlayerVitals.new()
	copy.from_dict(JSON.parse_string(JSON.stringify(vitals.to_dict())))
	return is_equal_approx(copy.health, 67.0) and is_equal_approx(copy.armor, 20.0)
