extends RefCounted
## Every sound the code asks for exists, loops loop, beds follow the place.

const ASKED: Array[StringName] = [
	&"ui_move",
	&"ui_accept",
	&"ui_back",
	&"ui_error",
	&"ui_open",
	&"ui_close",
	&"ui_notify",
	&"ui_purchase",
	&"notify",
	&"camera",
	&"checkpoint",
	&"mission_complete",
	&"mission_failed",
	&"phone_message",
	&"pickup",
	&"alarm",
	&"armor",
	&"body_fall",
	&"camera_shutter",
	&"cash",
	&"clank",
	&"cloth",
	&"crash_big",
	&"crash_small",
	&"dive",
	&"door_open",
	&"door_close",
	&"empty",
	&"engine_fail",
	&"engine_start",
	&"equip",
	&"explosion",
	&"flash_pop",
	&"gear_shift",
	&"glass_break",
	&"heal",
	&"impact_body",
	&"impact_metal",
	&"impact_stone",
	&"impact_water",
	&"impact_wood",
	&"jump",
	&"land_hard",
	&"lock_beep",
	&"punch",
	&"reload",
	&"smoke_pop",
	&"step_water",
	&"tow_hook",
	&"wrench",
	&"fire_light",
	&"fire_heavy",
	&"fire_scatter",
	&"fire_long",
	&"fire_pulse",
	&"swing",
	&"throw",
	&"trunk",
	&"honk_compact",
	&"honk_sedan",
	&"honk_truck",
	&"honk_moto",
	&"splash",
	&"splash_small",
	&"splash_big",
	&"swim",
	&"siren",
	&"siren_police"
]
const LOOPS: Array[StringName] = [
	&"engine_sedan", &"engine_sport_load", &"skid", &"wind_loop", &"siren", &"amb_rain"
]


func test_every_id_has_a_recording() -> bool:
	for id in ASKED:
		if SoundBank.takes(id).is_empty():
			push_error("no recording for %s" % id)
			return false
	return true


func test_loops_loop() -> bool:
	for id in LOOPS:
		var stream := SoundBank.takes(id)[0] as AudioStreamWAV
		if stream.loop_mode != AudioStreamWAV.LOOP_FORWARD:
			push_error("%s does not loop" % id)
			return false
	return true


func test_steps_vary() -> bool:
	return SoundBank.takes(&"step_asphalt").size() == 4


func test_mix_prefers_the_specific_row() -> bool:
	return SoundBank.mix(&"fire_loop")[3] < 100.0 and SoundBank.mix(&"fire_long")[3] > 300.0


func test_music_loops() -> bool:
	for track: StringName in [
		&"menu", &"explore", &"explore_night", &"mission", &"chase", &"radio_forro", &"radio_baile"
	]:
		if not (SoundBank.music(track) as AudioStreamOggVorbis).loop:
			return false
	return true
