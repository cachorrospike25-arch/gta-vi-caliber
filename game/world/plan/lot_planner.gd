class_name LotPlanner
extends RefCounted
## Cuts a city block into lots: a strip of buildings along every street, then
## the space behind them. Points of interest keep their exact place.

## depth of the building strips, lot widths, share of joined walls.
const STRIPS: Dictionary = {
	&"financial": {"depth": 45.0, "min": 34.0, "max": 54.0, "party": 0.0},
	&"midtown": {"depth": 31.0, "min": 17.0, "max": 31.0, "party": 0.55},
	&"commercial": {"depth": 27.0, "min": 8.0, "max": 16.0, "party": 1.0},
	&"beachfront": {"depth": 38.0, "min": 25.0, "max": 44.0, "party": 0.1},
	&"luxury": {"depth": 50.0, "min": 40.0, "max": 58.0, "party": 0.0},
	&"residential": {"depth": 44.0, "min": 14.5, "max": 21.0, "party": 0.0},
	&"workers": {"depth": 26.0, "min": 7.0, "max": 12.0, "party": 0.9},
	&"industrial": {"depth": 50.0, "min": 40.0, "max": 66.0, "party": 0.0},
	&"port": {"depth": 48.0, "min": 40.0, "max": 70.0, "party": 0.0},
	&"fishing_town": {"depth": 24.0, "min": 8.0, "max": 13.0, "party": 0.15},
	&"rural_town": {"depth": 30.0, "min": 10.0, "max": 17.0, "party": 0.35},
	&"mountain_town": {"depth": 30.0, "min": 12.0, "max": 18.0, "party": 0.0},
}
## Shallowest lot worth building on (m).
const MIN_DEPTH: float = 14.0
## Building types by district with their share.
const MIX: Dictionary = {
	&"financial": [&"tower_glass", 5, &"tower_grid", 3, &"tower_slab", 3],
	&"midtown": [&"apartment", 7, &"office", 3, &"walkup", 2],
	&"commercial": [&"sobrado", 8, &"gallery", 3, &"office", 1],
	&"beachfront": [&"hotel", 4, &"apartment", 5],
	&"luxury": [&"villa", 1],
	&"residential": [&"house", 1],
	&"workers": [&"rowhouse", 7, &"workshop", 2, &"walkup", 1],
	&"industrial": [&"warehouse", 4, &"factory", 3, &"tankfarm", 1],
	&"port": [&"warehouse", 3, &"depot", 2],
	&"fishing_town": [&"fishing_house", 1],
	&"rural_town": [&"rowhouse", 3, &"country_house", 4],
	&"mountain_town": [&"mountain_house", 1],
}
const GROUNDS: Dictionary = {
	&"financial": [Mat.G_SLABS, Color("#CFCBC2")],
	&"midtown": [Mat.G_POURED, Color("#BDB8AD")],
	&"commercial": [Mat.G_ASPHALT_OLD, Color("#C4BDB0")],
	&"beachfront": [Mat.G_PAVERS, Color("#D8CBB4")],
	&"luxury": [Mat.G_GRASS, Color.WHITE],
	&"residential": [Mat.G_GRASS, Color("#F2EFD8")],
	&"workers": [Mat.G_POURED, Color("#B3A999")],
	&"industrial": [Mat.G_ASPHALT_OLD, Color("#B0AA9F")],
	&"port": [Mat.G_ASPHALT_OLD, Color("#BDB6A8")],
	&"fishing_town": [Mat.G_SAND, Color("#E9DCC0")],
	&"rural_town": [Mat.G_DIRT, Color("#E6D4B8")],
	&"mountain_town": [Mat.G_GRASS, Color("#DDE3C9")],
}


static func fill(plan: TilePlan) -> void:
	if plan.ground != TilePlan.Ground.BLOCK:
		return
	var surface: Array = GROUNDS.get(plan.style, GROUNDS[&"midtown"])
	plan.plots.append([plan.inner, surface[0], surface[1], 0.0])
	var random := RandomNumberGenerator.new()
	random.seed = MapLayout.tile_seed(plan.tile)
	var taken: Array[Rect2] = []
	for poi in PoiCatalog.in_tile(plan.tile):
		var lot := _poi_lot(plan, poi)
		plan.lots.append(lot)
		taken.append(lot.rect().grow(0.6))
	if plan.superblock != &"":
		return
	var rule: Dictionary = STRIPS.get(plan.style, STRIPS[&"midtown"])
	var depth: float = rule["depth"]
	var size := plan.inner.size
	var depth_z := minf(depth, size.y * 0.5 - 2.0)
	var depth_x := minf(depth, size.x * 0.5 - 2.0)
	# The pair of sides on the wider streets gets the corners.
	var rows_first := (
		maxf(plan.half[0], plan.half[2]) + random.randf() * 0.1 >= maxf(plan.half[1], plan.half[3])
	)
	for side: int in [0, 2, 1, 3] if rows_first else [1, 3, 0, 2]:
		if plan.sides[side] == null:
			continue
		var is_row := side % 2 == 0
		var length := size.x if is_row else size.y
		var from := -length * 0.5
		var to := length * 0.5
		var strip := depth_z if is_row else depth_x
		if is_row != rows_first:
			var cut := depth_x if is_row else depth_z
			from += cut if plan.sides[_left_of(side)] != null else 0.0
			to -= cut if plan.sides[_right_of(side)] != null else 0.0
		_fill_strip(plan, side, from, to, strip, rule, taken, random)
	# Second look: fronts left over beside or behind points of interest.
	if not taken.is_empty():
		for lot in plan.lots:
			taken.append(lot.rect())
		for side in 4:
			if plan.sides[side] != null:
				var half := (size.x if side % 2 == 0 else size.y) * 0.5
				_fill_strip(plan, side, -half, half, minf(depth, 30.0), rule, taken, random)


