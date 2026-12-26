class_name TilePlan
extends RefCounted
## What stands on one tile: streets around it, ground type, lots. Pure data
## worked out from the layout with the tile's own seed; every detail level of
## the tile is built from the same plan.

enum Ground { BLOCK, OPEN, QUAY }

const SIDE_FACING: Array[Vector3] = [Vector3.FORWARD, Vector3.RIGHT, Vector3.BACK, Vector3.LEFT]

static var _cache: Dictionary = {}
static var _order: Array[Vector2i] = []
static var _mutex: Mutex = Mutex.new()

var tile: Vector2i
var origin: Vector2
var ground: Ground = Ground.OPEN
var style: StringName
var superblock: StringName = &""
## Height of the streets around the block.
var level: float = 0.0
## RoadEdge or null for north, east, south, west.
var sides: Array = [null, null, null, null]
## Distance from the tile border to the kerb, and pavement width, per side.
var half: PackedFloat32Array = PackedFloat32Array([0, 0, 0, 0])
var walk: PackedFloat32Array = PackedFloat32Array([0, 0, 0, 0])
## World rectangle inside the kerbs, and inside the pavements.
var outer: Rect2
var inner: Rect2
var lots: Array[Lot] = []
## Flat surfaces on the block: [Rect2, ground layer, tint, height above it].
var plots: Array = []


static func of(for_tile: Vector2i) -> TilePlan:
	_mutex.lock()
	var plan: TilePlan = _cache.get(for_tile)
	_mutex.unlock()
	if plan != null:
		return plan
	plan = TilePlan.new()
	plan._make(for_tile)
	_mutex.lock()
	if not _cache.has(for_tile):
		_cache[for_tile] = plan
		_order.append(for_tile)
		if _order.size() > 900:
			_cache.erase(_order.pop_front())
	_mutex.unlock()
	return plan


static func clear_cache() -> void:
	_mutex.lock()
	_cache.clear()
	_order.clear()
	_mutex.unlock()


static func is_town(x: float, z: float) -> bool:
	for zone in MapLayout.FLAT_ZONES:
		var rect: Rect2 = zone["rect"]
		if rect.has_point(Vector2(x, z)):
			return absf(rect.position.x - 2560.0) > 1.0 or absf(rect.position.y + 768.0) > 1.0
	return false


func center() -> Vector2:
	return origin + Vector2.ONE * MapLayout.TILE * 0.5


func has_street() -> bool:
	return sides[0] != null or sides[1] != null or sides[2] != null or sides[3] != null


## Height of pavements, yards and ground floors.
func floor_level() -> float:
	return level + PavingBuilder.KERB


## Frame standing in the middle of one side of `rect`, facing its street.
func side_frame(rect: Rect2, side: int) -> Transform3D:
	var middle := rect.get_center()
	var at := Vector3(middle.x, floor_level(), middle.y)
	at += SIDE_FACING[side] * (rect.size.y if side % 2 == 0 else rect.size.x) * 0.5
	return ShapeKit.frame(at, SIDE_FACING[side])


func _make(for_tile: Vector2i) -> void:
	tile = for_tile
	origin = MapLayout.tile_origin(tile)
	var middle := center()
	style = MapLayout.region_at(middle.x, middle.y)["style"]
	superblock = RoadGraph.superblock_at(middle.x, middle.y)
	sides = RoadIndex.sides(tile)
	var is_quay := MapLayout.QUAY_RECT.has_point(middle)
	if is_quay:
		ground = Ground.QUAY
	elif is_town(middle.x, middle.y) and superblock not in [&"hill", &"park", &"golf"]:
		ground = Ground.BLOCK
	level = MapLayout.CITY_LEVEL
	for side in 4:
		var edge: RoadEdge = sides[side]
		if edge != null:
			half[side] = edge.width * 0.5
			walk[side] = edge.sidewalk
			level = edge.points[0].y
	if ground == Ground.BLOCK and not has_street():
		level = MapLayout.ground_without_roads(middle.x, middle.y)
	var size := Vector2.ONE * MapLayout.TILE
	outer = Rect2(origin, size).grow_individual(-half[3], -half[0], -half[1], -half[2])
	inner = outer.grow_individual(-walk[3], -walk[0], -walk[1], -walk[2])
	LotPlanner.fill(self)
