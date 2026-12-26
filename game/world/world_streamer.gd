class_name WorldStreamer
extends Node3D
## STUB (owner: World). Bare terrain around the focus so other modules can
## stand and drive on the real map. The World module replaces the internals
## and keeps this public API.

signal area_ready(center: Vector3)

const STUB_RADIUS: int = 2
const CELLS: int = 32

## Node whose surroundings stay loaded (player, vehicle, or free camera).
var focus: Node3D = null

var _tiles: Dictionary = {}


func _ready() -> void:
	add_to_group("world")
	Game.world = self


func _process(_delta: float) -> void:
	if focus == null:
		return
	var center := MapLayout.tile_of(focus.global_position.x, focus.global_position.z)
	for tile in _wanted(center):
		if not _tiles.has(tile):
			_tiles[tile] = _build(tile)
			return


## Loads everything needed to stand at `position`; returns when solid.
func prepare_area(position: Vector3) -> void:
	for tile in _wanted(MapLayout.tile_of(position.x, position.z)):
		if not _tiles.has(tile):
			_tiles[tile] = _build(tile)
	await get_tree().physics_frame
	area_ready.emit(position)


## True when collision exists under `position` (spawners must check this).
func is_ready_at(position: Vector3) -> bool:
	return _tiles.has(MapLayout.tile_of(position.x, position.z))


func _wanted(center: Vector2i) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	for dx in range(-STUB_RADIUS, STUB_RADIUS + 1):
		for dz in range(-STUB_RADIUS, STUB_RADIUS + 1):
			result.append(center + Vector2i(dx, dz))
	return result


func _build(tile: Vector2i) -> Node3D:
	var origin := MapLayout.tile_origin(tile)
	var step := MapLayout.TILE / CELLS
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for iz in CELLS + 1:
		for ix in CELLS + 1:
			var x := origin.x + ix * step
			var z := origin.y + iz * step
			tool.add_vertex(Vector3(x, MapLayout.height_at(x, z), z))
	for iz in CELLS:
		for ix in CELLS:
			var i := iz * (CELLS + 1) + ix
			for index: int in [i, i + 1, i + CELLS + 1, i + 1, i + CELLS + 2, i + CELLS + 1]:
				tool.add_index(index)
	tool.generate_normals()
	var instance := MeshInstance3D.new()
	instance.mesh = tool.commit()
	var material := StandardMaterial3D.new()
	material.albedo_color = MapLayout.region_at(origin.x + 64.0, origin.y + 64.0)["color"]
	instance.material_override = material
	add_child(instance)
	instance.create_trimesh_collision()
	return instance
