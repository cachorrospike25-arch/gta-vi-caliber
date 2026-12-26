class_name WardrobeData
extends RefCounted
## Data of the wardrobe, see Wardrobe. "covers" tells which skin stays
## visible: tops name the arm piece, bottoms the leg piece.

const MESHES: Dictionary = {
	&"tshirt": {"skin": &"arms", "layer": 1},
	&"jeans": {"skin": &"none"},
	&"sneakers": {"skin": &"none", "sole": 0.022},
}

const GARMENTS: Dictionary = {
	&"camiseta_lisa":
	{
		"slot": &"top",
		"name": "Camiseta lisa",
		"price": 45,
		"mesh": &"tshirt",
		"fabric": &"cotton",
		"colors": [Color(0.16, 0.33, 0.42)],
		"tier": 0,
		"tags": [&"casual"],
	},
	&"jeans_reto":
	{
		"slot": &"bottom",
		"name": "Jeans reto",
		"price": 120,
		"mesh": &"jeans",
		"fabric": &"denim",
		"colors": [Color(0.17, 0.23, 0.33), Color(0.62, 0.42, 0.2)],
		"tier": 1,
		"tags": [&"casual"],
	},
	&"tenis_lona":
	{
		"slot": &"shoes",
		"name": "Tênis de lona",
		"price": 90,
		"mesh": &"sneakers",
		"fabric": &"canvas",
		"colors": [Color(0.13, 0.15, 0.18), Color(0.85, 0.84, 0.8), Color(0.88, 0.87, 0.83)],
		"tier": 0,
		"tags": [&"casual"],
	},
}

const HAIR: Dictionary = {
	&"bald": {"name": "Careca", "price": 15},
	&"buzz": {"name": "Raspado", "price": 20},
	&"short": {"name": "Curto", "price": 25},
	&"fade": {"name": "Degradê", "price": 40, "bodies": &"male"},
	&"side_part": {"name": "Risca lateral", "price": 35},
	&"slick_back": {"name": "Para trás", "price": 35, "bodies": &"male"},
	&"receding": {"name": "Entradas", "price": 20, "bodies": &"male"},
	&"curly": {"name": "Cacheado curto", "price": 35},
	&"curly_long": {"name": "Cacheado longo", "price": 60, "bodies": &"female"},
	&"afro": {"name": "Black power", "price": 50},
	&"short_afro": {"name": "Crespo curto", "price": 30},
	&"long": {"name": "Longo liso", "price": 55},
	&"wavy": {"name": "Ondulado", "price": 55},
	&"bob": {"name": "Chanel", "price": 45, "bodies": &"female"},
	&"ponytail": {"name": "Rabo de cavalo", "price": 30},
	&"man_bun": {"name": "Coque baixo", "price": 35, "bodies": &"male"},
	&"bun": {"name": "Coque", "price": 35, "bodies": &"female"},
	&"cornrows": {"name": "Nagô", "price": 80},
	&"braids": {"name": "Tranças", "price": 120},
	&"locs": {"name": "Dreads", "price": 120},
}

const BEARDS: Dictionary = {
	&"none": {"name": "Sem barba", "price": 10},
	&"stubble": {"name": "Barba por fazer", "price": 10},
	&"mustache": {"name": "Bigode", "price": 15},
	&"goatee": {"name": "Cavanhaque", "price": 20},
	&"full": {"name": "Barba cheia", "price": 25},
	&"long": {"name": "Barba longa", "price": 30},
}

const HAIR_COLORS: Dictionary = {
	&"black": {"name": "Preto", "color": Color(0.055, 0.045, 0.04)},
	&"dark_brown": {"name": "Castanho escuro", "color": Color(0.13, 0.085, 0.06)},
	&"brown": {"name": "Castanho", "color": Color(0.24, 0.15, 0.09)},
	&"light_brown": {"name": "Castanho claro", "color": Color(0.38, 0.26, 0.16)},
	&"blond": {"name": "Loiro", "color": Color(0.62, 0.47, 0.28)},
	&"red": {"name": "Ruivo", "color": Color(0.42, 0.16, 0.07)},
	&"grey": {"name": "Grisalho", "color": Color(0.45, 0.44, 0.43)},
	&"white": {"name": "Branco", "color": Color(0.74, 0.73, 0.71)},
	&"teal": {"name": "Azul-petróleo", "color": Color(0.1, 0.36, 0.38)},
	&"wine": {"name": "Vinho", "color": Color(0.3, 0.06, 0.11)},
}
