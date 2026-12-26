class_name PoiCatalog
extends RefCounted
## Every named place of Ilhavera. World builds them, Interface shows them,
## Economy sells in them, Missions happen in them.
##
## Built entries (see all()) carry: id, name, kind, region, pos (door, on the
## ground), facing (unit vector from the building toward the street), size
## (footprint: width along the street, depth), hours [open, close],
## interior (bool), secret (bool), tile (Vector2i).
##
## The building occupies `size` behind the door: its centre is
## pos - facing * size.y / 2.

## at: any point inside the block. side: which street it faces (n/s/e/w).
## along: 0..1 position along that side.
const LOTS: Array[Dictionary] = [
	# --- homes and garages ---
	{
		"id": &"home_workshop",
		"name": "Oficina Monteiro",
		"kind": &"safehouse",
		"at": [1088, 1600],
		"side": "s",
		"along": 0.5,
		"size": [18, 14]
	},
	{
		"id": &"home_hill",
		"name": "Casa do Mirante",
		"kind": &"safehouse",
		"at": [-1216, 64],
		"side": "e",
		"along": 0.5,
		"size": [12, 12],
		"price": 48000
	},
	{
		"id": &"home_midtown",
		"name": "Edifício Boa Vista",
		"kind": &"safehouse",
		"at": [576, 64],
		"side": "s",
		"along": 0.4,
		"size": [22, 18],
		"price": 165000
	},
	{
		"id": &"home_beach",
		"name": "Residencial Orla 900",
		"kind": &"safehouse",
		"at": [-576, 1984],
		"side": "s",
		"along": 0.3,
		"size": [26, 20],
		"price": 420000
	},
	{
		"id": &"home_luxury",
		"name": "Mansão Miramar",
		"kind": &"safehouse",
		"at": [-1728, 1856],
		"side": "s",
		"along": 0.5,
		"size": [34, 26],
		"price": 1850000
	},
	{
		"id": &"home_cardume",
		"name": "Chalé dos Pescadores",
		"kind": &"safehouse",
		"at": [-3392, 832],
		"side": "e",
		"along": 0.5,
		"size": [12, 10],
		"price": 39000
	},
	{
		"id": &"garage_port",
		"name": "Garagem do Cais",
		"kind": &"garage",
		"at": [1088, 1728],
		"side": "e",
		"along": 0.35,
		"size": [24, 18],
		"price": 22000
	},
	{
		"id": &"garage_center",
		"name": "Garagem Central",
		"kind": &"garage",
		"at": [-448, 704],
		"side": "e",
		"along": 0.5,
		"size": [26, 20],
		"price": 95000
	},
	{
		"id": &"garage_luxury",
		"name": "Garagem Coleção Miramar",
		"kind": &"garage",
		"at": [-1344, 1344],
		"side": "n",
		"along": 0.5,
		"size": [30, 22],
		"price": 310000
	},
	# --- vehicles ---
	{
		"id": &"dealer_popular",
		"name": "Boa Roda Seminovos",
		"kind": &"dealership",
		"at": [1344, 192],
		"side": "w",
		"along": 0.5,
		"size": [34, 24]
	},
	{
		"id": &"dealer_luxury",
		"name": "Vértice Motores",
		"kind": &"dealership",
		"at": [-1216, 1472],
		"side": "e",
		"along": 0.5,
		"size": [36, 26]
	},
	{
		"id": &"custom_port",
		"name": "Tainá Custom",
		"kind": &"custom_shop",
		"at": [1216, 1472],
		"side": "s",
		"along": 0.4,
		"size": [26, 20]
	},
	{
		"id": &"custom_city",
		"name": "Pista Livre Performance",
		"kind": &"custom_shop",
		"at": [-576, -576],
		"side": "s",
		"along": 0.5,
		"size": [26, 20]
	},
	{
		"id": &"fuel_center",
		"name": "Posto Maré Cheia",
		"kind": &"fuel",
		"at": [704, 576],
		"side": "n",
		"along": 0.5,
		"size": [28, 22]
	},
	{
		"id": &"fuel_west",
		"name": "Posto Litoral",
		"kind": &"fuel",
		"at": [-2240, 576],
		"side": "w",
		"along": 0.5,
		"size": [28, 22]
	},
	{
		"id": &"fuel_brisa",
		"name": "Posto Santa Brisa",
		"kind": &"fuel",
		"at": [-2496, -1984],
		"side": "s",
		"along": 0.5,
		"size": [28, 22]
	},
	# --- shops ---
	{
		"id": &"market_old",
		"name": "Mercadão do Sal",
		"kind": &"market",
		"at": [-704, 1088],
		"side": "e",
		"along": 0.5,
		"size": [36, 28]
	},
	{
		"id": &"store_beach",
		"name": "Conveniência Sol a Pino",
		"kind": &"convenience",
		"at": [64, 1856],
		"side": "s",
		"along": 0.6,
		"size": [16, 14]
	},
	{
		"id": &"store_workers",
		"name": "Mercearia do Nonato",
		"kind": &"convenience",
		"at": [1472, -192],
		"side": "s",
		"along": 0.5,
		"size": [14, 12]
	},
	{
		"id": &"store_ipe",
		"name": "Empório Ipê",
		"kind": &"convenience",
		"at": [-1600, 448],
		"side": "e",
		"along": 0.5,
		"size": [16, 14]
	},
	{
		"id": &"store_brisa",
		"name": "Armazém Santa Brisa",
		"kind": &"convenience",
		"at": [-2624, -2112],
		"side": "e",
		"along": 0.5,
		"size": [16, 14]
	},
	{
		"id": &"store_pedra",
		"name": "Venda da Pedra",
		"kind": &"convenience",
		"at": [448, -2752],
		"side": "w",
		"along": 0.5,
		"size": [14, 12]
	},
	{
		"id": &"clothes_old",
		"name": "Trama Popular",
		"kind": &"clothing",
		"at": [-832, 640],
		"side": "e",
		"along": 0.5,
		"size": [18, 14]
	},
	{
		"id": &"clothes_lux",
		"name": "Casa Ferraz Alfaiataria",
		"kind": &"clothing",
		"at": [-1216, 1728],
		"side": "e",
		"along": 0.4,
		"size": [20, 16]
	},
	{
		"id": &"gear_port",
		"name": "Almirante Equipamentos",
		"kind": &"gear",
		"at": [1088, 1344],
		"side": "n",
		"along": 0.5,
		"size": [16, 14]
	},
	{
		"id": &"gear_center",
		"name": "Bússola Outdoor",
		"kind": &"gear",
		"at": [832, 832],
		"side": "w",
		"along": 0.5,
		"size": [18, 14]
	},
	{
		"id": &"barber_old",
		"name": "Barbearia Navalha de Ouro",
		"kind": &"barber",
		"at": [-960, 448],
		"side": "s",
		"along": 0.6,
		"size": [12, 10]
	},
	{
		"id": &"electronics",
		"name": "Circuito Eletrônicos",
		"kind": &"electronics",
		"at": [-576, 1344],
		"side": "n",
		"along": 0.5,
		"size": [18, 14]
	},
	# --- food & nightlife ---
	{
		"id": &"rest_seafood",
		"name": "Restaurante Dona Celeste",
		"kind": &"restaurant",
		"at": [-1216, -192],
		"side": "e",
		"along": 0.5,
		"size": [18, 14]
	},
	{
		"id": &"rest_financial",
		"name": "Cristal Bistrô",
		"kind": &"restaurant",
		"at": [64, 832],
		"side": "e",
		"along": 0.5,
		"size": [20, 16]
	},
	{
		"id": &"diner_beach",
		"name": "Lanchonete Pé na Areia",
		"kind": &"restaurant",
		"at": [-320, 1984],
		"side": "s",
		"along": 0.5,
		"size": [18, 14]
	},
	{
		"id": &"rest_cardume",
		"name": "Peixaria do Zeca",
		"kind": &"restaurant",
		"at": [-3136, 704],
		"side": "w",
		"along": 0.5,
		"size": [16, 12]
	},
	{
		"id": &"cafe_ipe",
		"name": "Café Aroeira",
		"kind": &"restaurant",
		"at": [-1984, 192],
		"side": "s",
		"along": 0.5,
		"size": [14, 12]
	},
	{
		"id": &"club_neon",
		"name": "Clube Fosforescente",
		"kind": &"club",
		"at": [448, 1728],
		"side": "s",
		"along": 0.5,
		"size": [26, 22]
	},
	{
		"id": &"bar_port",
		"name": "Bar Âncora Torta",
		"kind": &"bar",
		"at": [1088, 1984],
		"side": "e",
		"along": 0.3,
		"size": [16, 14]
	},
	# --- institutions ---
	{
		"id": &"bank_central",
		"name": "Banco Ilhavera",
		"kind": &"bank",
		"at": [-64, 704],
		"side": "s",
		"along": 0.5,
		"size": [30, 22]
	},
	{
		"id": &"bank_old",
		"name": "Banco Ilhavera - Mercado",
		"kind": &"bank",
		"at": [-1088, 1216],
		"side": "e",
		"along": 0.5,
		"size": [20, 16]
	},
	{
		"id": &"realtor",
		"name": "Imobiliária Horizonte",
		"kind": &"realtor",
		"at": [320, 1088],
		"side": "s",
		"along": 0.5,
		"size": [18, 14]
	},
	{
		"id": &"police_center",
		"name": "Central da Guarda Civil",
		"kind": &"police",
		"at": [576, 960],
		"side": "e",
		"along": 0.5,
		"size": [36, 26]
	},
	{
		"id": &"police_west",
		"name": "Posto da Guarda - Ipê",
		"kind": &"police",
		"at": [-1856, 832],
		"side": "s",
		"along": 0.5,
		"size": [24, 18]
	},
	{
		"id": &"police_brisa",
		"name": "Posto da Guarda - Santa Brisa",
		"kind": &"police",
		"at": [-2752, -2240],
		"side": "e",
		"along": 0.5,
		"size": [18, 14]
	},
	{
		"id": &"hospital_main",
		"name": "Hospital Santa Aurélia",
		"kind": &"hospital",
		"at": [640, 320],
		"side": "s",
		"along": 0.5,
		"size": [60, 34]
	},
	{
		"id": &"clinic_brisa",
		"name": "Clínica Rural",
		"kind": &"hospital",
		"at": [-2368, -2240],
		"side": "s",
		"along": 0.5,
		"size": [20, 14]
	},
	{
		"id": &"brandt_tower",
		"name": "Torre Brandt",
		"kind": &"landmark",
		"at": [192, 704],
		"side": "s",
		"along": 0.5,
		"size": [44, 40]
	},
	{
		"id": &"newspaper",
		"name": "Diário da Ilha",
		"kind": &"office",
		"at": [-192, 1216],
		"side": "n",
		"along": 0.5,
		"size": [22, 18]
	},
	{
		"id": &"steelworks",
		"name": "Siderúrgica Brandt",
		"kind": &"factory",
		"at": [1792, 960],
		"side": "w",
		"along": 0.5,
		"size": [90, 60]
	},
	{
		"id": &"port_office",
		"name": "Capitania dos Portos",
		"kind": &"office",
		"at": [1216, 1984],
		"side": "n",
		"along": 0.5,
		"size": [24, 16]
	},
	{
		"id": &"stadium",
		"name": "Arena Garça Real",
		"kind": &"stadium",
		"at": [768, -128],
		"side": "s",
		"along": 0.5,
		"size": [180, 150]
	},
	{
		"id": &"mall",
		"name": "Galeria Sete Faróis",
		"kind": &"mall",
		"at": [-896, 1024],
		"side": "s",
		"along": 0.5,
		"size": [120, 80]
	},
	{
		"id": &"campus",
		"name": "Universidade de Ilhavera",
		"kind": &"campus",
		"at": [-1664, -256],
		"side": "s",
		"along": 0.5,
		"size": [110, 60]
	},
	{
		"id": &"gym",
		"name": "Academia Casco Duro",
		"kind": &"gym",
		"at": [1856, 192],
		"side": "s",
		"along": 0.5,
		"size": [20, 16]
	},
]

