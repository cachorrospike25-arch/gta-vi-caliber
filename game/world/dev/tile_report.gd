extends Node
## Dev tool: builds sample tiles on this thread and prints what they are made
## of, plus the triangles of every prop.
##   godot --headless --path game res://world/dev/tile_report.tscn -- [--props]

const SAMPLES: Dictionary = {
	"financeiro": Vector2(64, 832),
	"centro": Vector2(-576, 700),
	"mercado": Vector2(-776, 620),
	"orla": Vector2(-600, 1984),
	"mansoes": Vector2(-1700, 1728),
	"casas": Vector2(-1856, 448),
	"operario": Vector2(1472, -64),
	"industria": Vector2(1216, 1088),
	"porto": Vector2(1600, 1500),
	"cais": Vector2(1600, 2240),
	"pesca": Vector2(-3264, 704),
	"vila_rural": Vector2(-2624, -2112),
	"vila_serra": Vector2(448, -2752),
	"lavoura": Vector2(-2560, -1400),
	"mata": Vector2(-1100, -1700),
	"serra": Vector2(900, -2900),
	"praia": Vector2(300, 2170),
	"aeroporto": Vector2(2300, 250),
}


func _ready() -> void:
	MapLayout.ensure_built()
	RoadIndex.ensure_built()
	WorldMaterials.ensure_built()
	PropLibrary.ensure_built()
	if "--props" in OS.get_cmdline_user_args():
		_print_props()
	for label: String in SAMPLES:
		var at: Vector2 = SAMPLES[label]
		var tile := MapLayout.tile_of(at.x, at.y)
		TileBuilder.build(tile, BuildSink.Level.BASE)
		for level: BuildSink.Level in [BuildSink.Level.BASE, BuildSink.Level.NEAR]:
			_print_tile(label, TileBuilder.build(tile, level))
	get_tree().quit()


func _print_tile(label: String, output: TileOutput) -> void:
	var quads := 0
	for surface: Array in output.surfaces:
		quads += (surface[1][Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 4
	var things := PackedStringArray()
	for name: StringName in output.props:
		things.append("%s %d" % [name, (output.props[name] as PropRows).count()])
	print(
		(
			"%-11s %s %-13s %5.1f ms | %d meshes %6d quads | %3d boxes %2d hulls %2d loose %2d lamps | %s"
			% [
				label,
				"near" if output.level == BuildSink.Level.NEAR else "base",
				MapLayout.region_at(SAMPLES[label].x, SAMPLES[label].y)["style"],
				output.cost_ms,
				output.surfaces.size(),
				quads,
				output.boxes.size(),
				output.hulls.size(),
				output.loose.size(),
				output.lamps.size(),
				", ".join(things)
			]
		)
	)


func _print_props() -> void:
	for name: StringName in PropLibrary.names():
		var kind := PropLibrary.kind(name)
		var steps := PackedStringArray()
		for lod: Array in kind.lods:
			var mesh: ArrayMesh = lod[0]
			var triangles := 0
			for i in mesh.get_surface_count():
				@warning_ignore("integer_division")
				triangles += mesh.surface_get_array_index_len(i) / 3
			steps.append("%d tris to %.0f m" % [triangles, (lod[1] as Vector4).w])
		print("%-14s %s" % [name, "; ".join(steps)])
