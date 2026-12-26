extends SceneTree
## Dev tool: draws the whole island to a PNG (also the minimap source).
##   godot --headless --path game --script res://dev/map_image.gd -- out.png 1024


func _initialize() -> void:
	var arguments := OS.get_cmdline_user_args()
	var path: String = arguments[0] if arguments.size() > 0 else "user://map.png"
	var size: int = int(arguments[1]) if arguments.size() > 1 else 512
	var image := Image.create(size, size, false, Image.FORMAT_RGB8)
	var scale := MapLayout.WORLD_HALF * 2.0 / size
	var graph := MapLayout.roads()
	for py in size:
		for px in size:
			var x := (px + 0.5) * scale - MapLayout.WORLD_HALF
			var z := (py + 0.5) * scale - MapLayout.WORLD_HALF
			var height := MapLayout.height_at(x, z)
			var water := MapLayout.water_level_at(x, z)
			var color: Color = MapLayout.region_at(x, z)["color"]
			if height < water:
				color = Color(0.16, 0.36, 0.5).darkened(clampf((water - height) / 50.0, 0.0, 0.5))
			else:
				var slope := MapLayout.height_at(x + scale, z) - height
				color = color.lightened(clampf(slope * 0.05, -0.0, 0.3))
				color = color.darkened(clampf(-slope * 0.05, 0.0, 0.4))
				if graph.is_on_road(x, z, scale * 0.35):
					color = Color(0.95, 0.93, 0.86)
			image.set_pixel(px, py, color)
	for poi in PoiCatalog.all():
		var position: Vector3 = poi["pos"]
		var at := Vector2i(
			int((position.x + MapLayout.WORLD_HALF) / scale),
			int((position.z + MapLayout.WORLD_HALF) / scale)
		)
		var tint := Color.MAGENTA if poi["secret"] else Color.RED
		image.fill_rect(Rect2i(at - Vector2i(2, 2), Vector2i(5, 5)), tint)
	image.save_png(path)
	print("map image: %s" % path)
	quit()
