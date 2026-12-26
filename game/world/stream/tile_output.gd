class_name TileOutput
extends RefCounted
## What a worker job prepared for one tile at one level: packed arrays only,
## ready to become meshes, shapes and instances on the main thread.

## Largest surface uploaded in one step (quads).
const CHUNK: int = 4500

var tile: Vector2i
var level: BuildSink.Level
## [material name, surface arrays, casts shadows]
var surfaces: Array = []
var boxes: Array = []
var hulls: Array[PackedVector3Array] = []
var faces: PackedVector3Array = PackedVector3Array()
## Height map samples (already divided by the grid step) or empty.
var field: PackedFloat32Array = PackedFloat32Array()
var props: Dictionary = {}
## Lowest and highest instance per prop name.
var spans: Dictionary = {}
var loose: Array = []
var lamps: Array = []
var extras: Array = []
## Worker time spent, for the statistics.
var cost_ms: float = 0.0


func add_batch(material: StringName, batch: MeshBatch, shadows: bool = true) -> void:
	for arrays in batch.to_chunks(CHUNK):
		surfaces.append([material, arrays, shadows])


func take(sink: BuildSink) -> void:
	add_batch(&"ground", sink.ground, false)
	add_batch(&"facade", sink.facade)
	add_batch(&"surface", sink.solid)
	add_batch(&"signs", sink.signs, false)
	add_batch(&"lattice", sink.lattice, false)
	add_batch(&"glass", sink.glass, false)
	boxes = sink.boxes
	hulls = sink.hulls
	faces = sink.faces
	props = sink.props
	loose = sink.loose
	for name: StringName in props:
		var data: PackedFloat32Array = props[name]
		var low := INF
		var high := -INF
		for i in range(7, data.size(), 20):
			low = minf(low, data[i])
			high = maxf(high, data[i])
		spans[name] = Vector2(low, high)
	lamps = sink.lamps
	extras = sink.extras


## Order-independent summary used by tests to compare two builds.
func fingerprint() -> int:
	var parts := []
	for surface: Array in surfaces:
		var arrays: Array = surface[1]
		parts.append(hash(arrays[Mesh.ARRAY_VERTEX]))
		parts.append(hash(arrays[Mesh.ARRAY_COLOR]))
		parts.append(hash(arrays[Mesh.ARRAY_CUSTOM0]))
	parts.append(boxes.size())
	parts.append(hash(field))
	for name: StringName in props:
		parts.append(hash(props[name]))
	return hash(parts)
