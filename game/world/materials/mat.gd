class_name Mat
extends RefCounted
## Layer numbers of the two texture arrays, shader codes and palettes.
## The order matches tools/world/wall_layers.py and ground_layers.py.

# --- walls array ---
const STUCCO: int = 0
const STUCCO_WORN: int = 1
const BRICK: int = 2
const BRICK_HOLLOW: int = 3
const CONCRETE: int = 4
const PANEL: int = 5
const PASTILHA: int = 6
const AZULEJO: int = 7
const ASHLAR: int = 8
const RUBBLE: int = 9
const CORRUGATED: int = 10
const METAL: int = 11
const PLANKS: int = 12
const SLATS: int = 13
const ROOF_TILE: int = 14
const ROOF_FLAT: int = 15
const COBOGO: int = 16
const RUST: int = 17
const TERRAZZO: int = 18
const TILE: int = 19
const WOOD_FLOOR: int = 20
const FABRIC: int = 21
const GOODS: int = 22
const PAINT: int = 23
const BOOKS: int = 24
const THATCH: int = 25
const CONTAINER: int = 26
const HEDGE: int = 27
const RUG: int = 28
const SOLAR: int = 29
const BARK: int = 30
const SCREENS: int = 31
## Add to a wall layer for surfaces the rain never reaches (interiors).
const DRY: int = 128

# --- ground array ---
const G_ASPHALT: int = 0
const G_ASPHALT_OLD: int = 1
const G_SLABS: int = 2
const G_PAVERS: int = 3
const G_TIDE: int = 4
const G_COBBLES: int = 5
const G_DIRT: int = 6
const G_GRAVEL: int = 7
const G_GRASS: int = 8
const G_DRY_GRASS: int = 9
const G_ROCK: int = 10
const G_SAND: int = 11
const G_FOREST: int = 12
const G_SOIL: int = 13
const G_POURED: int = 14
const G_KNOTS: int = 15

# --- kinds of ground surface (ground.gdshader) ---
const S_PLAIN: int = 0
const S_AVENUE: int = 1
const S_STREET: int = 2
const S_HIGHWAY: int = 3
const S_ROAD: int = 4
const S_DIRT: int = 5
const S_JUNCTION: int = 6
const S_KERB: int = 7
const S_PARKING: int = 8
const S_RUNWAY: int = 9
const S_TAXIWAY: int = 10
const S_COURT: int = 11
const S_STRIPES: int = 12

# --- brand palette (docs/GDD.md) ---
const STEEL := Color("#2B3A46")
const RUST_RED := Color("#B5532A")
const SAND := Color("#E6CFA3")
const SEA := Color("#3FA7A0")
const IVORY := Color("#F3EDE0")

const WARM_WALLS: Array[Color] = [
	Color("#F3EDE0"),
	Color("#E6CFA3"),
	Color("#D9A877"),
	Color("#C9774F"),
	Color("#D8B25E"),
	Color("#E0B7A1"),
	Color("#B9654B"),
	Color("#EFE2C6"),
]
const COOL_WALLS: Array[Color] = [
	Color("#9CC9BF"),
	Color("#7FA9B5"),
	Color("#B7C7CB"),
	Color("#5F8F93"),
	Color("#A9BFA4"),
	Color("#DDE3E0"),
	Color("#8895A8"),
]
const VIVID_WALLS: Array[Color] = [
	Color("#D08468"),
	Color("#E0BE7C"),
	Color("#7FB4AC"),
	Color("#8AA5BD"),
	Color("#CB8C93"),
	Color("#A5BA8E"),
	Color("#EBDDA6"),
	Color("#A99BB8"),
	Color("#EFE6D2"),
	Color("#DBAE8C"),
]
const AWNINGS: Array[Color] = [
	Color("#B5532A"),
	Color("#2F6F73"),
	Color("#C79A3A"),
	Color("#7D2F35"),
	Color("#3B5B49"),
	Color("#E8DCC2"),
	Color("#34506E"),
]
const ROOF_TILES: Array[Color] = [
	Color("#B4623F"),
	Color("#A4553A"),
	Color("#C27A54"),
	Color("#8F5240"),
	Color("#B98263"),
]
const METAL_DARK := Color("#3A3F44")
const METAL_LIGHT := Color("#AEB4B7")
const CONCRETE_GRAY := Color("#B9B5AC")
const WOOD_DARK := Color("#6B4A32")
const WOOD_LIGHT := Color("#B98F63")


static func pick(list: Array[Color], rng: RandomNumberGenerator) -> Color:
	return list[rng.randi() % list.size()]


## Small brightness and warmth change, so equal paints never match exactly.
static func vary(color: Color, rng: RandomNumberGenerator, amount: float = 0.06) -> Color:
	var light := 1.0 + rng.randf_range(-amount, amount)
	var warm := rng.randf_range(-amount, amount) * 0.4
	return Color(
		clampf(color.r * light + warm, 0.0, 1.0),
		clampf(color.g * light, 0.0, 1.0),
		clampf(color.b * light - warm, 0.0, 1.0),
		color.a
	)
