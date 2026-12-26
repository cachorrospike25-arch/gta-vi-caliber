extends Node
## Dev tool: renders a series of named views of the world in one run.
##   SCENE=res://world/dev/world_shots.tscn tools/shot.sh \
##     --views=centro,orla --hours=12,20.5 --dir=/abs/folder [--weather=rain]
## Drawing is off while tiles load; only the last frames of a view are drawn.

const FRAMES: int = 14
## name: [camera position, target]; y is metres above the ground.
const VIEWS: Dictionary = {
	"inicio": [Vector3(1097, 1.7, 1668), Vector3(1080, 3.0, 1640)],
	"rua_porto": [Vector3(1060, 1.7, 1656), Vector3(1200, 5.0, 1660)],
	"aurora": [Vector3(9, 1.7, 700), Vector3(-6, 22.0, 900)],
	"aurora_praca": [Vector3(-60, 1.7, 905), Vector3(80, 30.0, 860)],
	"centro": [Vector3(-520, 1.7, -8), Vector3(-380, 9.0, 4)],
	"centro_avenida": [Vector3(268, 1.7, 100), Vector3(255, 14.0, 300)],
	"mercado": [Vector3(-776, 1.7, 560), Vector3(-760, 5.0, 700)],
	"mercado_esquina": [Vector3(-650, 1.7, 1032), Vector3(-560, 5.0, 1000)],
	"orla": [Vector3(-200, 1.7, 2062), Vector3(-330, 16.0, 2030)],
	"orla_rua": [Vector3(100, 1.7, 1800), Vector3(-60, 9.0, 1788)],
	"miramar": [Vector3(-1700, 1.7, 1652), Vector3(-1810, 4.0, 1676)],
	"ipe": [Vector3(-1800, 1.7, 504), Vector3(-1930, 3.0, 520)],
	"ferreiros": [Vector3(1420, 1.7, -8), Vector3(1540, 4.0, 4)],
	"industria": [Vector3(1300, 1.7, 1144), Vector3(1430, 7.0, 1160)],
	"cardume": [Vector3(-3320, 1.7, 760), Vector3(-3200, 3.0, 772)],
	"brisa": [Vector3(-2680, 1.7, -2056), Vector3(-2560, 3.0, -2042)],
	"pedra_alta": [Vector3(390, 1.7, -2824), Vector3(510, 4.0, -2810)],
	"rodovia": [Vector3(-2560, 1.7, -1500), Vector3(-2540, 3.0, -1300)],
	"morro": [Vector3(-768, 1.7, 270), Vector3(-768, 60.0, -100)],
	"praia": [Vector3(300, 1.7, 2170), Vector3(120, 12.0, 2030)],
	"cais": [Vector3(1500, 1.7, 2180), Vector3(1640, 10.0, 2260)],
	"vista_cidade": [Vector3(300, 150, 2500), Vector3(0, 20.0, 1000)],
	"vista_norte": [Vector3(-200, 160, -900), Vector3(0, 20.0, 600)],
	"vista_oeste": [Vector3(-2100, 90, 300), Vector3(-1600, 10.0, 900)],
	"cruzamento": [Vector3(270, 6.0, 878), Vector3(240, 1.0, 915)],
}

var _options: Dictionary = {"views": "inicio", "hours": "12", "weather": "clear", "dir": "user://"}


func _ready() -> void:
	for argument in OS.get_cmdline_user_args():
		var parts := argument.trim_prefix("--").split("=", true, 1)
		_options[parts[0]] = parts[1] if parts.size() > 1 else "1"
	var size := String(_options.get("size", "960x540")).split("x")
	get_window().size = Vector2i(int(size[0]), int(size[1]))
	MapLayout.ensure_built()
	Weather.set_weather(StringName(_options["weather"]), true)
	var hours := String(_options["hours"]).split(",")
	Clock.set_hour(float(hours[0]))
	var world := WorldStreamer.new()
	add_child(world)
	add_child(EnvironmentRig.new())
	var camera := Camera3D.new()
	camera.far = 6000.0
	add_child(camera)
	world.focus = camera
	Game.state = Game.State.PLAYING
	for view in String(_options["views"]).split(","):
		RenderingServer.render_loop_enabled = false
		var spot: Array = VIEWS[view]
		camera.global_position = _above_ground(spot[0])
		camera.look_at(_above_ground(spot[1]))
		camera.make_current()
		var began := Time.get_ticks_msec()
		await world.prepare_area(camera.global_position)
		var limit := Time.get_ticks_msec() + 30000
		while Time.get_ticks_msec() < limit:
			await get_tree().process_frame
			if world.stats()["queued"] + world.stats()["jobs"] + world.stats()["steps"] == 0:
				break
		var load_ms := Time.get_ticks_msec() - began
		RenderingServer.render_loop_enabled = true
		for hour in hours:
			Clock.set_hour(float(hour))
			for _i in FRAMES:
				await get_tree().process_frame
			await RenderingServer.frame_post_draw
			var path := "%s/%s_%s.png" % [_options["dir"], view, hour.replace(".", "")]
			get_viewport().get_texture().get_image().save_png(path)
			print(
				(
					"shot %s | load %.1f s | %d draws, %d k tris, %d MB video"
					% [
						path.get_file(),
						load_ms / 1000.0,
						Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
						(
							Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
							/ 1000
						),
						Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576
					]
				)
			)
	get_tree().quit()


func _above_ground(point: Vector3) -> Vector3:
	return point + Vector3.UP * MapLayout.height_at(point.x, point.z)
