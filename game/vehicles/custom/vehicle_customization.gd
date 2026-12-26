class_name VehicleCustomization
extends RefCounted
## What a workshop can change, and how the saved dictionary becomes looks and
## numbers. Keys of Vehicle.customization are the slots below; each option
## carries the `value` to store under its slot.
##
## color / color2 / rim_color / neon: Color. finish: 0 gloss, 1 metallic,
## 2 matte, 3 pearl. two_tone: 0 none, 1 roof, 2 lower body, 3 stripes,
## 4 bonnet. rim, tyre, spoiler, kit, horn: ids. suspension: metres.
## tint 0..1. plate: text. engine, brakes, turbo, grip: stage 0..3.

const SLOTS: Dictionary = {
	"color": "Cor",
	"finish": "Acabamento",
	"two_tone": "Pintura em dois tons",
	"color2": "Segunda cor",
	"rim": "Rodas",
	"rim_color": "Cor das rodas",
	"tyre": "Pneus",
	"suspension": "Suspensão",
	"spoiler": "Aerofólio",
	"kit": "Saias e para-choques",
	"tint": "Película dos vidros",
	"neon": "Neon",
	"plate_style": "Placa",
	"horn": "Buzina",
	"engine": "Motor",
	"brakes": "Freios",
	"turbo": "Turbo",
	"grip": "Composto dos pneus",
}

const COLORS: Array = [
	["Branco Sal", Color(0.90, 0.90, 0.88)],
	["Prata Escama", Color(0.62, 0.64, 0.66)],
	["Cinza Molhe", Color(0.30, 0.32, 0.34)],
	["Preto Petróleo", Color(0.035, 0.038, 0.045)],
	["Vermelho Guará", Color(0.62, 0.05, 0.05)],
	["Vinho Mangue", Color(0.28, 0.03, 0.06)],
	["Laranja Caju", Color(0.86, 0.30, 0.05)],
	["Amarelo Ipê", Color(0.92, 0.68, 0.06)],
	["Verde Restinga", Color(0.10, 0.32, 0.16)],
	["Verde Limo", Color(0.42, 0.55, 0.10)],
	["Verde-Água", Color(0.32, 0.62, 0.58)],
	["Azul Maré", Color(0.05, 0.22, 0.46)],
	["Azul Céu", Color(0.30, 0.55, 0.78)],
	["Roxo Lula", Color(0.24, 0.10, 0.36)],
	["Bege Duna", Color(0.70, 0.60, 0.44)],
	["Cobre Velho", Color(0.48, 0.24, 0.12)],
]
const FINISHES: Array = [
	["Sólida", 0, 0], ["Metálica", 1, 600], ["Fosca", 2, 1400], ["Perolada", 3, 2200]
]
const TONES: Array = [
	["Uma cor", 0, 0],
	["Teto", 1, 700],
	["Parte de baixo", 2, 900],
	["Faixas", 3, 800],
	["Capô", 4, 500]
]
const RIMS: Array = [
	["Popular", &"rim_popular", 300],
	["Cinco Pontas", &"rim_five", 700],
	["Dez Raios", &"rim_ten", 900],
	["Raio Duplo", &"rim_twin", 1100],
	["Turbina", &"rim_turbine", 1300],
	["Treliça", &"rim_lattice", 1600],
	["Aero", &"rim_aero", 1200],
	["Raiada", &"rim_wire", 1500],
	["Trilha", &"rim_six", 1000],
	["Funda", &"rim_dish", 1800],
	["Ferro", &"rim_steel", 250],
	["Lâmina", &"rim_blade", 2400],
]
const RIM_COLORS: Array = [
	["Original", Color(0, 0, 0, 0), 0],
	["Prata", Color(0.62, 0.63, 0.65, 1.0), 200],
	["Grafite", Color(0.09, 0.095, 0.10, 1.0), 250],
	["Dourada", Color(0.62, 0.42, 0.14, 1.0), 400],
	["Bronze", Color(0.30, 0.18, 0.09, 1.0), 350],
	["Branca", Color(0.85, 0.85, 0.84, 1.0), 250],
	["Vermelha", Color(0.55, 0.04, 0.04, 1.0), 300],
]
const TYRES: Array = [
	["Conforto", &"tyre_comfort", 400],
	["Esportivo", &"tyre_sport", 1200],
	["Todo-terreno", &"tyre_offroad", 1000],
	["Faixa branca", &"tyre_classic", 700],
]
const HEIGHTS: Array = [
	["Rebaixada", -0.055, 1500],
	["Baixa", -0.03, 900],
	["Original", 0.0, 0],
	["Alta", 0.05, 900],
	["Trilha", 0.10, 1800],
]
const SPOILERS: Array = [
	["Sem aerofólio", &"", 0],
	["Discreto", &"spoiler_lip", 450],
	["Asa de rua", &"spoiler_wing", 1100],
	["Asa de pista", &"spoiler_track", 2300],
]
const KITS: Array = [
	["Original", &"", 0],
	["Saias laterais", &"kit_skirts", 900],
	["Kit de rua", &"kit_street", 1900],
	["Kit de pista", &"kit_track", 3400],
]
const TINTS: Array = [
	["Sem película", 0.0, 0], ["Leve", 0.35, 150], ["Média", 0.65, 250], ["Escura", 0.95, 400]
]
const NEONS: Array = [
	["Desligado", Color(0, 0, 0, 0), 0],
	["Azul Maré", Color(0.1, 0.5, 1.0, 1.0), 900],
	["Verde Limo", Color(0.3, 1.0, 0.3, 1.0), 900],
	["Rosa Bromélia", Color(1.0, 0.2, 0.6, 1.0), 900],
	["Âmbar", Color(1.0, 0.6, 0.1, 1.0), 900],
	["Branco", Color(0.9, 0.95, 1.0, 1.0), 900],
]
const PLATES: Array = [["Padrão", 0, 0], ["Preta", 1, 350]]
const HORNS: Array = [
	["Compacta", &"compact", 50],
	["Clássica", &"sedan", 80],
	["Caminhoneira", &"truck", 300],
	["Motoneta", &"moto", 60],
]
const STAGES: Dictionary = {
	"engine": [["Original", 0], ["Remapeado", 1800], ["Preparado", 4200], ["De competição", 9000]],
	"brakes":
	[["Originais", 0], ["Ventilados", 900], ["Perfurados", 2100], ["De competição", 4300]],
	"turbo":
	[["Aspirado", 0], ["Turbina pequena", 2600], ["Turbina média", 5400], ["Turbina grande", 9800]],
	"grip": [["Rua", 0], ["Macio", 700], ["Semi-pista", 1700], ["Pista", 3600]],
}

