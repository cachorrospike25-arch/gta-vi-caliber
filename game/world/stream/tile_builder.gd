class_name TileBuilder
extends RefCounted
## Worker entry point: composes one tile at one level from its plan.


static func build(tile: Vector2i, level: BuildSink.Level) -> TileOutput:
	var began := Time.get_ticks_usec()
	var output := TileOutput.new()
	output.tile = tile
	output.level = level
	var plan := TilePlan.of(tile)
	var sink := BuildSink.new(level)
	match plan.ground:
		TilePlan.Ground.BLOCK:
			PavingBuilder.block(plan, sink)
		TilePlan.Ground.QUAY:
			_terrain(tile, output)
			QuayBuilder.build(plan, sink)
		_:
			_terrain(tile, output)
			PavingBuilder.strips(plan, sink)
	RoadwayBuilder.build(tile, sink)
	for lot in plan.lots:
		Buildings.build(lot, sink)
	StreetLife.build(plan, sink)
	JunctionKit.build(tile, sink)
	output.take(sink)
	output.cost_ms = (Time.get_ticks_usec() - began) / 1000.0
	return output


static func _terrain(tile: Vector2i, output: TileOutput) -> void:
	var grid := GroundGrid.of(tile)
	if output.level == BuildSink.Level.BASE:
		output.surfaces.append([&"terrain", TerrainBuilder.arrays(grid), false])
	elif output.level == BuildSink.Level.NEAR:
		output.field = grid.heights.duplicate()
		for i in output.field.size():
			output.field[i] /= GroundGrid.STEP
