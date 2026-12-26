class_name JunctionKit
extends RefCounted
## Traffic lights and street name plates at the crossings a tile owns.

const OUT: Array[Vector3] = [Vector3.FORWARD, Vector3.RIGHT, Vector3.BACK, Vector3.LEFT]


static func build(tile: Vector2i, sink: BuildSink) -> void:
	if sink.is_far:
		return
	var graph := MapLayout.roads()
	for node: int in RoadIndex.junctions(tile):
		if not RoadIndex.has_crosswalk(node):
			continue
		if graph.has_signals(node):
			_signals(node, sink)
		if sink.is_near:
			_name_plates(node, sink)


## Per approach: a post by the crossing, and one more head across the road.
static func _signals(node: int, sink: BuildSink) -> void:
	var at := MapLayout.roads().nodes[node] + Vector3.UP * PavingBuilder.KERB
	var half := RoadIndex.crossing(node)
	for side in 4:
		var edge := RoadIndex.arm(node, side)
		if edge == null:
			continue
		var out := OUT[side]
		var is_east_west := side % 2 == 1
		var box := half.x if is_east_west else half.y
		# Drivers come toward the node; their right hand side is here.
		var right := (-out).cross(Vector3.UP)
		var kerb := right * (edge.width * 0.5 + 0.55)
		var shift := fposmod(node % 5 * 7.0 + (16.0 if is_east_west else 0.0), 32.0) / 32.0
		var code := Color(shift, 0.0, 0.0, 0.0)
		var near := ShapeKit.frame(at + out * (box + 8.4) + kerb, out)
		sink.prop(&"signal_post", near, Color.WHITE, code)
		var beyond := ShapeKit.frame(at - out * (box + 4.6) + kerb, out)
		var is_wide := edge.width > 16.0
		sink.prop(&"signal_mast" if is_wide else &"signal_post", beyond, Color.WHITE, code)


static func _name_plates(node: int, sink: BuildSink) -> void:
	var half := RoadIndex.crossing(node)
	var at := MapLayout.roads().nodes[node] + Vector3.UP * PavingBuilder.KERB
	var names: Array[String] = ["", ""]
	for side in 4:
		var edge := RoadIndex.arm(node, side)
		if edge != null:
			names[side % 2] = edge.name
	if names[0] == "" or names[1] == "":
		return
	var spot := at + Vector3(half.x + 2.6, 0.0, half.y + 2.6)
	var post := Transform3D(Basis.IDENTITY, spot)
	var steel := sink.paint(Color("#59636A"), Mat.METAL, 110, 110)
	ShapeKit.cylinder(steel, post, 0.045, 0.045, 3.05, 6)
	# names[0] runs north-south: its plate is read from east and west.
	for i in 2:
		for face: float in [0.0, PI]:
			var turn := face + (PI * 0.5 if i == 0 else 0.0)
			var plate := Transform3D(Basis(Vector3.UP, turn), spot + Vector3.UP * (2.88 - 0.36 * i))
			SignKit.write(
				sink,
				plate,
				Vector3(0.0, 0.0, 0.05),
				0.3,
				names[i],
				SignKit.Kind.PAINTED,
				Mat.IVORY,
				Color("#1F4F7A")
			)
	sink.block(post, Vector3(0.12, 3.0, 0.12))
