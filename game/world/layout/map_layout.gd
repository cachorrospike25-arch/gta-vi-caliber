class_name MapLayout
extends RefCounted
## Single source of truth for the island of Ilhavera: 8192 x 8192 m, pure
## functions, thread-safe after ensure_built(). +X is east, +Z is south,
## sea level is y = 0. Everything spatial (terrain, traffic, NPCs, missions,
## minimap) asks this class; nobody hardcodes coordinates twice.

const WORLD_HALF: float = 4096.0
const TILE: float = 128.0
## Tiles per side; tile (0, 0) has its north-west corner at (-4096, -4096).
const TILES: int = 64
const SEA_LEVEL: float = 0.0
const CITY_RECT := Rect2(-2304, -640, 4608, 2688)
const CITY_LEVEL: float = 5.0
const HILL_CENTER := Vector2(-768, -128)
const HILL_HEIGHT: float = 92.0
const LAKE_CENTER := Vector2(2150, -1850)
const LAKE_RADIUS: float = 270.0
const LAKE_LEVEL: float = 34.0

## Flat platforms: rect, level, blend margin.
const FLAT_ZONES: Array[Dictionary] = [
	{"rect": Rect2(-2304, -640, 4608, 2688), "level": 5.0, "margin": 110.0},
	{"rect": Rect2(2560, -768, 896, 1920), "level": 6.0, "margin": 130.0},
	{"rect": Rect2(-3456, 512, 384, 384), "level": 5.0, "margin": 90.0},
	{"rect": Rect2(-2816, -2304, 512, 384), "level": 26.0, "margin": 160.0},
	{"rect": Rect2(256, -2944, 384, 384), "level": 150.0, "margin": 190.0},
]
## Quay of the port: hard seaward edge, no blending.
const QUAY_RECT := Rect2(1152, 2040, 1024, 344)

