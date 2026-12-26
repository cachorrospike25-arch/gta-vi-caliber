class_name StreetLife
extends RefCounted
## Everything on the pavement of one tile: lamps, trees, benches, bins, bus
## stops, news stands, café tables. Local frame of a side: x along the kerb,
## +z over the road, the pavement at negative z.

## Distance between two possible places along a pavement (m).
const STEP: float = 8.0
## Nothing this close to a corner, so crossings and turning cars stay clear.
const CORNER: float = 15.0
## How likely each thing is on a free place, by district.
const MIX: Dictionary = {
	&"financial": {&"tree": 0.44, &"planter": 0.12, &"bench": 0.08, &"bin": 0.08, &"meter": 0.05},
	&"midtown": {&"tree": 0.46, &"bench": 0.06, &"bin": 0.08, &"meter": 0.1, &"bike_rack": 0.03},
	&"commercial": {&"tree": 0.24, &"cafe_set": 0.1, &"bench": 0.08, &"bin": 0.1, &"meter": 0.08},
	&"beachfront": {&"tree": 0.46, &"bench": 0.12, &"bin": 0.08, &"cafe_set": 0.06},
	&"residential": {&"tree": 0.5, &"bin": 0.03, &"hydrant": 0.03},
	&"luxury": {&"tree": 0.62, &"garden_lamp": 0.05},
	&"workers": {&"tree": 0.2, &"bin": 0.06, &"bench": 0.03},
	&"port": {&"tree": 0.08, &"bollard": 0.12, &"bin": 0.05, &"drum": 0.04, &"pallet": 0.05},
	&"industrial": {&"tree": 0.1, &"bollard": 0.08, &"bin": 0.04},
	&"fishing_town": {&"tree": 0.24, &"nets": 0.08, &"bench": 0.06, &"crates": 0.05},
	&"rural_town": {&"tree": 0.4, &"bench": 0.08, &"bin": 0.04},
	&"mountain_town": {&"tree": 0.36, &"bench": 0.06, &"planter": 0.05},
	&"airport": {&"bollard": 0.2, &"tree": 0.1},
}
## Districts whose things keep to the borders between lots (driveways).
const DRIVEWAYS: Array[StringName] = [
	&"residential", &"luxury", &"rural_town", &"fishing_town", &"mountain_town", &"workers"
]
const LAMP_COLOR := Color(1.0, 0.8, 0.56)


static func build(plan: TilePlan, sink: BuildSink) -> void:
	if sink.is_far:
		return
	for side in 4:
		if plan.sides[side] == null or plan.walk[side] < 1.5:
			continue
		var random := RandomNumberGenerator.new()
		random.seed = hash([plan.tile, side, "pavement"])
		var frame := plan.side_frame(plan.outer, side)
		var used := _lamps(plan, sink, side, frame)
		if plan.ground != TilePlan.Ground.BLOCK:
			_promenade(plan, sink, frame, used, random)
			continue
		_keep_doors_clear(plan, side, frame, used)
		_bus_stop(plan, sink, side, frame, used, random)
		_furnish(plan, sink, side, frame, used, random)


## Lamp posts on the rhythm the road shader paints its pools of light in.
static func _lamps(
	plan: TilePlan, sink: BuildSink, side: int, frame: Transform3D
) -> PackedFloat32Array:
	var used := PackedFloat32Array()
	var edge: RoadEdge = plan.sides[side]
	var along := edge.direction(0.0)
	var is_right := along.cross(Vector3.UP).dot(-frame.basis.z) > 0.0
	var inverse := frame.affine_inverse()
	for at: float in [16.0, 80.0] if is_right else [48.0, 112.0]:
		var x := (inverse * (edge.points[0] + along * at)).x
		used.append(x)
		sink.prop(&"lamp_post", frame.translated_local(Vector3(x, 0.0, -0.55)))
		if sink.is_near:
			sink.lamp(frame * Vector3(x, 7.3, 1.9), LAMP_COLOR, 17.0)
	return used


static func _keep_doors_clear(
	plan: TilePlan, side: int, frame: Transform3D, used: PackedFloat32Array
) -> void:
	var inverse := frame.affine_inverse()
	for lot in plan.lots:
		if lot.poi.is_empty() or lot.facing().dot(TilePlan.SIDE_FACING[side]) < 0.9:
			continue
		var x := (inverse * (lot.poi["pos"] as Vector3)).x
		for offset: float in [-3.0, 0.0, 3.0]:
			used.append(x + offset)


