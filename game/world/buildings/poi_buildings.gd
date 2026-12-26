class_name PoiBuildings
extends RefCounted
## Buildings of the points of interest, at their exact place and size.


static func build(lot: Lot, sink: BuildSink) -> void:
	var random := lot.rng()
	var kind: StringName = lot.poi["kind"]
	var floor_h := 5.0
	var color := Mat.vary(Mat.WARM_WALLS[lot.random_seed % 8], random)
	var shell := Shell.create(sink, lot.xf, lot.width, lot.depth, -lot.depth * 0.5)
	shell.dress(Mat.STUCCO, color, lot.random_seed, 3.4).look(&"shop", &"home_small", &"blind")
	var y := shell.storeys(0.0, 1, floor_h, true)
	if kind in [&"safehouse", &"office", &"police", &"hospital", &"bank"]:
		shell.look(&"office_grid", &"home_wide", &"home")
		y = shell.storeys(y, 2, 3.4)
	shell.solid(0.0, y)
	shell.flat_roof(y, 0.9, Color("#A29C90"), color)
	if not sink.is_near:
		return
	var front := shell.side(0)
	Shopfront.add(sink, front, -lot.width * 0.5, lot.width * 0.5, floor_h, random, lot.poi["name"])