## First match wins. ped/car are base densities 0..1. style is read by World.
const REGIONS: Array[Dictionary] = [
	{
		"id": &"port",
		"name": "Porto de Ferro",
		"rects": [Rect2(1024, 1536, 1280, 512), Rect2(1152, 2048, 1024, 336)],
		"style": &"port",
		"ped": 0.25,
		"car": 0.4,
		"wealth": 0.3,
		"color": Color(0.42, 0.45, 0.5),
	},
	{
		"id": &"hill",
		"name": "Morro do Farol",
		"rects": [Rect2(-1152, -512, 768, 768)],
		"style": &"hill",
		"ped": 0.75,
		"car": 0.15,
		"wealth": 0.15,
		"color": Color(0.8, 0.5, 0.33),
	},
	{
		"id": &"financial",
		"name": "Aurora",
		"rects": [Rect2(-384, 512, 896, 768)],
		"style": &"financial",
		"ped": 0.9,
		"car": 0.95,
		"wealth": 0.85,
		"color": Color(0.36, 0.52, 0.72),
	},
	{
		"id": &"park",
		"name": "Parque das Garças",
		"rects": [Rect2(-128, 0, 512, 512)],
		"style": &"park",
		"ped": 0.6,
		"car": 0.3,
		"wealth": 0.6,
		"color": Color(0.36, 0.62, 0.35),
	},
	{
		"id": &"luxury",
		"name": "Alto Miramar",
		"rects": [Rect2(-2304, 1152, 1152, 896)],
		"style": &"luxury",
		"ped": 0.35,
		"car": 0.45,
		"wealth": 1.0,
		"color": Color(0.85, 0.75, 0.48),
	},
	{
		"id": &"beachfront",
		"name": "Orla Dourada",
		"rects": [Rect2(-1152, 1536, 2176, 512)],
		"style": &"beachfront",
		"ped": 1.0,
		"car": 0.7,
		"wealth": 0.75,
		"color": Color(0.93, 0.68, 0.45),
	},
	{
		"id": &"commercial",
		"name": "Mercado Velho",
		"rects": [Rect2(-1152, 256, 768, 1280), Rect2(-384, 1280, 1408, 256)],
		"style": &"commercial",
		"ped": 0.95,
		"car": 0.8,
		"wealth": 0.5,
		"color": Color(0.79, 0.42, 0.4),
	},
	{
		"id": &"residential",
		"name": "Jardim Ipê",
		"rects": [Rect2(-2304, -640, 1152, 1792)],
		"style": &"residential",
		"ped": 0.45,
		"car": 0.4,
		"wealth": 0.6,
		"color": Color(0.6, 0.72, 0.52),
	},
	{
		"id": &"industrial",
		"name": "Fundições",
		"rects": [Rect2(1024, 512, 1280, 1024)],
		"style": &"industrial",
		"ped": 0.25,
		"car": 0.5,
		"wealth": 0.25,
		"color": Color(0.55, 0.5, 0.46),
	},
	{
		"id": &"workers",
		"name": "Vila Operária",
		"rects": [Rect2(1024, -640, 1280, 1152)],
		"style": &"workers",
		"ped": 0.6,
		"car": 0.5,
		"wealth": 0.35,
		"color": Color(0.74, 0.58, 0.47),
	},
	{
		"id": &"midtown",
		"name": "Boa Vista",
		"rects": [Rect2(-1152, -640, 2176, 2688)],
		"style": &"midtown",
		"ped": 0.7,
		"car": 0.7,
		"wealth": 0.6,
		"color": Color(0.63, 0.6, 0.66),
	},
	{
		"id": &"airport",
		"name": "Aeroporto Albatroz",
		"rects": [Rect2(2560, -768, 896, 1920)],
		"style": &"airport",
		"ped": 0.3,
		"car": 0.35,
		"wealth": 0.6,
		"color": Color(0.5, 0.55, 0.6),
	},
	{
		"id": &"vila_cardume",
		"name": "Vila Cardume",
		"rects": [Rect2(-3456, 512, 384, 384)],
		"style": &"fishing_town",
		"ped": 0.4,
		"car": 0.25,
		"wealth": 0.35,
		"color": Color(0.4, 0.63, 0.68),
	},
	{
		"id": &"santa_brisa",
		"name": "Santa Brisa",
		"rects": [Rect2(-2816, -2304, 512, 384)],
		"style": &"rural_town",
		"ped": 0.35,
		"car": 0.25,
		"wealth": 0.35,
		"color": Color(0.76, 0.66, 0.42),
	},
	{
		"id": &"pedra_alta",
		"name": "Pedra Alta",
		"rects": [Rect2(256, -2944, 384, 384)],
		"style": &"mountain_town",
		"ped": 0.35,
		"car": 0.25,
		"wealth": 0.45,
		"color": Color(0.58, 0.6, 0.66),
	},
	{
		"id": &"farmland",
		"name": "Campo Bonança",
		"rects": [Rect2(-3500, -2700, 2150, 2060)],
		"style": &"farmland",
		"ped": 0.05,
		"car": 0.2,
		"wealth": 0.3,
		"color": Color(0.77, 0.74, 0.42),
	},
	{
		"id": &"forest",
		"name": "Mata do Silêncio",
		"rects": [Rect2(1150, -2900, 2500, 2130)],
		"style": &"forest",
		"ped": 0.04,
		"car": 0.12,
		"wealth": 0.2,
		"color": Color(0.22, 0.42, 0.26),
	},
	{
		"id": &"mountains",
		"name": "Serra Quieta",
		"rects": [Rect2(-1350, -4096, 2500, 3456)],
		"style": &"mountains",
		"ped": 0.03,
		"car": 0.12,
		"wealth": 0.2,
		"color": Color(0.45, 0.45, 0.4),
	},
]
const WILDERNESS: Dictionary = {
	"id": &"wilderness",
	"name": "Costa Selvagem",
	"rects": [],
	"style": &"wilderness",
	"ped": 0.02,
	"car": 0.1,
	"wealth": 0.2,
	"color": Color(0.52, 0.6, 0.42),
}
const OCEAN: Dictionary = {
	"id": &"ocean",
	"name": "Mar de Ilhavera",
	"rects": [],
	"style": &"ocean",
	"ped": 0.0,
	"car": 0.0,
	"wealth": 0.0,
	"color": Color(0.16, 0.34, 0.46),
}
const BEACH: Dictionary = {
	"id": &"beach",
	"name": "Praia Dourada",
	"rects": [],
	"style": &"beach",
	"ped": 0.7,
	"car": 0.0,
	"wealth": 0.6,
	"color": Color(0.91, 0.82, 0.6),
}

static var _hills: FastNoiseLite
static var _ridges: FastNoiseLite
static var _coast: FastNoiseLite
static var _roads: RoadGraph
static var _build_mutex: Mutex = Mutex.new()


