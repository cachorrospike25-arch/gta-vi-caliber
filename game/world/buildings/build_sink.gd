class_name BuildSink
extends RefCounted
## Receives the geometry of one tile at one level of detail. Builders write
## the same building to it for every level and ask `is_base` / `is_near`
## which parts are wanted now. Lives on a worker thread.

## FAR: massing for the horizon. BASE: whole shapes, windows, roofs, ground.
## NEAR: everything you notice from the street, plus collision.
enum Level { FAR, BASE, NEAR }

var level: Level = Level.BASE
var is_far: bool = false
var is_base: bool = true
var is_near: bool = false

var facade: MeshBatch = MeshBatch.new(true)
var solid: MeshBatch = MeshBatch.new()
var glass: MeshBatch = MeshBatch.new()
var lattice: MeshBatch = MeshBatch.new()
var signs: MeshBatch = MeshBatch.new()
var ground: MeshBatch = MeshBatch.new(true)
## Collision: boxes [centre transform, size], convex point sets, triangles.
var boxes: Array = []
var hulls: Array[PackedVector3Array] = []
var faces: PackedVector3Array = PackedVector3Array()
## Instanced props: name -> packed instance data (20 floats each).
var props: Dictionary = {}
## Props that can be knocked over: [name, transform].
var loose: Array = []
## Lamps that may get a real light near the camera: [position, colour, range].
var lamps: Array = []
## Anything the main thread must turn into nodes: [kind, data...].
var extras: Array = []

var _blind: int = 0


func _init(for_level: Level) -> void:
	level = for_level
	is_far = level == Level.FAR
	is_base = level != Level.NEAR
	is_near = level == Level.NEAR
	_blind = FacadeStyles.id(&"blind")


## Pen for solid parts; returns the batch to write into.
func paint(color: Color, layer: int, rough: int = 0, metal: int = 0, glow: int = 0) -> MeshBatch:
	if is_far:
		facade.pen(color, layer, _blind, 0, 0)
		facade.uv2 = Vector2.ONE
		return facade
	solid.pen(color, layer, rough, metal, glow)
	return solid


## Glass pane batch; alpha is the opacity when looking straight through.
func pane(color: Color) -> MeshBatch:
	glass.pen(color)
	return glass


## Bars, fences and lattices. kind: see Lattice shader.
func mesh_wire(color: Color, kind: int) -> MeshBatch:
	lattice.pen(color, kind)
	return lattice


func surface(color: Color, layer: int, kind: int = 0, flags: int = 0) -> MeshBatch:
	ground.pen(color, kind, layer, flags, 0)
	return ground


## Collision box given like ShapeKit.box: standing on the frame's origin.
func block(xf: Transform3D, size: Vector3) -> void:
	if is_near and size.x > 0.02 and size.y > 0.02 and size.z > 0.02:
		boxes.append([xf.translated_local(Vector3(0.0, size.y * 0.5, 0.0)), size])


## Collision box between two corners in a frame.
func block_span(xf: Transform3D, low: Vector3, high: Vector3) -> void:
	var size := high - low
	block(xf.translated_local(Vector3((low.x + high.x) * 0.5, low.y, (low.z + high.z) * 0.5)), size)


## Ramp between two heights, solid down to `low.y`: from +z (low) to -z.
func ramp(xf: Transform3D, low: Vector3, high: Vector3) -> void:
	if not is_near:
		return
	(
		hulls
		. append(
			(
				xf
				* PackedVector3Array(
					[
						Vector3(low.x, low.y, high.z),
						Vector3(high.x, low.y, high.z),
						Vector3(low.x, low.y, low.z),
						Vector3(high.x, low.y, low.z),
						Vector3(low.x, high.y, low.z),
						Vector3(high.x, high.y, low.z),
					]
				)
			)
		)
	)


## Marks a place where somebody can stand, sit or serve.
func slot(poi_id: StringName, kind: StringName, xf: Transform3D) -> void:
	if is_near:
		extras.append([&"slot", poi_id, kind, xf])


## Adds one instance of a prop from the library. Call it for every level: the
## kind decides which level draws it and which one makes it solid.
func prop(
	name: StringName, xf: Transform3D, tint: Color = Color.WHITE, custom: Color = Color.BLACK
) -> void:
	var kind := PropLibrary.kind(name)
	if kind == null or is_far:
		return
	if is_near and kind.solid != Vector3.ZERO:
		if kind.mass > 0.0:
			loose.append([name, xf])
			return
		var scale := xf.basis.get_scale().x
		block(xf.orthonormalized(), kind.solid * scale)
	if is_near == kind.is_landmark:
		return
	if not props.has(name):
		props[name] = PackedFloat32Array()
	var b := xf.basis
	var o := xf.origin
	(
		(props[name] as PackedFloat32Array)
		. append_array(
			[
				b.x.x,
				b.y.x,
				b.z.x,
				o.x,
				b.x.y,
				b.y.y,
				b.z.y,
				o.y,
				b.x.z,
				b.y.z,
				b.z.z,
				o.z,
				tint.r,
				tint.g,
				tint.b,
				tint.a,
				custom.r,
				custom.g,
				custom.b,
				custom.a,
			]
		)
	)


func lamp(position: Vector3, color: Color, reach: float) -> void:
	lamps.append([position, color, reach])
