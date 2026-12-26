class_name Gardens
extends RefCounted
## Open ground around buildings: back yards, front gardens, forecourts and
## the small leftovers between lots.

const TREES: Dictionary = {
	&"financial": [&"tree_round", &"palm_royal"],
	&"midtown": [&"tree_round", &"tree_broad", &"tree_ipe"],
	&"commercial": [&"tree_round", &"tree_small"],
	&"beachfront": [&"palm_coco", &"palm_royal"],
	&"luxury": [&"palm_royal", &"tree_broad", &"palm_coco"],
	&"residential": [&"tree_ipe", &"tree_round", &"tree_broad", &"tree_small"],
	&"workers": [&"tree_small", &"tree_broad"],
	&"industrial": [&"tree_small"],
	&"port": [&"tree_small"],
	&"fishing_town": [&"palm_coco", &"tree_small"],
	&"rural_town": [&"tree_broad", &"tree_ipe", &"tree_small"],
	&"mountain_town": [&"tree_pine", &"tree_broad"],
}


static func tree(style: StringName, random: RandomNumberGenerator) -> StringName:
	var list: Array = TREES.get(style, TREES[&"midtown"])
	return list[random.randi() % list.size()]


static func plant(
	sink: BuildSink, at: Transform3D, name: StringName, random: RandomNumberGenerator
) -> void:
	var size := random.randf_range(0.82, 1.22)
	var turned := at.rotated_local(Vector3.UP, random.randf() * TAU)
	turned.basis = turned.basis.scaled(Vector3.ONE * size)
	if sink.is_base and not sink.is_far:
		var tone := random.randf_range(0.86, 1.1)
		sink.prop(name, turned, Color(tone, random.randf_range(0.92, 1.06) * tone, tone * 0.95))
	elif sink.is_near and name.begins_with("tree") or name.begins_with("palm"):
		sink.block(Transform3D(Basis.IDENTITY, at.origin), Vector3(0.34, 3.0, 0.34))


## Yard behind a joined house: dividing walls, a tree or a shed.
static func back(lot: Lot, sink: BuildSink, depth: float) -> void:
	var room := lot.depth - depth
	if room < 3.0 or sink.is_far:
		return
	var random := lot.rng(5)
	var half := lot.width * 0.5
	var color := Mat.pick(Mat.WARM_WALLS, random).darkened(0.1)
	var spot := lot.xf.translated_local(
		Vector3(random.randf_range(-half, half) * 0.5, 0.0, -depth - room * 0.55)
	)
	if random.randf() < 0.6 and room > 5.0:
		plant(sink, spot, tree(lot.style, random), random)
	elif room > 4.0:
		if sink.is_base:
			ShapeKit.box(
				sink.paint(Color("#C9AE96"), Mat.BRICK_HOLLOW), spot, Vector3(2.4, 2.2, 2.0)
			)
		sink.block(spot, Vector3(2.4, 2.2, 2.0))
	if not sink.is_near:
		return
	var rear := -lot.depth + 0.2
	DetailKit.garden_wall(
		sink, lot.xf, Vector3(half - 0.1, 0.0, -depth), Vector3(half - 0.1, 0.0, rear), 0, color
	)
	DetailKit.garden_wall(
		sink, lot.xf, Vector3(-half, 0.0, rear), Vector3(half, 0.0, rear), 0, color
	)


## Paved forecourt with planters, trees and benches in front of a tower.
static func forecourt(
	lot: Lot, sink: BuildSink, room: float, random: RandomNumberGenerator
) -> void:
	if room < 2.5 or sink.is_far:
		return
	var count := maxi(int(lot.width / 9.0), 2)
	for i in count:
		var x := lot.width * ((i + 0.5) / count - 0.5)
		if absf(x) < 3.2:
			continue
		var at := lot.xf.translated_local(Vector3(x, 0.0, -room * 0.5))
		if sink.is_near:
			planter(sink, at, Vector3(minf(room * 0.8, 3.4), 0.5, minf(room * 0.55, 1.6)))
		plant(sink, at.translated_local(Vector3(0.0, 0.4, 0.0)), tree(lot.style, random), random)
	if sink.is_near and room > 4.0:
		for i in 2:
			var x := lot.width * (0.25 if i == 0 else -0.25)
			sink.prop(&"bench", lot.xf.translated_local(Vector3(x, 0.0, -0.9)))


