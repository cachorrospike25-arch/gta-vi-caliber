class_name CloudDome
extends Node
## Volumetric clouds painted into a dome texture, one tile per frame. Three
## buffers: two are shown and cross-faded, the third is being painted, so the
## picture is always complete and the cost per frame is small and constant.

const TILES: int = 8
const RIM: float = 0.965
## Teleports and fast travel: beyond this the old picture is useless.
const MAX_SHIFT: float = 900.0
const SHADER: Shader = preload("res://environment/sky/cloud_dome.gdshader")

var material := ShaderMaterial.new()
## 0..1 cross-fade from `older` to `newer`.
var blend: float = 1.0

var _views: Array[SubViewport] = []
var _offsets: Array[Vector2] = [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]
## Buffer roles: indices into _views.
var _older: int = 0
var _newer: int = 1
var _back: int = 2
var _tiles: Array[Vector2i] = []
var _next_tile: int = 0
var _size: int = 0
var _repaint_frames: int = 2


func _init() -> void:
	name = "CloudDome"
	material.shader = SHADER
	for i in 3:
		var view := SubViewport.new()
		view.disable_3d = true
		view.transparent_bg = true
		view.use_hdr_2d = true
		view.gui_disable_input = true
		view.render_target_clear_mode = SubViewport.CLEAR_MODE_NEVER
		view.render_target_update_mode = SubViewport.UPDATE_DISABLED
		var brush := ColorRect.new()
		brush.material = material
		view.add_child(brush)
		add_child(view)
		_views.append(view)
	for y in TILES:
		for x in TILES:
			if tile_touches_dome(Vector2i(x, y), TILES):
				_tiles.append(Vector2i(x, y))


## True when some pixel of the tile lies inside the painted disc.
static func tile_touches_dome(tile: Vector2i, count: int) -> bool:
	var from := Vector2(tile) / count * 2.0 - Vector2.ONE
	var to := Vector2(tile + Vector2i.ONE) / count * 2.0 - Vector2.ONE
	var near := Vector2(
		0.0 if from.x * to.x < 0.0 else minf(absf(from.x), absf(to.x)),
		0.0 if from.y * to.y < 0.0 else minf(absf(from.y), absf(to.y))
	)
	return near.length() < RIM * 1.06


func configure(size: int, steps: int, light_steps: int) -> void:
	material.set_shader_parameter("march_steps", steps)
	material.set_shader_parameter("light_steps", light_steps)
	if size == _size:
		return
	_size = size
	material.set_shader_parameter("dome_size", float(size))
	for view in _views:
		view.size = Vector2i(size, size)
	repaint()


## Paints everything again at once (first frame, time skip, instant weather).
func repaint() -> void:
	_repaint_frames = 2


func older() -> Texture2D:
	return _views[_older].get_texture()


func newer() -> Texture2D:
	return _views[_newer].get_texture()


## Metres the clouds moved since a shown buffer was painted.
func shift_older(offset: Vector2) -> Vector2:
	return _offsets[_older] - offset


func shift_newer(offset: Vector2) -> Vector2:
	return _offsets[_newer] - offset


## True when a new picture starts: set the light uniforms of `material` now.
## They must not change while a picture is in progress, or tiles would differ.
func starts_picture() -> bool:
	return _next_tile == 0 or _repaint_frames > 0


## Call once per frame. Returns true when the shown buffers changed.
func advance(offset: Vector2, boil: float) -> bool:
	if _size == 0:
		return false
	if offset.distance_to(_offsets[_newer]) > MAX_SHIFT:
		repaint()
	if _repaint_frames > 0:
		_repaint_frames -= 1
		_set_offset(offset, boil)
		for i in _views.size():
			_paint(i, Rect2i(0, 0, _size, _size))
			_offsets[i] = offset
		_next_tile = 0
		blend = 1.0
		return true
	if _next_tile == 0:
		_offsets[_back] = offset
		_set_offset(offset, boil)
	var step := _size / TILES
	_paint(_back, Rect2i(_tiles[_next_tile] * step, Vector2i(step, step)))
	_next_tile += 1
	blend = float(_next_tile) / _tiles.size()
	if _next_tile < _tiles.size():
		return false
	var finished := _back
	_back = _older
	_older = _newer
	_newer = finished
	_next_tile = 0
	blend = 0.0
	return true


func _set_offset(offset: Vector2, boil: float) -> void:
	material.set_shader_parameter("cloud_offset", Vector3(offset.x, boil, offset.y))
	# A different grain per picture: the cross-fade averages it away.
	material.set_shader_parameter("jitter", randf())


func _paint(index: int, rect: Rect2i) -> void:
	var brush := _views[index].get_child(0) as ColorRect
	brush.position = rect.position
	brush.size = rect.size
	_views[index].render_target_update_mode = SubViewport.UPDATE_ONCE