## Free-standing places by world position. yaw in degrees: 0 faces south.
const SITES: Array[Dictionary] = [
	{
		"id": &"lighthouse",
		"name": "Farol Velho",
		"kind": &"landmark",
		"at": [-768, -128],
		"yaw": 0,
		"size": [12, 12]
	},
	{
		"id": &"airport_terminal",
		"name": "Terminal Albatroz",
		"kind": &"airport",
		"at": [2745, 256],
		"yaw": -90,
		"size": [150, 46]
	},
	{
		"id": &"observatory",
		"name": "Observatório Serra Quieta",
		"kind": &"landmark",
		"at": [-820, -2226],
		"yaw": 0,
		"size": [26, 26],
		"secret": true
	},
	{
		"id": &"quarry",
		"name": "Pedreira Abandonada",
		"kind": &"secret",
		"at": [-1870, -1150],
		"yaw": -90,
		"size": [40, 40],
		"secret": true
	},
	{
		"id": &"forest_cabin",
		"name": "Cabana do Eremita",
		"kind": &"secret",
		"at": [2940, -2000],
		"yaw": 90,
		"size": [10, 8],
		"secret": true
	},
	{
		"id": &"cape_bunker",
		"name": "Bunker do Cabo",
		"kind": &"secret",
		"at": [3250, -2640],
		"yaw": -45,
		"size": [16, 12],
		"secret": true
	},
	{
		"id": &"shipwreck",
		"name": "Naufrágio Estrela de Ferro",
		"kind": &"secret",
		"at": [-2650, 2420],
		"yaw": 30,
		"size": [60, 14],
		"secret": true
	},
	{
		"id": &"lake_dock",
		"name": "Cais da Represa",
		"kind": &"leisure",
		"at": [2150, -1540],
		"yaw": 180,
		"size": [10, 8]
	},
	{
		"id": &"farm_bonanca",
		"name": "Fazenda Bonança",
		"kind": &"farm",
		"at": [-2560, -620],
		"yaw": 90,
		"size": [30, 20]
	},
	{
		"id": &"sawmill",
		"name": "Serraria do Vento",
		"kind": &"factory",
		"at": [1330, -1980],
		"yaw": -90,
		"size": [36, 22]
	},
	{
		"id": &"radio_mast",
		"name": "Torre da Rádio Maresia",
		"kind": &"landmark",
		"at": [420, -1480],
		"yaw": 90,
		"size": [12, 10],
		"secret": true
	},
	{
		"id": &"smugglers_cove",
		"name": "Enseada dos Contrabandistas",
		"kind": &"secret",
		"at": [-3420, -1240],
		"yaw": 90,
		"size": [14, 10],
		"secret": true
	},
]
const HOURS: Dictionary = {
	&"bank": [9, 17],
	&"dealership": [8, 20],
	&"clothing": [9, 21],
	&"realtor": [8, 18],
	&"club": [19, 5],
	&"bar": [16, 4],
	&"barber": [8, 20],
	&"electronics": [9, 21],
	&"mall": [9, 22],
	&"market": [5, 20],
	&"restaurant": [7, 24],
}
## Kinds whose building must be enterable.
const WITH_INTERIOR: Array[StringName] = [
	&"safehouse",
	&"garage",
	&"dealership",
	&"custom_shop",
	&"market",
	&"convenience",
	&"clothing",
	&"gear",
	&"barber",
	&"electronics",
	&"restaurant",
	&"club",
	&"bar",
	&"bank",
	&"realtor",
	&"police",
	&"hospital",
	&"office",
	&"gym"
]