## Slot -> options, for everything that is not a stage.
const TABLES: Dictionary = {
	"color": COLORS,
	"color2": COLORS,
	"finish": FINISHES,
	"two_tone": TONES,
	"rim": RIMS,
	"rim_color": RIM_COLORS,
	"tyre": TYRES,
	"suspension": HEIGHTS,
	"spoiler": SPOILERS,
	"kit": KITS,
	"tint": TINTS,
	"neon": NEONS,
	"plate_style": PLATES,
	"horn": HORNS,
}

const ENGINE_POWER: Array[float] = [1.0, 1.08, 1.17, 1.28]
const TURBO_POWER: Array[float] = [1.0, 1.07, 1.15, 1.24]
const BRAKE_FORCE: Array[float] = [1.0, 1.07, 1.14, 1.22]
const TYRE_GRIP: Array[float] = [1.0, 1.03, 1.065, 1.10]


## Everything on sale for a vehicle: {"id", "slot", "name", "price", "value"}.
static func options(spec: VehicleSpec) -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	var level := price_level(spec)
	for slot: String in slots_for(spec):
		if STAGES.has(slot):
			for i in (STAGES[slot] as Array).size():
				_push(list, slot, STAGES[slot][i][0], i, STAGES[slot][i][1], level)
			continue
		for entry: Array in _table(slot, spec):
			var price: int = entry[2] if entry.size() > 2 else 350
			_push(list, slot, entry[0], entry[1], price, level)
	return list


static func slots_for(spec: VehicleSpec) -> Array[String]:
	var list: Array[String] = ["color", "finish"]
	if spec.category == &"boat":
		list.append_array(["two_tone", "color2", "engine"])
		return list
	if String(spec.category).begins_with("moto"):
		list.append_array(["rim_color", "horn", "plate_style", "engine", "brakes", "grip"])
		return list
	list.assign(SLOTS.keys())
	if spec.build.get("heavy", false):
		for slot: String in ["spoiler", "kit", "rim", "tyre", "turbo", "suspension"]:
			list.erase(slot)
	return list


## Dear cars pay more for the same work.
static func price_level(spec: VehicleSpec) -> float:
	return clampf(0.7 + sqrt(maxf(spec.price, 0.0)) / 300.0, 0.8, 3.0)


static func price_of(spec: VehicleSpec, slot: String, value: Variant) -> int:
	for option in options(spec):
		if option["slot"] == slot and option["value"] == value:
			return option["price"]
	return 0