## Call once from the main thread before any worker thread uses this class.
static func ensure_built() -> void:
	_build_mutex.lock()
	if _roads == null:
		_hills = _noise(1187, 1.0 / 900.0, 4, FastNoiseLite.FRACTAL_FBM)
		_ridges = _noise(4021, 1.0 / 1500.0, 5, FastNoiseLite.FRACTAL_RIDGED)
		_coast = _noise(77, 1.0 / 1100.0, 3, FastNoiseLite.FRACTAL_FBM)
		var graph := RoadGraph.new()
		graph.build()
		_roads = graph
	_build_mutex.unlock()


static func roads() -> RoadGraph:
	if _roads == null:
		ensure_built()
	return _roads


static func _noise(
	noise_seed: int, frequency: float, octaves: int, fractal: FastNoiseLite.FractalType
) -> FastNoiseLite:
	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.seed = noise_seed
	noise.frequency = frequency
	noise.fractal_type = fractal
	noise.fractal_octaves = octaves
	return noise


# --- tiles -------------------------------------------------------------------


static func tile_of(x: float, z: float) -> Vector2i:
	return Vector2i(floori((x + WORLD_HALF) / TILE), floori((z + WORLD_HALF) / TILE))


static func tile_origin(tile: Vector2i) -> Vector2:
	return Vector2(tile.x * TILE - WORLD_HALF, tile.y * TILE - WORLD_HALF)


static func tile_rect(tile: Vector2i) -> Rect2:
	return Rect2(tile_origin(tile), Vector2(TILE, TILE))


static func is_valid_tile(tile: Vector2i) -> bool:
	return tile.x >= 0 and tile.y >= 0 and tile.x < TILES and tile.y < TILES


## Stable per-tile seed: the same tile always generates the same content.
static func tile_seed(tile: Vector2i) -> int:
	return hash(Vector3i(tile.x, tile.y, 90210))


# --- terrain -----------------------------------------------------------------


## Signed distance to the coastline in metres: > 0 inland, < 0 at sea.
static func coast_distance(x: float, z: float) -> float:
	if _coast == null:
		ensure_built()
	var wobble_x := _coast.get_noise_2d(z, 311.0) * 260.0
	var wobble_z := _coast.get_noise_2d(x, -911.0) * 260.0
	# In front of the city the shore is calm so the beach is continuous.
	var city := 1.0 - smoothstep(2300.0, 2800.0, absf(x))
	var south_line := lerpf(2650.0 + wobble_z, 2262.0 + sin(x * 0.0021) * 26.0, city)
	var south := south_line - z
	var north := z + 3620.0 + wobble_z
	var west := x + 3640.0 + wobble_x
	var east := 3680.0 + wobble_x - x
	return _smooth_min(_smooth_min(south, north, 420.0), _smooth_min(west, east, 420.0), 420.0)


static func _smooth_min(a: float, b: float, k: float) -> float:
	var h := maxf(k - absf(a - b), 0.0) / k
	return minf(a, b) - h * h * k * 0.25


## Terrain without roads: used by the road builder to grade highways.
static func ground_without_roads(x: float, z: float) -> float:
	if QUAY_RECT.has_point(Vector2(x, z)):
		return CITY_LEVEL
	var coast := coast_distance(x, z)
	var height := _natural_height(x, z, coast)
	var point := Vector2(x, z)
	for zone in FLAT_ZONES:
		var margin: float = zone["margin"]
		var gap := _rect_gap(zone["rect"], point)
		if gap < margin:
			var weight := 1.0 - smoothstep(0.0, margin, gap)
			height = lerpf(height, zone["level"], weight)
	height += hill_height(x, z)
	var lake := point.distance_to(LAKE_CENTER)
	if lake < LAKE_RADIUS * 1.6:
		var bowl := LAKE_LEVEL - 14.0 + 16.0 * smoothstep(0.0, LAKE_RADIUS, lake)
		height = lerpf(bowl, height, smoothstep(LAKE_RADIUS, LAKE_RADIUS * 1.6, lake))
	return height


## Final terrain height, highways carved in. This is what you stand on.
static func height_at(x: float, z: float) -> float:
	var height := ground_without_roads(x, z)
	return roads().carve(x, z, height)


static func normal_at(x: float, z: float) -> Vector3:
	var dx := height_at(x - 1.0, z) - height_at(x + 1.0, z)
	var dz := height_at(x, z - 1.0) - height_at(x, z + 1.0)
	return Vector3(dx, 2.0, dz).normalized()