static var _all: Array[Dictionary] = []
static var _by_id: Dictionary = {}


## All places with resolved world positions. First call must happen on the
## main thread (Main does it while loading).
static func all() -> Array[Dictionary]:
	if _all.is_empty():
		_build()
	return _all


static func get_poi(id: StringName) -> Dictionary:
	if _all.is_empty():
		_build()
	return _by_id.get(id, {})


static func of_kind(kind: StringName) -> Array[Dictionary]:
	return all().filter(func(poi: Dictionary) -> bool: return poi["kind"] == kind)


static func in_tile(tile: Vector2i) -> Array[Dictionary]:
	return all().filter(func(poi: Dictionary) -> bool: return poi["tile"] == tile)


static func nearest(kind: StringName, position: Vector3) -> Dictionary:
	var best: Dictionary = {}
	var best_gap := INF
	for poi in of_kind(kind):
		var gap := position.distance_squared_to(poi["pos"])
		if gap < best_gap:
			best_gap = gap
			best = poi
	return best


static func is_open(id: StringName, hour: float) -> bool:
	var hours: Array = get_poi(id).get("hours", [0, 24])
	if hours[0] <= hours[1]:
		return hour >= hours[0] and hour < hours[1]
	return hour >= hours[0] or hour < hours[1]


static func _build() -> void:
	var result: Array[Dictionary] = []
	for lot in LOTS:
		result.append(_finish(lot, _lot_frame(lot)))
	for site in SITES:
		var yaw := deg_to_rad(float(site["yaw"]))
		var facing := Vector3(sin(yaw), 0.0, cos(yaw))
		result.append(_finish(site, [Vector2(site["at"][0], site["at"][1]), facing]))
	for poi in result:
		_by_id[poi["id"]] = poi
	_all = result