static func planter(sink: BuildSink, at: Transform3D, size: Vector3) -> void:
	ShapeKit.box(sink.paint(Color("#CFCAC0"), Mat.CONCRETE), at, size, ShapeKit.SIDES)
	ShapeKit.box(
		sink.paint(Color.WHITE, Mat.HEDGE),
		at.translated_local(Vector3(0.0, 0.1, 0.0)),
		Vector3(size.x - 0.24, size.y + 0.22, size.z - 0.24)
	)
	sink.block(at, size)


## Front garden with a low wall, a gate and a path to the door.
static func front(
	lot: Lot, sink: BuildSink, room: float, door_x: float, drive_x: float, look: int
) -> void:
	if room < 2.0 or sink.is_far:
		return
	var random := lot.rng(6)
	var half := lot.width * 0.5
	var wall := Mat.pick(Mat.WARM_WALLS, random)
	if sink.is_base:
		var path := sink.surface(Color("#D9CDB6"), Mat.G_PAVERS)
		ShapeKit.floor_rect(path, lot.xf, door_x - 0.7, door_x + 0.7, -room, 0.0, 0.025)
		var drive := sink.surface(Color("#C9C2B4"), Mat.G_POURED)
		ShapeKit.floor_rect(drive, lot.xf, drive_x - 1.5, drive_x + 1.5, -room - 5.0, 0.0, 0.02)
	var stops: Array[float] = [-half, half]
	for gap: Vector2 in [Vector2(door_x, 0.7), Vector2(drive_x, 1.6)]:
		stops.append(gap.x - gap.y)
		stops.append(gap.x + gap.y)
	stops.sort()
	if sink.is_near:
		for i in range(0, stops.size() - 1, 2):
			DetailKit.garden_wall(
				sink,
				lot.xf,
				Vector3(stops[i], 0.0, -0.15),
				Vector3(stops[i + 1], 0.0, -0.15),
				look,
				wall
			)
		for x: float in [door_x - 0.7, door_x + 0.7]:
			var post := lot.xf.translated_local(Vector3(x, 0.0, -0.15))
			ShapeKit.box(sink.paint(wall.darkened(0.1), Mat.STUCCO), post, Vector3(0.3, 1.5, 0.3))
			sink.block(post, Vector3(0.3, 1.5, 0.3))
	for i in 2:
		var x := random.randf_range(-half + 1.0, half - 1.0)
		if absf(x - door_x) < 1.4 or absf(x - drive_x) < 2.3:
			continue
		var at := lot.xf.translated_local(Vector3(x, 0.0, -room * random.randf_range(0.35, 0.65)))
		if i == 0 and room > 4.0:
			plant(sink, at, tree(lot.style, random), random)
		elif sink.is_base:
			sink.prop(&"shrub", at.rotated_local(Vector3.UP, random.randf() * TAU))


## Fence lines down both sides and along the back of a detached house lot.
static func side_walls(lot: Lot, sink: BuildSink, from_z: float, color: Color) -> void:
	if not sink.is_near:
		return
	var half := lot.width * 0.5 - 0.1
	for x: float in [-half, half]:
		DetailKit.garden_wall(
			sink, lot.xf, Vector3(x, 0.0, from_z), Vector3(x, 0.0, -lot.depth + 0.2), 0, color
		)
	DetailKit.garden_wall(
		sink,
		lot.xf,
		Vector3(-half, 0.0, -lot.depth + 0.2),
		Vector3(half, 0.0, -lot.depth + 0.2),
		0,
		color
	)


## Narrow leftover between buildings: a pocket garden behind a fence.
static func pocket(lot: Lot, sink: BuildSink) -> void:
	if sink.is_far:
		return
	var random := lot.rng()
	var half := lot.width * 0.5
	if sink.is_base:
		var grass := sink.surface(Color.WHITE, Mat.G_GRASS)
		ShapeKit.floor_rect(grass, lot.xf, -half, half, -lot.depth, -0.4, 0.03)
		var path := sink.surface(Color("#D8CDB8"), Mat.G_KNOTS)
		ShapeKit.floor_rect(path, lot.xf, -0.8, 0.8, -lot.depth, 0.0, 0.04)
	var count := maxi(int(lot.depth / 8.0), 1)
	for i in count:
		var side := 1.0 if i % 2 == 0 else -1.0
		var at := lot.xf.translated_local(
			Vector3(side * maxf(half - 1.4, 0.6), 0.0, -3.0 - i * 7.5)
		)
		plant(sink, at, tree(lot.style, random), random)
	if sink.is_near and half > 1.6:
		sink.prop(
			&"bench",
			lot.xf.translated_local(Vector3(half - 0.6, 0.0, -2.0)).rotated_local(
				Vector3.UP, -PI * 0.5
			)
		)
