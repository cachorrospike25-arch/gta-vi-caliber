extends SceneTree
## Step 1 of the chart: samples MapLayout, RoadGraph and PoiCatalog into plain
## files that tools/interface/gen_map.py draws. Run from the repo root:
##   godot --headless --path game --script "$PWD/tools/interface/dump_map_fields.gd" -- <out dir>
##
## Writes height.f32 and coast.f32 (SIZE x SIZE little-endian floats, row =
## north to south) and layout.json (regions, roads, places, buildings).

const SIZE: int = 2048

var _height := PackedFloat32Array()
var _coast := PackedFloat32Array()
var _rows_height: Array[PackedFloat32Array] = []
var _rows_coast: Array[PackedFloat32Array] = []


func _initialize() -> void:
	var arguments := OS.get_cmdline_user_args()
	if arguments.is_empty():
		push_error("usage: ... -- <output directory>")
		quit(1)
		return
	var folder := arguments[0]
	DirAccess.make_dir_recursive_absolute(folder)
	MapLayout.ensure_built()
	PoiCatalog.all()
	_rows_height.resize(SIZE)
	_rows_coast.resize(SIZE)
	var started := Time.get_ticks_msec()
	var task := WorkerThreadPool.add_group_task(_sample_row, SIZE, 3)
	WorkerThreadPool.wait_for_group_task_completion(task)
	for row in SIZE:
		_height.append_array(_rows_height[row])
		_coast.append_array(_rows_coast[row])
	_store(folder.path_join("height.f32"), _height)
	_store(folder.path_join("coast.f32"), _coast)
	var file := FileAccess.open(folder.path_join("layout.json"), FileAccess.WRITE)
	file.store_string(JSON.stringify(_layout()))
	file.close()
	print("map fields: %d x %d in %d ms" % [SIZE, SIZE, Time.get_ticks_msec() - started])
	quit()


func _sample_row(row: int) -> void:
	var step := MapLayout.WORLD_HALF * 2.0 / SIZE
	var z := (row + 0.5) * step - MapLayout.WORLD_HALF
	var heights := PackedFloat32Array()
	var coasts := PackedFloat32Array()
	heights.resize(SIZE)
	coasts.resize(SIZE)
	for column in SIZE:
		var x := (column + 0.5) * step - MapLayout.WORLD_HALF
		heights[column] = MapLayout.height_at(x, z)
		coasts[column] = MapLayout.coast_distance(x, z)
	_rows_height[row] = heights
	_rows_coast[row] = coasts


func _store(path: String, values: PackedFloat32Array) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_buffer(values.to_byte_array())
	file.close()


func _layout() -> Dictionary:
	var regions: Array = []
	for region in MapLayout.REGIONS:
		var rects: Array = []
		for rect: Rect2 in region["rects"]:
			rects.append(_rect(rect))
		regions.append({"id": region["id"], "style": region["style"], "rects": rects})
	var roads: Array = []
	for edge in MapLayout.roads().edges:
		var points: Array = []
		for point in edge.points:
			points.append([point.x, point.z])
		roads.append(
			{"type": edge.type, "width": edge.width, "sidewalk": edge.sidewalk, "points": points}
		)
	var blocks: Array = []
	for block in RoadGraph.SUPERBLOCKS:
		blocks.append({"id": block["id"], "rect": _rect(block["rect"])})
	var towns: Array = []
	for rect in RoadGraph.TOWN_RECTS:
		towns.append(_rect(rect))
	return {
		"size": SIZE,
		"half": MapLayout.WORLD_HALF,
		"tile": MapLayout.TILE,
		"city": _rect(MapLayout.CITY_RECT),
		"quay": _rect(MapLayout.QUAY_RECT),
		"lake":
		[
			MapLayout.LAKE_CENTER.x,
			MapLayout.LAKE_CENTER.y,
			MapLayout.LAKE_RADIUS,
			MapLayout.LAKE_LEVEL
		],
		"regions": regions,
		"roads": roads,
		"superblocks": blocks,
		"towns": towns,
		"places": _places(),
		"sides": _tile_sides(),
	}


func _places() -> Array:
	var places: Array = []
	for poi in PoiCatalog.all():
		var pos: Vector3 = poi["pos"]
		var facing: Vector3 = poi["facing"]
		places.append(
			{
				"id": poi["id"],
				"kind": poi["kind"],
				"pos": [pos.x, pos.z],
				"facing": [facing.x, facing.z],
				"size": [poi["size"].x, poi["size"].y],
				"secret": poi["secret"],
			}
		)
	return places


## Which sides of every urban tile have a road: [tx, ty, n, s, w, e] with the
## distance from the tile border to the lot line, or -1 without a road.
func _tile_sides() -> Array:
	var graph := MapLayout.roads()
	var result: Array = []
	for ty in MapLayout.TILES:
		for tx in MapLayout.TILES:
			var tile := Vector2i(tx, ty)
			var center := MapLayout.tile_rect(tile).get_center()
			if not MapLayout.is_urban(center.x, center.y):
				continue
			var entry: Array = [tx, ty]
			for side: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
				var edge := graph.edge_on_side(tile, side)
				entry.append(-1.0 if edge == null else edge.width * 0.5 + edge.sidewalk)
			entry.append(MapLayout.region_at(center.x, center.y)["style"])
			result.append(entry)
	return result


func _rect(rect: Rect2) -> Array:
	return [rect.position.x, rect.position.y, rect.size.x, rect.size.y]