static func _finish(source: Dictionary, frame: Array) -> Dictionary:
	var door: Vector2 = frame[0]
	var kind: StringName = source["kind"]
	var poi := {
		"id": source["id"],
		"name": source["name"],
		"kind": kind,
		"pos": Vector3(door.x, MapLayout.height_at(door.x, door.y), door.y),
		"facing": frame[1],
		"size": Vector2(source["size"][0], source["size"][1]),
		"hours": HOURS.get(kind, [0, 24]),
		"interior": kind in WITH_INTERIOR,
		"secret": source.get("secret", false),
		"price": source.get("price", 0),
	}
	var middle := door - Vector2(poi["facing"].x, poi["facing"].z) * 2.0
	poi["tile"] = MapLayout.tile_of(middle.x, middle.y)
	poi["region"] = MapLayout.region_at(middle.x, middle.y)["id"]
	return poi


## Door point and facing for a lot on one side of a city or town block.
static func _lot_frame(lot: Dictionary) -> Array:
	var point := Vector2(lot["at"][0], lot["at"][1])
	var rect := MapLayout.tile_rect(MapLayout.tile_of(point.x, point.y))
	for block in RoadGraph.SUPERBLOCKS:
		if (block["rect"] as Rect2).has_point(point):
			rect = block["rect"]
	var along: float = lot["along"]
	var facing := Vector3.ZERO
	var kerb := Vector2.ZERO
	match lot["side"]:
		"n":
			facing = Vector3(0, 0, -1)
			kerb = Vector2(lerpf(rect.position.x, rect.end.x, along), rect.position.y)
		"s":
			facing = Vector3(0, 0, 1)
			kerb = Vector2(lerpf(rect.position.x, rect.end.x, along), rect.end.y)
		"e":
			facing = Vector3(1, 0, 0)
			kerb = Vector2(rect.end.x, lerpf(rect.position.y, rect.end.y, along))
		_:
			facing = Vector3(-1, 0, 0)
			kerb = Vector2(rect.position.x, lerpf(rect.position.y, rect.end.y, along))
	# Step sideways if the point is exactly on a junction of a superblock side.
	var edge := MapLayout.roads().nearest_edge(Vector3(kerb.x, 0.0, kerb.y), 1)
	var inset := 2.0
	if edge != null:
		inset = edge.width * 0.5 + edge.sidewalk + 0.5
	return [kerb - Vector2(facing.x, facing.z) * inset, facing]
