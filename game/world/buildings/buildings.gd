class_name Buildings
extends RefCounted
## Turns a lot into geometry at the level the sink asks for.


static func build(lot: Lot, sink: BuildSink) -> void:
	match lot.archetype:
		&"tower_glass":
			Towers.glass(lot, sink)
		&"tower_grid":
			Towers.grid(lot, sink)
		&"tower_slab":
			Towers.slab(lot, sink)
		&"apartment":
			Midrise.apartment(lot, sink)
		&"office":
			Midrise.office(lot, sink)
		&"walkup":
			Midrise.walkup(lot, sink)
		&"gallery":
			Midrise.gallery(lot, sink)
		&"hotel":
			Midrise.hotel(lot, sink)
		&"sobrado":
			OldTown.sobrado(lot, sink)
		&"rowhouse":
			OldTown.rowhouse(lot, sink)
		&"workshop":
			OldTown.workshop(lot, sink)
		&"house":
			Houses.suburban(lot, sink)
		&"villa":
			Houses.villa(lot, sink)
		&"fishing_house":
			Houses.fishing(lot, sink)
		&"country_house":
			Houses.country(lot, sink)
		&"mountain_house":
			Houses.mountain(lot, sink)
		&"warehouse":
			Industry.warehouse(lot, sink)
		&"factory":
			Industry.factory(lot, sink)
		&"tankfarm":
			Industry.tank_farm(lot, sink)
		&"depot":
			Industry.depot(lot, sink)
		&"poi":
			PoiBuildings.build(lot, sink)
		_:
			Gardens.pocket(lot, sink)
