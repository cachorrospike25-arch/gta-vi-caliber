class_name LootTable
extends RefCounted
## What containers and random finds hold. A roll picks `picks` rows by
## weight; every row is [weight, item id, least, most].

const TABLES: Dictionary = {
	&"crate":
	{
		"picks": Vector2i(1, 2),
		"rows":
		[
			[5, &"copper_scrap", 2, 5],
			[4, &"cash", 25, 80],
			[4, &"water", 1, 2],
			[4, &"bandage", 1, 2],
			[3, &"ammo_light", 12, 24],
			[2, &"ammo_scatter", 4, 8],
			[2, &"cane_sweet", 1, 3],
			[1, &"repair_kit", 1, 1],
			[1, &"smoke_can", 1, 2],
			[1, &"old_tile", 1, 1],
		],
	},
	&"toolbox":
	{
		"picks": Vector2i(1, 2),
		"rows":
		[
			[5, &"repair_kit", 1, 1],
			[5, &"copper_scrap", 2, 4],
			[4, &"lockpick", 1, 2],
			[3, &"ammo_stream", 18, 36],
			[2, &"ammo_pulse", 1, 3],
			[2, &"wrench", 1, 1],
			[2, &"cash", 20, 60],
		],
	},
	&"cooler":
	{
		"picks": Vector2i(2, 3),
		"rows":
		[
			[5, &"water", 1, 3],
			[4, &"cashew_juice", 1, 2],
			[4, &"crab_pastel", 1, 2],
			[3, &"energy_drink", 1, 2],
			[2, &"bread", 1, 2],
			[1, &"moqueca", 1, 1],
		],
	},
	&"strongbox":
	{
		"picks": Vector2i(2, 3),
		"rows":
		[
			[5, &"cash", 220, 650],
			[4, &"pocket_watch", 1, 1],
			[3, &"raw_pearl", 1, 2],
			[3, &"ammo_long", 4, 8],
			[3, &"ammo_flare", 3, 6],
			[2, &"plate_vest", 1, 1],
			[2, &"wreck_coin", 1, 1],
			[1, &"sonic_buoy", 1, 2],
		],
	},
	## Loose things found around town, one per spot.
	&"street":
	{
		"picks": Vector2i(1, 1),
		"rows":
		[
			[6, &"cash", 5, 40],
			[4, &"copper_scrap", 1, 2],
			[2, &"water", 1, 1],
			[2, &"bandage", 1, 1],
			[1, &"cane_sweet", 1, 1],
			[1, &"lockpick", 1, 1],
		],
	},
	&"shore":
	{
		"picks": Vector2i(1, 1),
		"rows":
		[
			[4, &"copper_scrap", 1, 3],
			[3, &"cash", 5, 30],
			[2, &"raw_pearl", 1, 1],
			[1, &"wreck_coin", 1, 1],
		],
	},
}


## Array of {"id", "quantity"}; the same item never appears twice.
static func roll(table: StringName, random: RandomNumberGenerator) -> Array[Dictionary]:
	var source: Dictionary = TABLES.get(table, TABLES[&"crate"])
	var rows: Array = source["rows"].duplicate()
	var span: Vector2i = source["picks"]
	var loot: Array[Dictionary] = []
	for _i in random.randi_range(span.x, span.y):
		var index := pick(rows, random.randf())
		if index < 0:
			break
		var row: Array = rows[index]
		loot.append({"id": row[1], "quantity": random.randi_range(row[2], row[3])})
		rows.remove_at(index)
	return loot


## Row chosen by a number 0..1, proportional to the weights.
static func pick(rows: Array, chance: float) -> int:
	var total := 0.0
	for row: Array in rows:
		total += float(row[0])
	if total <= 0.0:
		return -1
	var left := clampf(chance, 0.0, 0.999999) * total
	for index in rows.size():
		left -= float(rows[index][0])
		if left < 0.0:
			return index
	return rows.size() - 1