## The lighthouse hill inside the city grid (Morro do Farol).
static func hill_height(x: float, z: float) -> float:
	var offset := (Vector2(x, z) - HILL_CENTER) / 350.0
	# Superellipse so the hill fills its square block without reaching roads.
	var radius := pow(pow(absf(offset.x), 3.0) + pow(absf(offset.y), 3.0), 1.0 / 3.0)
	if radius >= 1.0:
		return 0.0
	var profile := 1.0 - smoothstep(0.08, 1.0, radius)
	return HILL_HEIGHT * profile


## Water surface at a point: sea, lake, or -INF when it cannot hold water.
static func water_level_at(x: float, z: float) -> float:
	if Vector2(x, z).distance_to(LAKE_CENTER) < LAKE_RADIUS * 1.2:
		return LAKE_LEVEL
	if coast_distance(x, z) < 60.0:
		return SEA_LEVEL
	return -INF


static func is_underwater(x: float, z: float) -> bool:
	return height_at(x, z) < water_level_at(x, z)


static func _natural_height(x: float, z: float, coast: float) -> float:
	if coast <= 0.0:
		return maxf(coast * 0.09 - 0.2, -34.0)
	var beach := 4.0 * smoothstep(0.0, 95.0, coast)
	var inland := smoothstep(70.0, 700.0, coast)
	var hills := (_hills.get_noise_2d(x, z) * 0.5 + 0.5) * 34.0
	var north := smoothstep(-900.0, -2500.0, z)
	var spine := 1.0 - smoothstep(500.0, 1900.0, absf(x - 60.0))
	var mountain := north * spine
	var ridge := pow(_ridges.get_noise_2d(x, z) * 0.5 + 0.5, 1.6)
	var forest := smoothstep(900.0, 1700.0, x) * smoothstep(-700.0, -1500.0, z)
	var relief := hills + mountain * (90.0 + ridge * 400.0) + forest * (18.0 + ridge * 95.0)
	return beach + inland * relief


## Distance from a point to a rect (0 inside).
static func _rect_gap(rect: Rect2, point: Vector2) -> float:
	var dx := maxf(maxf(rect.position.x - point.x, point.x - rect.end.x), 0.0)
	var dz := maxf(maxf(rect.position.y - point.y, point.y - rect.end.y), 0.0)
	return sqrt(dx * dx + dz * dz)


# --- regions -----------------------------------------------------------------


## Region dictionary for a point (keys: id, name, style, ped, car, wealth...).
static func region_at(x: float, z: float) -> Dictionary:
	var point := Vector2(x, z)
	for region in REGIONS:
		for rect: Rect2 in region["rects"]:
			if rect.has_point(point):
				if coast_distance(x, z) < 0.0 and not QUAY_RECT.has_point(point):
					return OCEAN
				return region
	var coast := coast_distance(x, z)
	if coast < 0.0:
		return OCEAN
	if coast < 190.0 and z > CITY_RECT.end.y and absf(x) < 2400.0:
		return BEACH
	return WILDERNESS


static func region_by_id(id: StringName) -> Dictionary:
	for region in REGIONS:
		if region["id"] == id:
			return region
	for region: Dictionary in [BEACH, WILDERNESS, OCEAN]:
		if region["id"] == id:
			return region
	return {}


static func is_urban(x: float, z: float) -> bool:
	var style: StringName = region_at(x, z)["style"]
	return (
		style
		not in [&"farmland", &"forest", &"mountains", &"wilderness", &"ocean", &"beach", &"airport"]
	)


## 0..1 activity multiplier for the hour, different per kind of region.
static func activity_at(style: StringName, hour: float) -> float:
	var day := smoothstep(5.0, 9.0, hour) * (1.0 - smoothstep(18.0, 22.0, hour))
	var evening := smoothstep(16.0, 20.0, hour) + (1.0 - smoothstep(0.0, 3.0, hour))
	match style:
		&"financial", &"port", &"industrial", &"airport":
			return clampf(0.12 + day * 0.88, 0.0, 1.0)
		&"beachfront", &"commercial":
			return clampf(0.2 + day * 0.6 + evening * 0.45, 0.0, 1.0)
		&"beach", &"park":
			return clampf(0.06 + day * 0.94, 0.0, 1.0)
	return clampf(0.15 + day * 0.65 + evening * 0.25, 0.0, 1.0)
