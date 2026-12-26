class_name TerrainBuilder
extends RefCounted
## Natural ground of a tile: mesh arrays with material weights per vertex,
## a skirt that hides cracks towards coarser neighbours, and the height map
## for physics.

const SKIRT: float = 6.0
## Material weights by region style: dry grass, forest floor, sand, soil.
const COVER: Dictionary = {
	&"forest": [0.1, 0.85, 0.0, 0.0],
	&"mountains": [0.55, 0.3, 0.0, 0.0],
	&"farmland": [0.55, 0.0, 0.0, 0.0],
	&"wilderness": [0.45, 0.2, 0.0, 0.0],
	&"hill": [0.55, 0.15, 0.0, 0.0],
	&"park": [0.1, 0.0, 0.0, 0.0],
	&"airport": [0.4, 0.0, 0.0, 0.0],
	&"beach": [0.2, 0.0, 1.0, 0.0],
	&"ocean": [0.2, 0.0, 1.0, 0.0],
	&"luxury": [0.0, 0.0, 0.0, 0.0],
	&"mountain_town": [0.4, 0.25, 0.0, 0.0],
	&"rural_town": [0.45, 0.0, 0.0, 0.0],
}

static var _indices: PackedInt32Array = PackedInt32Array()
static var _mutex: Mutex = Mutex.new()


static func arrays(grid: GroundGrid) -> Array:
	var side := GroundGrid.SIDE
	var vertices := PackedVector3Array()
	var normals := grid.normals.duplicate()
	var colors := cover(grid.origin, side, GroundGrid.STEP, grid.heights)
	var custom := PackedByteArray()
	vertices.resize(side * side)
	var i := 0
	for iz in side:
		var z := grid.origin.y + iz * GroundGrid.STEP
		for ix in side:
			vertices[i] = Vector3(grid.origin.x + ix * GroundGrid.STEP, grid.heights[i], z)
			i += 1
	for edge in 4:
		for k in side:
			var from := _edge_index(edge, k, side)
			vertices.append(vertices[from] - Vector3(0.0, SKIRT, 0.0))
			normals.append(normals[from])
			colors.append(colors[from])
	custom.resize(vertices.size() * 4)
	for k in vertices.size():
		custom[k * 4] = grid.tile.x
		custom[k * 4 + 1] = grid.tile.y
	return pack(vertices, normals, colors, custom, indices())


static func pack(
	vertices: PackedVector3Array,
	normals: PackedVector3Array,
	colors: PackedColorArray,
	custom: PackedByteArray,
	index: PackedInt32Array
) -> Array:
	var result := []
	result.resize(Mesh.ARRAY_MAX)
	result[Mesh.ARRAY_VERTEX] = vertices
	result[Mesh.ARRAY_NORMAL] = normals
	result[Mesh.ARRAY_COLOR] = colors
	result[Mesh.ARRAY_CUSTOM0] = custom
	result[Mesh.ARRAY_INDEX] = index
	return result


## Material weights on a square grid. Regions are sampled every 16 m and
## blended, so district borders in the countryside never look ruled.
static func cover(
	origin: Vector2, side: int, step: float, heights: PackedFloat32Array
) -> PackedColorArray:
	var span := (side - 1) * step
	var coarse := maxi(int(span / 16.0) + 1, 2)
	var weights := PackedColorArray()
	var shores := PackedFloat32Array()
	for iz in coarse:
		for ix in coarse:
			var x := origin.x + span * ix / (coarse - 1.0)
			var z := origin.y + span * iz / (coarse - 1.0)
			var weight: Array = COVER.get(MapLayout.region_at(x, z)["style"], [0.2, 0.0, 0.0, 0.0])
			weights.append(Color(weight[0], weight[1], weight[2], weight[3]))
			shores.append(MapLayout.coast_distance(x, z))
	var result := PackedColorArray()
	result.resize(side * side)
	var i := 0
	for iz in side:
		var fz := iz * (coarse - 1.0) / (side - 1.0)
		var z0 := mini(int(fz), coarse - 2)
		fz -= z0
		for ix in side:
			var fx := ix * (coarse - 1.0) / (side - 1.0)
			var x0 := mini(int(fx), coarse - 2)
			fx -= x0
			var at := z0 * coarse + x0
			var top := weights[at].lerp(weights[at + 1], fx)
			var weight := top.lerp(weights[at + coarse].lerp(weights[at + coarse + 1], fx), fz)
			var shore := lerpf(
				lerpf(shores[at], shores[at + 1], fx),
				lerpf(shores[at + coarse], shores[at + coarse + 1], fx),
				fz
			)
			var y := heights[i]
			var sandy := (1.0 - smoothstep(30.0, 75.0, shore)) * (1.0 - smoothstep(3.2, 5.2, y))
			weight.b = maxf(weight.b * (1.0 - smoothstep(4.2, 5.6, y)), sandy)
			result[i] = weight
			i += 1
	return result


static func indices() -> PackedInt32Array:
	_mutex.lock()
	if _indices.is_empty():
		_indices = grid_indices(GroundGrid.SIDE)
		for edge in 4:
			var base := GroundGrid.SIDE * GroundGrid.SIDE + edge * GroundGrid.SIDE
			for k in GroundGrid.SIDE - 1:
				var a := _edge_index(edge, k, GroundGrid.SIDE)
				var b := _edge_index(edge, k + 1, GroundGrid.SIDE)
				_indices.append_array([a, b, base + k, b, base + k + 1, base + k])
	var result := _indices
	_mutex.unlock()
	return result


## Two triangles per cell, split from the right corner to the lower corner,
## which is how the physics height map splits them.
static func grid_indices(side: int) -> PackedInt32Array:
	var result := PackedInt32Array()
	for iz in side - 1:
		for ix in side - 1:
			var i := iz * side + ix
			result.append_array([i, i + 1, i + side, i + 1, i + side + 1, i + side])
	return result


## Vertices of each border, clockwise seen from above.
static func _edge_index(edge: int, k: int, side: int) -> int:
	match edge:
		0:
			return side - 1 - k
		1:
			return (side - 1 - k) * side + side - 1
		2:
			return (side - 1) * side + k
	return k * side