## Neighbouring sides as seen from the street: a building facing north has
## the western street on its right.
static func _right_of(side: int) -> int:
	return (side + 3) % 4


static func _left_of(side: int) -> int:
	return (side + 1) % 4


static func _poi_lot(plan: TilePlan, poi: Dictionary) -> Lot:
	var lot := Lot.new()
	var at: Vector3 = poi["pos"]
	lot.xf = ShapeKit.frame(Vector3(at.x, plan.floor_level(), at.z), poi["facing"])
	lot.width = (poi["size"] as Vector2).x
	lot.depth = (poi["size"] as Vector2).y
	lot.style = plan.style
	lot.archetype = &"poi"
	lot.poi = poi
	lot.random_seed = hash(poi["id"])
	return lot


static func _fill_strip(
	plan: TilePlan,
	side: int,
	from: float,
	to: float,
	depth: float,
	rule: Dictionary,
	taken: Array[Rect2],
	random: RandomNumberGenerator
) -> void:
	var frame := plan.side_frame(plan.inner, side)
	var length := plan.inner.size.x if side % 2 == 0 else plan.inner.size.y
	var last_look := -1
	for span in _free_spans(frame, from, to, depth, taken):
		if span.y - span.x < 4.0:
			continue
		var room := span.z
		var widths := _divide(span.y - span.x, rule, random)
		var at := span.x
		for i in widths.size():
			var lot := Lot.new()
			lot.width = widths[i]
			lot.depth = room
			lot.style = plan.style
			lot.xf = frame.translated_local(Vector3(at + widths[i] * 0.5, 0.0, 0.0))
			lot.random_seed = random.randi()
			lot.archetype = _choose(plan.style, random)
			lot.look = (last_look + 1 + random.randi() % 5) % 6
			last_look = lot.look
			var at_left := at <= -length * 0.5 + 0.5
			var at_right := at + widths[i] >= length * 0.5 - 0.5
			lot.street_left = at_left and plan.sides[_left_of(side)] != null
			lot.street_right = at_right and plan.sides[_right_of(side)] != null
			var joined := random.randf() < float(rule["party"])
			lot.party_right = joined and i < widths.size() - 1
			if i > 0:
				lot.party_left = plan.lots[-1].party_right
			if widths[i] < float(rule["min"]) * 0.55:
				lot.archetype = &"pocket"
				lot.party_right = false
				if i > 0:
					plan.lots[-1].party_right = false
					lot.party_left = false
			plan.lots.append(lot)
			at += widths[i]


## Parts of a street front that points of interest leave free: from, to and
## the depth available there.
static func _free_spans(
	frame: Transform3D, from: float, to: float, depth: float, taken: Array[Rect2]
) -> Array[Vector3]:
	var result: Array[Vector3] = [Vector3(from, to, depth)]
	var inverse := frame.affine_inverse()
	for rect in taken:
		var a := inverse * Vector3(rect.position.x, frame.origin.y, rect.position.y)
		var b := inverse * Vector3(rect.end.x, frame.origin.y, rect.end.y)
		var front := minf(-a.z, -b.z)
		if front > depth - 0.5 or maxf(-a.z, -b.z) < 0.5:
			continue
		var low := minf(a.x, b.x)
		var high := maxf(a.x, b.x)
		var next: Array[Vector3] = []
		for span in result:
			if high <= span.x or low >= span.y:
				next.append(span)
				continue
			if low - span.x > 2.5:
				next.append(Vector3(span.x, low, span.z))
			if front > MIN_DEPTH and minf(high, span.y) - maxf(low, span.x) > 2.5:
				next.append(Vector3(maxf(low, span.x), minf(high, span.y), front - 0.4))
			if span.y - high > 2.5:
				next.append(Vector3(high, span.y, span.z))
		result = next
	result.sort_custom(func(p: Vector3, q: Vector3) -> bool: return p.x < q.x)
	return result


static func _divide(
	length: float, rule: Dictionary, random: RandomNumberGenerator
) -> PackedFloat32Array:
	var low: float = rule["min"]
	var high: float = rule["max"]
	var count := maxi(roundi(length / lerpf(low, high, random.randf_range(0.35, 0.65))), 1)
	while length / count > high and count < 40:
		count += 1
	while count > 1 and length / count < low:
		count -= 1
	var shares := PackedFloat32Array()
	var total := 0.0
	for _i in count:
		var share := random.randf_range(0.8, 1.2)
		shares.append(share)
		total += share
	for i in count:
		shares[i] = shares[i] / total * length
	return shares


static func _choose(style: StringName, random: RandomNumberGenerator) -> StringName:
	var mix: Array = MIX.get(style, MIX[&"midtown"])
	var total := 0
	for i in range(1, mix.size(), 2):
		total += mix[i]
	var roll := random.randi() % total
	for i in range(1, mix.size(), 2):
		roll -= mix[i]
		if roll < 0:
			return mix[i - 1]
	return mix[0]
