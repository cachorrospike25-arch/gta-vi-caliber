class_name MissionIndex
extends RefCounted
## Every mission script, in the order the journal shows them. A new mission
## file only has to be listed here.

const MAIN: Array[GDScript] = [
	preload("res://missions/data/main/m01_ferrugem_de_casa.gd"),
]
const SIDE: Array[GDScript] = []


static func scripts() -> Array[GDScript]:
	var result: Array[GDScript] = []
	result.append_array(MAIN)
	result.append_array(SIDE)
	return result
