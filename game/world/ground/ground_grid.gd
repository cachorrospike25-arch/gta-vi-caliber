class_name GroundGrid
extends RefCounted
## Heights of one tile on a 4 m grid after streets, pavements and winding
## roads have pressed their beds into the land. Built from world position
## only, so neighbouring tiles agree along their seam. Visual mesh, collision
## and placement all use the same triangles.

const STEP: float = 4.0
const SIDE: int = 33
## Sampled one step beyond the tile for normals.
const WIDE: int = 35
const ROAD_BED: float = -0.28
const SEABED: float = -9.0
## Beside a winding road the land stays flat this far, then blends (m).
const BED_INNER: float = 5.0
const BED_BLEND: float = 15.0
const CACHE: int = 160

static var _cache: Dictionary = {}
static var _order: Array[Vector2i] = []
static var _mutex: Mutex = Mutex.new()

var tile: Vector2i
var origin: Vector2
## SIDE * SIDE heights, row by row (x fastest).
var heights: PackedFloat32Array = PackedFloat32Array()
var normals: PackedVector3Array = PackedVector3Array()
var low: float = INF
var high: float = -INF


## Shared, read-only grid of a tile (kept for a while after use).
static func of(for_tile: Vector2i) -> GroundGrid:
	_mutex.lock()
	var grid: GroundGrid = _cache.get(for_tile)
	_mutex.unlock()
	if grid != null:
		return grid
	grid = GroundGrid.new()
	grid.tile = for_tile
	grid.origin = MapLayout.tile_origin(for_tile)
	grid._sample()
	_mutex.lock()
	if not _cache.has(for_tile):
		_cache[for_tile] = grid
		_order.append(for_tile)
		if _order.size() > CACHE:
			_cache.erase(_order.pop_front())
	_mutex.unlock()
	return grid


## Height of the drawn triangle under a world position.
func height(x: float, z: float) -> float:
	var fx := clampf((x - origin.x) / STEP, 0.0, SIDE - 1.001)
	var fz := clampf((z - origin.y) / STEP, 0.0, SIDE - 1.001)
	var ix := int(fx)
	var iz := int(fz)
	fx -= ix
	fz -= iz
	var i := iz * SIDE + ix
	var right := heights[i + 1]
	var down := heights[i + SIDE]
	if fx + fz <= 1.0:
		var corner := heights[i]
		return corner + (right - corner) * fx + (down - corner) * fz
	var far := heights[i + SIDE + 1]
	return far + (down - far) * (1.0 - fx) + (right - far) * (1.0 - fz)


func normal(x: float, z: float) -> Vector3:
	var ix := clampi(roundi((x - origin.x) / STEP), 0, SIDE - 1)
	var iz := clampi(roundi((z - origin.y) / STEP), 0, SIDE - 1)
	return normals[iz * SIDE + ix]


## Steepness of the ground around a point (0 flat, 1 = 45 degrees).
func slope(x: float, z: float) -> float:
	var n := normal(x, z)
	return sqrt(maxf(1.0 - n.y * n.y, 0.0)) / maxf(n.y, 0.01)


static func level_at(x: float, z: float) -> float:
	return _shape(x, z, RoadIndex.beds(MapLayout.tile_of(x, z)))


func _sample() -> void:
	var beds := RoadIndex.beds(tile)
	var wide := PackedFloat32Array()
	wide.resize(WIDE * WIDE)
	var i := 0
	for iz in WIDE:
		var z := origin.y + (iz - 1) * STEP
		for ix in WIDE:
			wide[i] = _shape(origin.x + (ix - 1) * STEP, z, beds)
			i += 1
	heights.resize(SIDE * SIDE)
	normals.resize(SIDE * SIDE)
	i = 0
	for iz in SIDE:
		var row := (iz + 1) * WIDE + 1
		for ix in SIDE:
			var at := row + ix
			var y := wide[at]
			heights[i] = y
			low = minf(low, y)
			high = maxf(high, y)
			normals[i] = (
				Vector3(wide[at - 1] - wide[at + 1], 2.0 * STEP, wide[at - WIDE] - wide[at + WIDE])
				. normalized()
			)
			i += 1


static func _shape(x: float, z: float, beds: Array) -> float:
	var point := Vector2(x, z)
	if (
		x >= MapLayout.QUAY_RECT.position.x
		and x <= MapLayout.QUAY_RECT.end.x
		and z >= 2060.0
		and z <= MapLayout.QUAY_RECT.end.y
	):
		return SEABED
	var height := MapLayout.height_at(x, z)
	if beds.is_empty():
		return _press_streets(x, z, height)
	var bed := _press_beds(point, height, beds)
	var paved := _press_streets(x, z, bed.x)
	return minf(paved, bed.x) if bed.y > 0.0 else paved


## Winding roads: a flat bed under the asphalt and a verge beside it. Where
## two roads run side by side the lower bed wins, so neither gets buried.
## Returns the height and whether the point lies on a bed (y = 1).
static func _press_beds(point: Vector2, height: float, beds: Array) -> Vector2:
	var best := INF
	var road_y := 0.0
	var under := INF
	for bed: Array in beds:
		var from: Vector3 = bed[0]
		var to: Vector3 = bed[1]
		var ax := point.x - from.x
		var az := point.y - from.z
		var dx := to.x - from.x
		var dz := to.z - from.z
		var t := clampf((ax * dx + az * dz) / (dx * dx + dz * dz + 0.0001), 0.0, 1.0)
		ax -= dx * t
		az -= dz * t
		var gap: float = sqrt(ax * ax + az * az) - float(bed[2])
		if gap < BED_INNER:
			under = minf(under, lerpf(from.y, to.y, t))
		if gap < best:
			best = gap
			road_y = lerpf(from.y, to.y, t)
	if under < INF:
		return Vector2(under + (ROAD_BED if best < 1.0 else -0.24), 1.0)
	if best > BED_BLEND:
		return Vector2(height, 0.0)
	return Vector2(lerpf(road_y - 0.24, height, smoothstep(BED_INNER, BED_BLEND, best)), 0.0)


## Town streets: below the asphalt, level with the pavement behind it.
static func _press_streets(x: float, z: float, height: float) -> float:
	var gx := roundi(x / RoadGraph.TILE)
	var gz := roundi(z / RoadGraph.TILE)
	var arms := RoadIndex.grid_arms(Vector2i(gx, gz))
	if arms.is_empty():
		return height
	var dx := x - gx * RoadGraph.TILE
	var dz := z - gz * RoadGraph.TILE
	var hold := 0.0
	for side in 4:
		var half := arms[1 + side * 2]
		if half <= 0.0:
			continue
		var along := 0.0
		var lateral := 0.0
		match side:
			RoadIndex.NORTH:
				along = -dz
				lateral = absf(dx)
			RoadIndex.EAST:
				along = dx
				lateral = absf(dz)
			RoadIndex.SOUTH:
				along = dz
				lateral = absf(dx)
			_:
				along = -dx
				lateral = absf(dz)
		var gap := lateral if along >= 0.0 else sqrt(lateral * lateral + along * along)
		if gap < half - 0.4:
			return arms[0] + ROAD_BED
		var walk := arms[2 + side * 2]
		hold = maxf(hold, 1.0 - smoothstep(half + walk + 1.5, half + walk + 18.0, gap))
	return lerpf(height, arms[0] + 0.1, hold)
