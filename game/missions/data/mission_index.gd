class_name MissionIndex
extends RefCounted
## Every mission script, in the order the journal shows them. A new mission
## file only has to be listed here.

const MAIN: Array[GDScript] = [
	preload("res://missions/data/main/m01_ferrugem_de_casa.gd"),
	preload("res://missions/data/main/m02_peso_morto.gd"),
	preload("res://missions/data/main/m03_o_que_o_mar_devolve.gd"),
	preload("res://missions/data/main/m04_canal_dezesseis.gd"),
	preload("res://missions/data/main/m05_nove_dias.gd"),
	preload("res://missions/data/main/m06_ferrugem.gd"),
	preload("res://missions/data/main/m07_aco_seco.gd"),
	preload("res://missions/data/main/m08_doze_nomes.gd"),
]
const SIDE: Array[GDScript] = [
	preload("res://missions/data/side/s01_volta_do_porto.gd"),
	preload("res://missions/data/side/s02_mar_aberto.gd"),
	preload("res://missions/data/side/s03_quentinha.gd"),
	preload("res://missions/data/side/s04_cartao_postal.gd"),
]


static func scripts() -> Array[GDScript]:
	var result: Array[GDScript] = []
	result.append_array(MAIN)
	result.append_array(SIDE)
	return result