static func _furnish(
	plan: TilePlan,
	sink: BuildSink,
	side: int,
	frame: Transform3D,
	used: PackedFloat32Array,
	random: RandomNumberGenerator
) -> void:
	var mix: Dictionary = MIX.get(plan.style, MIX[&"midtown"])
	var species := Gardens.tree(plan.style, random)
	for x in _places(plan, side, frame, random):
		var roll := random.randf()
		var tone := random.randf()
		var is_free := true
		for other in used:
			is_free = is_free and absf(other - x) > 3.6
		if not is_free:
			continue
		var chosen := &""
		for name: StringName in mix:
			roll -= mix[name]
			if roll < 0.0:
				chosen = name
				break
		if chosen == &"":
			continue
		var at := frame.translated_local(Vector3(x, 0.0, -0.95))
		match chosen:
			&"tree":
				_pit(sink, at)
				Gardens.plant(sink, at, species, random)
			&"bench":
				seat(
					sink, at.translated_local(Vector3(0.0, 0.0, -0.5)).rotated_local(Vector3.UP, PI)
				)
			&"cafe_set":
				sink.prop(chosen, at.translated_local(Vector3(0.0, 0.0, -0.6)))
			_:
				sink.prop(chosen, at.rotated_local(Vector3.UP, (tone - 0.5) * 0.2))


## Free places along a pavement, sorted: lot borders or a steady rhythm.
static func _places(
	plan: TilePlan, side: int, frame: Transform3D, random: RandomNumberGenerator
) -> PackedFloat32Array:
	var result := PackedFloat32Array()
	var half := (plan.outer.size.x if side % 2 == 0 else plan.outer.size.y) * 0.5 - CORNER
	if plan.style in DRIVEWAYS:
		var inverse := frame.affine_inverse()
		for lot in plan.lots:
			if lot.facing().dot(TilePlan.SIDE_FACING[side]) < 0.9:
				continue
			var middle := (inverse * lot.xf.origin).x
			var x := middle - lot.width * 0.5
			if absf(x) < half:
				result.append(x)
		return result
	var at := -half + random.randf_range(0.0, 3.0)
	while at < half:
		result.append(at)
		at += STEP
	return result


## Square of soil in the paving around a street tree.
static func _pit(sink: BuildSink, at: Transform3D) -> void:
	if not sink.is_near:
		return
	var soil := sink.surface(Color("#B9A892"), Mat.G_SOIL)
	ShapeKit.floor_rect(soil, at, -0.6, 0.6, -0.55, 0.55, 0.02)
	var rim := sink.paint(Color("#B7B0A2"), Mat.CONCRETE)
	for x: float in [-0.64, 0.64]:
		ShapeKit.box(rim, at.translated_local(Vector3(x, 0, 0)), Vector3(0.08, 0.05, 1.26))
	for z: float in [-0.59, 0.59]:
		ShapeKit.box(rim, at.translated_local(Vector3(0, 0, z)), Vector3(1.36, 0.05, 0.08))


## Bench with a place for somebody to sit (the slot looks along its -z).
static func seat(sink: BuildSink, at: Transform3D, kind: StringName = &"bench") -> void:
	sink.prop(kind, at)
	if sink.is_near:
		for x: float in [-0.45, 0.45]:
			sink.slot(
				&"",
				&"seat",
				at.translated_local(Vector3(x, 0.0, 0.05)).rotated_local(Vector3.UP, PI)
			)


static func _bus_stop(
	plan: TilePlan,
	sink: BuildSink,
	side: int,
	frame: Transform3D,
	used: PackedFloat32Array,
	random: RandomNumberGenerator
) -> void:
	var edge: RoadEdge = plan.sides[side]
	var share := 0.5 if edge.type == &"avenue" else 0.14
	var x := random.randf_range(-26.0, -14.0)
	if random.randf() > share or plan.walk[side] < 3.5:
		return
	for other in used:
		if absf(other - x) < 5.0:
			return
	for offset: float in [-3.2, 0.0, 3.2]:
		used.append(x + offset)
	var at := frame.translated_local(Vector3(x, 0.0, -1.6))
	if (
		random.randf() < 0.3
		and plan.style in [&"commercial", &"midtown", &"financial", &"beachfront"]
	):
		KioskKit.news_stand(sink, at.translated_local(Vector3(0.0, 0.0, -0.1)))
	else:
		KioskKit.bus_stop(sink, at, plan.tile.x * 7 + side)


## Pavement along open ground (beach, park, quay): palms, benches, lamps.
static func _promenade(
	plan: TilePlan,
	sink: BuildSink,
	frame: Transform3D,
	used: PackedFloat32Array,
	random: RandomNumberGenerator
) -> void:
	if plan.ground == TilePlan.Ground.QUAY or plan.style in [&"farmland", &"mountains", &"forest"]:
		return
	var is_beach := plan.style in [&"beach", &"ocean", &"beachfront"]
	var x := -46.0
	while x < 47.0:
		var roll := random.randf()
		var is_free := true
		for other in used:
			is_free = is_free and absf(other - x) > 3.4
		if is_free:
			var at := frame.translated_local(Vector3(x, 0.0, -0.95))
			if roll < 0.42:
				_pit(sink, at)
				Gardens.plant(sink, at, &"palm_coco" if is_beach else &"tree_ipe", random)
			elif roll < 0.62:
				seat(
					sink, at.translated_local(Vector3(0.0, 0.0, -1.6)).rotated_local(Vector3.UP, PI)
				)
			elif roll < 0.7:
				sink.prop(&"bin", at)
		x += 7.0
