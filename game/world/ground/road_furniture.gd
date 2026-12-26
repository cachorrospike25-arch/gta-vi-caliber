class_name RoadFurniture
extends RefCounted
## Things that stand along roads outside town: guard rails, median barrier,
## reflector posts.


static func rails(
	sink: BuildSink, edge: RoadEdge, a: Vector3, b: Vector3, right_a: Vector3, right_b: Vector3
) -> void:
	var highway := edge.type == &"highway"
	if highway:
		_barrier(sink, a, b)
	for side: float in [1.0, -1.0]:
		var from := a + right_a * side * 1.06
		var to := b + right_b * side * 1.06
		# Rails only where the land falls away beside the road.
		var out := right_a.normalized() * side
		var beyond := (from + to) * 0.5 + out * 9.0
		var drop := from.y - GroundGrid.level_at(beyond.x, beyond.z)
		if drop > (1.6 if highway else 2.4):
			_guard_rail(sink, from, to, out)
		elif highway:
			_reflector(sink, from, out)


static func _guard_rail(sink: BuildSink, from: Vector3, to: Vector3, out: Vector3) -> void:
	var steel := sink.paint(Color("#B9BDBB"), Mat.METAL, 100, 190)
	var up := Vector3.UP * 0.62
	ShapeKit.beam(steel, from + up, to + up, 0.06, 0.3, Vector3.UP, false)
	var length := from.distance_to(to)
	var posts := maxi(roundi(length / 4.0), 1)
	for i in posts:
		var at := from.lerp(to, (i + 0.5) / posts) + out * 0.08
		ShapeKit.box(
			steel,
			ShapeKit.frame(at - Vector3.UP * 0.4, out),
			Vector3(0.1, 1.05, 0.12),
			ShapeKit.SIDES
		)
	var middle := (from + to) * 0.5
	var along := from.direction_to(to)
	var side := along.cross(Vector3.UP).normalized()
	sink.boxes.append(
		[
			Transform3D(
				Basis(side, side.cross(along).normalized(), -along), middle + Vector3.UP * 0.45
			),
			Vector3(0.14, 0.9, length)
		]
	)


static func _barrier(sink: BuildSink, a: Vector3, b: Vector3) -> void:
	var stone := sink.paint(Color("#C9C6BD"), Mat.CONCRETE)
	ShapeKit.beam(
		stone, a + Vector3.UP * 0.12, b + Vector3.UP * 0.12, 0.62, 0.28, Vector3.UP, false
	)
	ShapeKit.beam(
		stone, a + Vector3.UP * 0.55, b + Vector3.UP * 0.55, 0.24, 0.62, Vector3.UP, false
	)
	var along := a.direction_to(b)
	var side := along.cross(Vector3.UP).normalized()
	sink.boxes.append(
		[
			Transform3D(
				Basis(side, side.cross(along).normalized(), -along),
				(a + b) * 0.5 + Vector3.UP * 0.43
			),
			Vector3(0.5, 0.88, a.distance_to(b))
		]
	)


static func _reflector(sink: BuildSink, at: Vector3, out: Vector3) -> void:
	var frame := ShapeKit.frame(at + out * 0.5 - Vector3.UP * 0.2, out)
	ShapeKit.box(sink.paint(Color("#F1F1EC"), Mat.PAINT, 120), frame, Vector3(0.12, 1.1, 0.06))
	var glow := sink.paint(Color("#FF9A3C"), Mat.PAINT, 60, 0, 40)
	ShapeKit.box(
		glow,
		frame.translated_local(Vector3(0.0, 0.8, 0.0)),
		Vector3(0.13, 0.16, 0.07),
		ShapeKit.SIDES
	)