static func _push(
	list: Array[Dictionary], slot: String, text: String, value: Variant, price: int, level: float
) -> void:
	(
		list
		. append(
			{
				"id": StringName("%s_%d" % [slot, _count(list, slot)]),
				"slot": slot,
				"name": text,
				"price": int(snappedf(price * level, 10.0)),
				"value": value,
			}
		)
	)


static func _count(list: Array[Dictionary], slot: String) -> int:
	return list.filter(func(entry: Dictionary) -> bool: return entry["slot"] == slot).size()


static func _table(slot: String, spec: VehicleSpec) -> Array:
	if slot == "suspension" and spec.category not in [&"suv", &"pickup"]:
		return HEIGHTS.slice(0, 4)
	return TABLES.get(slot, [])


# --- applying -----------------------------------------------------------------------------


static func apply(vehicle: Vehicle) -> void:
	var custom := vehicle.customization
	var spec := vehicle.spec
	if not custom.has("plate"):
		var random := RandomNumberGenerator.new()
		random.randomize()
		custom["plate"] = VehicleLook.random_plate(random)
	dress(vehicle.visual, spec, custom)
	_apply_numbers(vehicle, custom)


## Looks only: also for shop windows, which show a VehicleVisual alone.
static func dress(visual: VehicleVisual, spec: VehicleSpec, custom: Dictionary) -> void:
	_apply_look(visual, spec, custom)
	_apply_wheels(visual, spec, custom)
	visual.set_lift(custom.get("suspension", 0.0))
	VehicleExtras.fit(visual, spec, custom)


static func _apply_look(visual: VehicleVisual, spec: VehicleSpec, custom: Dictionary) -> void:
	var color: Color = custom.get("color", spec.colors[0])
	VehicleLook.paint(visual, color, int(custom.get("finish", spec.build.get("finish", 1))))
	var tone: int = custom.get("two_tone", spec.build.get("two_tone", 0))
	var second: Color = custom.get("color2", spec.build.get("color2", Color(0.9, 0.9, 0.88)))
	VehicleLook.second_tone(visual, second, tone)
	var style: int = custom.get("plate_style", spec.build.get("plate_style", 0))
	visual.set_value(&"plate", VehicleLook.plate_value(custom.get("plate", ""), style))
	var glass := visual.get_value(&"glass_state")
	glass.x = custom.get("tint", spec.build.get("tint", 0.0))
	visual.set_value(&"glass_state", glass)


static func _apply_wheels(visual: VehicleVisual, spec: VehicleSpec, custom: Dictionary) -> void:
	var rim: StringName = custom.get("rim", spec.build.get("rim", &"rim_five"))
	var tyre: StringName = custom.get("tyre", spec.build.get("tyre", &"tyre_comfort"))
	var color: Color = custom.get("rim_color", spec.build.get("rim_color", Color(0, 0, 0, 0)))
	if rim != visual.rim or tyre != visual.tyre or color != visual.rim_color:
		visual.fit_wheels(rim, tyre, color)


static func _apply_numbers(vehicle: Vehicle, custom: Dictionary) -> void:
	var spec := vehicle.spec
	var chassis := vehicle.chassis
	var lift: float = custom.get("suspension", 0.0)
	var engine := ENGINE_POWER[_stage(custom, "engine")] * TURBO_POWER[_stage(custom, "turbo")]
	chassis.train.power = float(spec.build["power"]) * engine
	chassis.braking = spec.braking * BRAKE_FORCE[_stage(custom, "brakes")]
	chassis.grip = spec.grip * TYRE_GRIP[_stage(custom, "grip")]
	chassis.compound = custom.get("tyre", spec.build.get("tyre", &"tyre_comfort"))
	# Lower and stiffer, or higher and softer.
	chassis.tune_springs(clampf(1.0 - lift * 4.0, 0.7, 1.4))


static func _stage(custom: Dictionary, slot: String) -> int:
	return clampi(int(custom.get(slot, 0)), 0, 3)


## Numbers for the shop screen: 0..1 bars of speed, pull, brakes, grip.
static func ratings(spec: VehicleSpec, custom: Dictionary = {}) -> Dictionary:
	var engine := ENGINE_POWER[_stage(custom, "engine")] * TURBO_POWER[_stage(custom, "turbo")]
	return {
		"speed": clampf(spec.top_speed * pow(engine, 0.33) / 95.0, 0.0, 1.0),
		"acceleration": clampf(spec.acceleration * engine / 12.0, 0.0, 1.0),
		"braking": clampf(spec.braking * BRAKE_FORCE[_stage(custom, "brakes")] / 13.0, 0.0, 1.0),
		"handling": clampf(spec.grip * TYRE_GRIP[_stage(custom, "grip")] / 1.45, 0.0, 1.0),
	}
