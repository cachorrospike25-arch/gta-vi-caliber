class_name MapSheet
extends Node2D
## The chart itself in world metres (x east, y south): raster relief below,
## crisp blocks, buildings and roads above once zoomed in, the GPS route on
## top. Heavy resources are shared by every map on screen.

const CHART: String = "res://interface/map/ilhavera_chart.webp"
const PLAN: String = "res://interface/map/city_plan.res"
const DEEP_SEA := Color("1b3646")
## Zoom (pixels per metre) where the vector layers start and finish fading in.
const DETAIL_FROM: float = 0.32
const DETAIL_FULL: float = 0.55

static var _road_meshes: Array[ArrayMesh] = []

var _city: Node2D
var _roads: Node2D
var _route: MeshInstance2D
var _route_casing: MeshInstance2D
var _casing_material: ShaderMaterial
var _fill_material: ShaderMaterial
var _route_material: ShaderMaterial
var _route_casing_material: ShaderMaterial


## Builds the shared road meshes; the loading screen calls it ahead of time.
static func warm_up() -> void:
	if _road_meshes.is_empty():
		_road_meshes = MapMeshes.roads(MapLayout.roads())


func _ready() -> void:
	warm_up()
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var chart := Sprite2D.new()
	chart.texture = load(CHART)
	chart.scale = Vector2.ONE * (MapLayout.WORLD_HALF * 2.0 / chart.texture.get_width())
	add_child(chart)
	_city = Node2D.new()
	add_child(_city)
	for mesh in (load(PLAN) as MapPlan).chunks:
		_add_mesh(_city, mesh, null)
	_casing_material = _line_material(1.0, 1.5)
	_casing_material.set_shader_parameter("tint", Color("3e4953"))
	_casing_material.set_shader_parameter("tint_mix", 1.0)
	_fill_material = _line_material(1.0, 0.0)
	_roads = Node2D.new()
	add_child(_roads)
	for mesh in _road_meshes:
		_add_mesh(_roads, mesh, _casing_material)
	for mesh in _road_meshes:
		_add_mesh(_roads, mesh, _fill_material)
	_route_casing_material = _line_material(5.0, 2.0)
	_route_material = _line_material(5.0, 0.0)
	_route_casing = _add_mesh(self, null, _route_casing_material)
	_route = _add_mesh(self, null, _route_material)
	set_zoom(1.0)


func _draw() -> void:
	# Open sea around the printed area.
	draw_rect(Rect2(-20000, -20000, 40000, 40000), DEEP_SEA)


## Pixels per metre: keeps line widths and the detail level right.
func set_zoom(zoom: float) -> void:
	var detail := smoothstep(DETAIL_FROM, DETAIL_FULL, zoom)
	_city.visible = detail > 0.01
	_city.modulate.a = detail
	_roads.visible = detail > 0.01
	for material: ShaderMaterial in [_casing_material, _fill_material]:
		material.set_shader_parameter("zoom", zoom)
		material.set_shader_parameter("opacity", detail)
	for material: ShaderMaterial in [_route_material, _route_casing_material]:
		material.set_shader_parameter("zoom", zoom)


func set_route(line: PackedVector2Array, color: Color) -> void:
	_route.mesh = MapMeshes.ribbon(line, 5.0, color)
	_route_casing.mesh = MapMeshes.ribbon(line, 5.0, Color(UiPalette.DEEP, 0.85))


static func _line_material(min_px: float, grow_px: float) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = load("res://interface/shaders/map_line.gdshader")
	material.set_shader_parameter("min_px", min_px)
	material.set_shader_parameter("grow_px", grow_px)
	return material


static func _add_mesh(parent: Node2D, mesh: Mesh, material: Material) -> MeshInstance2D:
	var instance := MeshInstance2D.new()
	instance.mesh = mesh
	instance.material = material
	parent.add_child(instance)
	return instance
