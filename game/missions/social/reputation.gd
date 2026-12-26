class_name Reputation
extends RefCounted
## What each district thinks of Ravi, -100..100. Changes how people greet
## him and what shops charge. Saved by Missions.
##
##   Economy: price * Reputation.price_factor(region_id)
##   NPCs:    Reputation.greeting(region_id)

const LIMIT: float = 100.0
## Best discount and worst surcharge.
const DISCOUNT: float = 0.1
const SURCHARGE: float = 0.14
## Names of the tiers, from the lowest threshold up.
const TIERS: Array[Dictionary] = [
	{"id": &"hostile", "from": -101.0, "name": "Persona non grata"},
	{"id": &"wary", "from": -35.0, "name": "Malvisto"},
	{"id": &"stranger", "from": -10.0, "name": "Desconhecido"},
	{"id": &"known", "from": 15.0, "name": "Conhecido"},
	{"id": &"loved", "from": 45.0, "name": "De casa"},
]
const GREETINGS: Dictionary = {
	&"hostile":
	[
		"Aqui não, Monteiro.",
		"Guarda a carteira que ele está passando.",
		"Tem lugar melhor pra você: longe.",
	],
	&"wary": ["Hum.", "Você é o da confusão, não é?", "Estou de olho, viu?"],
	&"stranger": ["Opa.", "Bom dia pra quem é de bom dia.", "Tá perdido, moço?"],
	&"known":
	[
		"Ravi! Tudo em cima?",
		"Olha o mergulhador aí.",
		"Fala, Monteiro. Cuidado com a maré.",
	],
	&"loved":
	[
		"Esse aí é nosso!",
		"Ravi, meu filho, já almoçou?",
		"Pra você tem sempre lugar.",
		"Seu pai ia gostar de ver isso.",
	],
}

static var _values: Dictionary = {}


static func of(region: StringName) -> float:
	return _values.get(region, 0.0)


static func change(region: StringName, amount: float) -> void:
	if region == &"" or is_zero_approx(amount):
		return
	var before := tier(region)
	_values[region] = clampf(of(region) + amount, -LIMIT, LIMIT)
	if tier(region) != before:
		var place: String = MapLayout.region_by_id(region).get("name", String(region))
		Events.notify.emit("%s: %s" % [place, tier_name(region)], &"info")


static func change_at(position: Vector3, amount: float) -> void:
	change(MapLayout.region_at(position.x, position.z)["id"], amount)


static func tier(region: StringName) -> StringName:
	return _tier(region)["id"]


static func tier_name(region: StringName) -> String:
	return _tier(region)["name"]


## Multiply shop prices by this: 0.9 (loved) .. 1.14 (hostile).
static func price_factor(region: StringName) -> float:
	var value := of(region) / LIMIT
	return 1.0 - value * DISCOUNT if value >= 0.0 else 1.0 - value * SURCHARGE


static func greeting(region: StringName, pick: int = -1) -> String:
	var lines: Array = GREETINGS[tier(region)]
	return lines[(pick if pick >= 0 else randi()) % lines.size()]


static func reset() -> void:
	_values.clear()


static func to_save() -> Dictionary:
	return _values.duplicate()


static func from_save(saved: Dictionary) -> void:
	_values = saved.duplicate()


static func _tier(region: StringName) -> Dictionary:
	var value := of(region)
	var result := TIERS[0]
	for item in TIERS:
		if value >= item["from"]:
			result = item
	return result
