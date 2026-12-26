extends Node3D
## Dev scene: renders the player, items and boxes from the player's own
## camera, several pictures in one run. No checks; for looking at.
##   SCENE=res://tests/playtest/photo_stage.tscn tools/shot.sh \
##       --dir=/abs/folder [--only=ground,hip] [--hour=15]

const Course := preload("res://tests/playtest/course.gd")
const SHOTS: Array[StringName] = [&"ground", &"hip", &"aim", &"wall", &"water"]
const LAID: Array[StringName] = [
	&"wrench",
	&"oar",
	&"maresia",
	&"correnteza",
	&"farol",
	&"enguia",
	&"water",
	&"moqueca",
	&"first_aid",
	&"dive_kit",
	&"parachute",
	&"queen_shell",
	&"ship_logbook",
	&"black_box",
]

var _player: Player
var _course: Course
var _folder: String = "user://"


func _ready() -> void:
	var only: PackedStringArray = []
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--dir="):
			_folder = argument.trim_prefix("--dir=")
		elif argument.begins_with("--only="):
			only = argument.trim_prefix("--only=").split(",")
		elif argument.begins_with("--hour="):
			Clock.set_hour(float(argument.trim_prefix("--hour=")))
	get_window().size = Vector2i(960, 540)
	add_child(EnvironmentRig.new())
	_course = Course.new()
	_course.position = Vector3(0.0, 30.0, 0.0)
	add_child(_course)
	_course.build()
	_player = load("res://characters/player/player.tscn").instantiate()
	add_child(_player)
	await _frames(10)
	for shot in SHOTS:
		if only.is_empty() or String(shot) in only:
			await call("_shot_%s" % shot)
			await _save(shot)
	get_tree().quit()


func _frames(count: int) -> void:
	for _i in count:
		await get_tree().process_frame


func _save(shot: StringName) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [_folder, shot])
	print("saved ", shot)


func _stand(at: Vector3, yaw: float, pitch: float) -> void:
	_player.teleport(_course.position + at, yaw)
	_player.camera.look(yaw, pitch)
	_player.camera.snap()
	await _frames(20)


func _shot_ground() -> void:
	for index in LAID.size():
		var pickup := ItemPickup.place(LAID[index], 1)
		add_child(pickup)
		var spot := Vector3(-3.0 + float(index % 7), 0.0, 36.0 - 1.1 * float(index / 7))
		pickup.global_position = _course.position + spot
	var column := 0
	for kind: StringName in LootContainer.KINDS:
		var box := LootContainer.build(kind)
		add_child(box)
		box.global_position = _course.position + Vector3(-2.4 + 1.6 * column, 0.0, 33.4)
		if column % 2 == 1:
			box.show_open(false)
		column += 1
	await _stand(Vector3(0.0, 0.05, 38.4), 0.0, -0.42)


func _shot_hip() -> void:
	Inventory.add(&"tufao")
	Inventory.equip(&"tufao")
	_player.camera.first_person = true
	await _stand(Vector3(0.0, 0.05, 4.0), 0.4, -0.05)
	await _frames(40)


func _shot_aim() -> void:
	_player.camera.first_person = true
	Inventory.add(&"maresia")
	Inventory.add(&"ammo_light", 40)
	Inventory.equip(&"maresia")
	var target := Npc.create(CharacterFactory.random_profile(RandomNumberGenerator.new()))
	add_child(target)
	target.global_position = _course.position + Vector3(0.0, 0.05, -4.0)
	target.set_scripted(true)
	await _stand(Vector3(0.0, 0.05, 4.0), 0.0, 0.0)
	Input.action_press(&"aim")
	await _frames(40)
	Input.action_press(&"fire")
	await _frames(2)
	Input.action_release(&"fire")


func _shot_wall() -> void:
	_player.camera.first_person = false
	_course.box(Vector3(6.0, 3.0, 0.3), Vector3(0.0, 1.5, 13.0))
	await _stand(Vector3(0.0, 0.05, 12.2), 0.0, -0.05)
	await _frames(40)
	Input.action_release(&"aim")


func _shot_water() -> void:
	_course.pier(Vector3(0.0, -30.0, 2700.0))
	_player.teleport(Vector3(0.0, 0.0, 2700.0), 0.0)
	await _frames(60)
