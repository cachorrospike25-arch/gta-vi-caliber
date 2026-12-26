extends RefCounted
## The generated world: same tiles every time, buildings off the asphalt,
## no empty street fronts, no buried roads, no holes while flying over it.

const BASE := BuildSink.Level.BASE
const NEAR := BuildSink.Level.NEAR
## One tile per district (world position inside it).
const SAMPLES: Array[Vector2] = [
	Vector2(1088, 1600),
	Vector2(64, 832),
	Vector2(-576, 700),
	Vector2(-448, 960),
	Vector2(-600, 1984),
	Vector2(-1700, 1728),
	Vector2(-1856, 448),
	Vector2(1472, -64),
	Vector2(1216, 1088),
	Vector2(-3264, 704),
	Vector2(-2624, -2112),
	Vector2(448, -2752),
	Vector2(1600, 2240),
	Vector2(-2560, -1400),
]

var _blocks: Array[TilePlan] = []


func _init() -> void:
	MapLayout.ensure_built()
	RoadIndex.ensure_built()
	for x in range(14, 46, 2):
		for z in range(27, 48):
			var plan := TilePlan.of(Vector2i(x, z))
			if plan.ground == TilePlan.Ground.BLOCK:
				_blocks.append(plan)


func test_tiles_build_the_same_twice() -> bool:
	for at in SAMPLES:
		var tile := MapLayout.tile_of(at.x, at.y)
		for level: BuildSink.Level in [BASE, NEAR]:
			var first := TileBuilder.build(tile, level).fingerprint()
			TilePlan.clear_cache()
			if TileBuilder.build(tile, level).fingerprint() != first:
				push_error("tile %s level %d differs between builds" % [tile, level])
				return false
	return true


func test_lots_stay_inside_their_block() -> bool:
	for plan in _blocks:
		for lot in plan.lots:
			if plan.superblock != &"":
				continue
			if not plan.inner.grow(0.6).encloses(lot.rect()):
				push_error("%s %s leaves its block %s" % [lot.archetype, lot.rect(), plan.inner])
				return false
	return true


func test_lots_do_not_overlap() -> bool:
	for plan in _blocks:
		for i in plan.lots.size():
			for k in i:
				var shared := plan.lots[i].rect().intersection(plan.lots[k].rect())
				if shared.size.x > 0.6 and shared.size.y > 0.6:
					push_error("lots overlap in %s: %s" % [plan.tile, shared])
					return false
	return true


func test_solid_things_keep_off_the_asphalt() -> bool:
	var graph := MapLayout.roads()
	for at in SAMPLES:
		var tile := MapLayout.tile_of(at.x, at.y)
		if TilePlan.of(tile).ground != TilePlan.Ground.BLOCK:
			continue
		for box: Array in TileBuilder.build(tile, NEAR).boxes:
			var size: Vector3 = box[1]
			if size.y < 1.0 or size.x > 127.0:
				continue
			for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
				var spot: Vector3 = (
					box[0] * Vector3(size.x * 0.5 * corner.x, 0.0, size.z * 0.5 * corner.y)
				)
				if graph.is_on_road(spot.x, spot.z, -0.1):
					push_error("solid box on the road at %s" % spot)
					return false
	return true


func test_street_fronts_are_built_up() -> bool:
	for plan in _blocks:
		if plan.superblock != &"":
			continue
		for side in 4:
			if plan.sides[side] == null:
				continue
			var line := plan.side_frame(plan.inner, side)
			var length := plan.inner.size.x if side % 2 == 0 else plan.inner.size.y
			var empty := 0
			for i in 40:
				var spot := line * Vector3(length * ((i + 0.5) / 40.0 - 0.5), 0.0, -1.5)
				var is_used := false
				for lot in plan.lots:
					is_used = is_used or lot.rect().has_point(Vector2(spot.x, spot.z))
				empty += int(not is_used)
			if empty > 3:
				push_error("%d of 40 front metres empty in %s side %d" % [empty, plan.tile, side])
				return false
	return true


func test_winding_roads_are_never_buried() -> bool:
	for edge in MapLayout.roads().edges:
		if RoadIndex.is_grid(edge):
			continue
		var line := RoadIndex.line(edge)
		for i in range(1, line.size() - 1, 3):
			var middle := line[i].lerp(line[i + 1], 0.4)
			var along := line[i].direction_to(line[i + 1])
			var side := along.cross(Vector3.UP).normalized() * edge.width * 0.5
			for offset: float in [-0.95, 0.0, 0.95]:
				var spot := middle + side * offset
				var grid := GroundGrid.of(MapLayout.tile_of(spot.x, spot.z))
				var cover := grid.height(spot.x, spot.z) - spot.y
				if cover > 0.0:
					push_error("%s buried by %.2f m at %s" % [edge.name, cover, spot])
					return false
	return true


func test_neighbour_tiles_share_their_seam() -> bool:
	for at in [
		Vector2(-2560, -1400), Vector2(700, -1900), Vector2(-3000, 640), Vector2(2000, -1500)
	]:
		var tile := MapLayout.tile_of(at.x, at.y)
		var here := GroundGrid.of(tile)
		var east := GroundGrid.of(tile + Vector2i(1, 0))
		var south := GroundGrid.of(tile + Vector2i(0, 1))
		var side := GroundGrid.SIDE
		for i in side:
			if absf(here.heights[i * side + side - 1] - east.heights[i * side]) > 0.001:
				return false
			if absf(here.heights[(side - 1) * side + i] - south.heights[i]) > 0.001:
				return false
	return true


## Runs the streamer by hand, outside the scene tree, along a flight path.
func test_flight_leaves_no_hole() -> bool:
	var world := WorldStreamer.new()
	world._ready()
	var is_ok := true
	var from := Vector3(1000, 8, 1660)
	var to := Vector3(500, 8, 1400)
	for step in 6:
		is_ok = is_ok and _pump_until_ready(world, from.lerp(to, step / 5.0))
	is_ok = is_ok and _pump_until_ready(world, Vector3(-2560, 60, -1400))
	for _i in 60:
		world._process(0.3)
	var stats := world.stats()
	if stats["tiles"] > 140 or stats["near"] > 40:
		push_error("tiles are not released: %s" % stats)
		is_ok = false
	world._exit_tree()
	world.free()
	Game.world = null
	return is_ok


func _pump_until_ready(world: WorldStreamer, at: Vector3) -> bool:
	var limit := Time.get_ticks_msec() + 20000
	world._last_position = at
	while Time.get_ticks_msec() < limit:
		world._process(0.3)
		if world.is_ready_at(at):
			return true
		OS.delay_msec(2)
	push_error("no ground at %s after 20 s" % at)
	return false
