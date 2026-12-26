extends RefCounted
## Day cycle, weather rules and quality tables of the environment module.


func _light_at(hour: float, day: int = 1, clouds: float = 0.3) -> LightModel:
	var model := LightModel.new()
	model.update(hour, day, clouds, 0.0, 0.0, 0.5)
	return model


func test_sun_rises_and_sets_when_the_clock_says() -> bool:
	return (
		SunPath.sun_direction(12.0).y > 0.8
		and SunPath.sun_direction(7.0).y > 0.0
		and SunPath.sun_direction(17.5).y > 0.0
		and SunPath.sun_direction(5.0).y < 0.0
		and SunPath.sun_direction(19.0).y < 0.0
	)


func test_sun_comes_from_the_east() -> bool:
	return SunPath.sun_direction(7.0).x > 0.7 and SunPath.sun_direction(17.0).x < -0.7


func test_directions_are_continuous_over_two_days() -> bool:
	var sun := SunPath.sun_direction(0.0)
	var moon := SunPath.moon_direction(0.0, 1)
	for minute in range(1, 2880):
		var hour := fposmod(minute / 60.0, 24.0)
		var day := 1 + minute / 1440
		var next_sun := SunPath.sun_direction(hour)
		var next_moon := SunPath.moon_direction(hour, day)
		if sun.angle_to(next_sun) > 0.006 or moon.angle_to(next_moon) > 0.006:
			push_error("jump at minute %d" % minute)
			return false
		sun = next_sun
		moon = next_moon
	return true


func test_light_has_no_jumps_during_the_day() -> bool:
	var before := _light_at(0.0)
	for step in range(1, 24 * 60):
		var now := _light_at(step / 60.0)
		var jumps: Array[float] = [
			(now.sun_light - before.sun_light).length(),
			(now.moon_light - before.moon_light).length(),
			(now.sky_color - before.sky_color).length(),
			absf(now.exposure - before.exposure),
			absf(now.night - before.night) * 0.5,
		]
		# One game minute is two real seconds.
		if jumps.max() > 0.13:
			push_error("light jumps %s at %s" % [jumps, step / 60.0])
			return false
		before = now
	return true


func test_noon_is_much_brighter_than_midnight() -> bool:
	var noon := _light_at(12.0)
	var midnight := _light_at(0.0)
	return (
		noon.sun_light.y > 1.5
		and midnight.sun_light.length() == 0.0
		and midnight.moon_light.length() > 0.02
		and midnight.night > 0.99
		and noon.night < 0.01
	)


func test_dusk_sun_is_warmer_than_noon() -> bool:
	var dusk := _light_at(17.9).sun_light
	var noon := _light_at(12.0).sun_light
	return dusk.x / dusk.z > 2.0 * noon.x / noon.z


func test_overcast_hides_the_sun() -> bool:
	return _light_at(12.0, 1, 1.0).sun_light.length() < 0.05


func test_atlas_slices_stay_in_range() -> bool:
	for elevation in range(-90, 91):
		var slice := LightModel.slice_at(float(elevation))
		var last := AtmosphereTable.ELEVATIONS.size() - 1
		if slice.x < 0.0 or slice.y > last or slice.z < 0.0 or slice.z > 1.0:
			return false
	return true


func test_weather_moves_smoothly_and_arrives() -> bool:
	var model := WeatherModel.new()
	model.snap_to(&"clear")
	for step in 1800:
		var clouds := model.clouds
		var rain := model.rain
		model.advance(&"storm", 0.1, 0.0)
		if absf(model.clouds - clouds) > 0.01 or absf(model.rain - rain) > 0.02:
			return false
		if model.rain > 0.0 and model.clouds < WeatherModel.RAIN_CLOUDS - 0.01:
			return false
	return model.rain == 1.0 and model.clouds == 1.0 and model.wetness == 1.0


func test_ground_dries_after_rain() -> bool:
	var model := WeatherModel.new()
	model.snap_to(&"rain")
	for _step in 6000:
		model.advance(&"clear", 0.1, 1.0)
	return model.wetness == 0.0 and model.rain == 0.0


func test_storms_prefer_the_afternoon_and_fog_the_dawn() -> bool:
	var afternoon := WeatherModel.next_weights(&"cloudy", 16.0)
	var morning := WeatherModel.next_weights(&"cloudy", 9.0)
	var dawn := WeatherModel.next_weights(&"clear", 5.0)
	return (
		afternoon[&"storm"] > 3.0 * morning[&"storm"]
		and dawn[&"fog"] > 1.0
		and WeatherModel.next_weights(&"clear", 14.0)[&"fog"] == 0.0
	)


func test_next_state_is_always_known() -> bool:
	for id in WeatherModel.IDS:
		for step in 101:
			if WeatherModel.pick_next(id, float(step % 24), step / 100.0) not in WeatherModel.IDS:
				return false
	return true


func test_weather_saves_and_loads() -> bool:
	Weather.set_weather(&"rain", true)
	var saved: Dictionary = Weather.save_data().duplicate(true)
	Weather.set_weather(&"clear", true)
	Weather.load_data(saved)
	var ok: bool = Weather.current == &"rain" and Weather.rain > 0.5 and Weather.wetness > 0.9
	ok = ok and Weather.forecast().size() == 4
	Weather.reset_state()
	return ok and Weather.current == &"clear" and Weather.rain == 0.0


func test_held_weather_lasts() -> bool:
	Weather.hold(&"storm", 5.0)
	var next: Dictionary = Weather.forecast()[0]
	var gap := fposmod(float(next["hour"]) - Clock.hour(), 24.0)
	Weather.reset_state()
	return absf(gap - 5.0) < 0.01


func test_lightning_fades_out() -> bool:
	return Weather.flash_curve(0.0) > 0.9 and Weather.flash_curve(1.1) == 0.0


func test_dome_skips_only_corner_tiles() -> bool:
	return (
		not CloudDome.tile_touches_dome(Vector2i(0, 0), 8)
		and CloudDome.tile_touches_dome(Vector2i(0, 3), 8)
		and CloudDome.tile_touches_dome(Vector2i(4, 4), 8)
	)


func test_every_quality_level_has_the_same_keys() -> bool:
	var keys := QualityProfile.LEVELS[0].keys()
	for level in QualityProfile.LEVELS:
		if level.keys() != keys:
			return false
	return QualityProfile.LEVELS.size() == 4


func test_upscaler_choice() -> bool:
	return (
		GraphicsApplier.scaling_plan(0, 0.7, false)["mode"] == Viewport.SCALING_3D_MODE_FSR
		and GraphicsApplier.scaling_plan(2, 0.7, false)["mode"] == Viewport.SCALING_3D_MODE_FSR2
		and GraphicsApplier.scaling_plan(2, 1.0, false)["mode"] == Viewport.SCALING_3D_MODE_BILINEAR
		and GraphicsApplier.scaling_plan(3, 1.0, true)["mode"] == Viewport.SCALING_3D_MODE_FSR2
	)
