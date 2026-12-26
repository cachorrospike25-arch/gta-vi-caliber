class_name TileState
extends RefCounted
## Bookkeeping of one tile: which levels are requested, built or attached.

enum Phase { NONE, QUEUED, WORKING, ATTACHING, READY }

var tile: Vector2i
## Phase and scene root per level (index = BuildSink.Level).
var phases: Array[Phase] = [Phase.NONE, Phase.NONE, Phase.NONE]
var roots: Array[Node3D] = [null, null, null]


func is_ready(level: BuildSink.Level) -> bool:
	return phases[level] == Phase.READY


func is_idle() -> bool:
	for phase in phases:
		if phase != Phase.NONE:
			return false
	return true
