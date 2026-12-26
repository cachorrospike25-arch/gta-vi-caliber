class_name PickupCatalog
extends RefCounted
## Everything lying around Ilhavera by hand. Two kinds of rows:
##   near a place  [uid, what, quantity, poi id, side, out, hours]
##     side: metres to the right when leaving the door; out: metres from the
##     facade into the street (negative goes around to the back)
##   anywhere      [uid, what, quantity, x, z, hours]
## `what` is an item id, &"cash", or a LootContainer kind. hours: game hours
## until it comes back; 0 = once per game.

const NEAR: Array[Array] = [
	# --- home and port ---
	[&"home_toolbox", &"toolbox", 1, &"home_workshop", 7.4, 0.9, 72],
	[&"home_wrench", &"wrench", 1, &"home_workshop", -7.6, 0.9, 0],
	[&"home_water", &"water", 2, &"home_workshop", -5.2, 0.8, 24],
	[&"port_crate_1", &"crate", 1, &"port_office", 10.0, 1.2, 48],
	[&"port_crate_2", &"crate", 1, &"port_office", -10.0, -18.0, 48],
	[&"port_hook", &"cargo_hook", 1, &"port_office", 0.0, -18.5, 0],
	[&"garage_scrap", &"copper_scrap", 3, &"garage_port", 10.0, 1.2, 48],
	[&"garage_toolbox", &"toolbox", 1, &"garage_port", -10.0, 1.2, 72],
	[&"bar_cooler", &"cooler", 1, &"bar_port", 6.4, 1.0, 48],
	[&"bar_cash", &"cash", 35, &"bar_port", 0.0, -15.5, 48],
	[&"custom_toolbox", &"toolbox", 1, &"custom_port", -11.0, 1.2, 72],
	[&"gear_pins", &"ammo_light", 24, &"gear_port", 6.8, -15.2, 72],
	[&"steel_crate", &"crate", 1, &"steelworks", 38.0, 2.0, 48],
	[&"steel_safe", &"strongbox", 1, &"steelworks", 20.0, -62.0, 120],
	[&"steel_scrap", &"copper_scrap", 5, &"steelworks", -38.0, 2.0, 48],
	[&"gym_drink", &"energy_drink", 1, &"gym", 8.0, 1.0, 48],
	[&"stadium_drink", &"energy_drink", 1, &"stadium", 40.0, 2.0, 48],
	# --- centre and beaches ---
	[&"beach_cooler", &"cooler", 1, &"store_beach", -6.4, 1.0, 48],
	[&"diner_cooler", &"cooler", 1, &"diner_beach", 7.4, 1.0, 48],
	[&"club_cash", &"cash", 60, &"club_neon", 0.0, -23.5, 48],
	[&"police_vest", &"cork_vest", 1, &"police_center", -16.0, -27.5, 96],
	[&"police_pins", &"ammo_light", 24, &"police_west", 10.0, -19.5, 96],
	[&"hospital_kit", &"first_aid", 1, &"hospital_main", 26.0, 1.4, 48],
	[&"clinic_kit", &"first_aid", 1, &"clinic_brisa", 8.0, 1.2, 48],
	[&"tower_watch", &"pocket_watch", 1, &"brandt_tower", 20.0, 1.6, 0],
	[&"mall_crate", &"crate", 1, &"mall", 52.0, -82.0, 48],
	[&"market_pastel", &"crab_pastel", 2, &"market_old", 15.0, 1.2, 24],
	[&"paper_coffee", &"coffee", 1, &"newspaper", -9.0, 1.0, 24],
	[&"airport_crate", &"crate", 1, &"airport_terminal", 60.0, 2.0, 48],
	[&"custom_city_box", &"toolbox", 1, &"custom_city", 11.0, 1.2, 72],
	# --- west and north ---
	[&"campus_coffee", &"coffee", 1, &"campus", 24.0, 1.6, 24],
	[&"cardume_oar", &"oar", 1, &"home_cardume", 5.0, 1.2, 0],
	[&"cardume_cooler", &"cooler", 1, &"rest_cardume", 7.0, 1.0, 48],
	[&"farm_crate", &"crate", 1, &"farm_bonanca", 13.0, 2.0, 48],
	[&"farm_lunch", &"moqueca", 1, &"farm_bonanca", -8.0, 1.2, 72],
	[&"lake_cooler", &"cooler", 1, &"lake_dock", 4.0, 2.0, 48],
	[&"sawmill_toolbox", &"toolbox", 1, &"sawmill", 14.0, 1.5, 72],
	[&"sawmill_crate", &"crate", 1, &"sawmill", -14.0, 1.5, 48],
	# --- the lighthouse and the secrets ---
	[&"light_binoculars", &"binoculars", 1, &"lighthouse", 5.0, 1.5, 0],
	[&"mast_parachute", &"parachute", 1, &"radio_mast", 4.0, 2.0, 0],
	[&"quarry_scatter", &"tufao", 1, &"quarry", 8.0, 3.0, 0],
	[&"quarry_crate", &"crate", 1, &"quarry", -9.0, 4.0, 48],
	[&"quarry_shells", &"ammo_scatter", 8, &"quarry", 10.0, 4.0, 72],
	[&"cabin_net", &"tarrafa", 1, &"forest_cabin", 3.5, 1.5, 0],
	[&"cabin_nets", &"ammo_net", 3, &"forest_cabin", -3.5, 1.5, 72],
	[&"bunker_pulse", &"enguia", 1, &"cape_bunker", 5.0, 1.5, 0],
	[&"bunker_cells", &"ammo_pulse", 4, &"cape_bunker", -5.0, 1.5, 72],
	[&"bunker_safe", &"strongbox", 1, &"cape_bunker", 0.0, -14.0, 120],
	[&"cove_launcher", &"maresia", 1, &"smugglers_cove", 5.0, 1.5, 0],
	[&"cove_pins", &"ammo_light", 36, &"smugglers_cove", -5.0, 1.5, 72],
	[&"cove_safe", &"strongbox", 1, &"smugglers_cove", 0.0, -12.0, 120],
	[&"observatory_flares", &"ammo_flare", 6, &"observatory", 10.0, 2.0, 72],
	[&"observatory_safe", &"strongbox", 1, &"observatory", 20.0, -16.0, 120],
	[&"wreck_safe", &"strongbox", 1, &"shipwreck", 18.0, 4.0, 120],
	# --- azulejos antigos: old facades ---
	[&"tile_1", &"old_tile", 1, &"clothes_old", 7.0, 0.9, 0],
	[&"tile_2", &"old_tile", 1, &"barber_old", -4.6, 0.9, 0],
	[&"tile_3", &"old_tile", 1, &"bank_old", 8.0, 0.9, 0],
	[&"tile_4", &"old_tile", 1, &"home_hill", -5.0, -12.8, 0],
	[&"tile_5", &"old_tile", 1, &"market_old", -15.0, 1.0, 0],
	[&"tile_6", &"old_tile", 1, &"rest_seafood", 7.6, 0.9, 0],
	[&"tile_7", &"old_tile", 1, &"lighthouse", -5.0, -12.5, 0],
	[&"tile_8", &"old_tile", 1, &"cafe_ipe", 5.6, 0.9, 0],
	# --- fitas da Rádio Maresia ---
	[&"tape_1", &"radio_tape", 1, &"radio_mast", -4.0, 2.0, 0],
	[&"tape_2", &"radio_tape", 1, &"observatory", 0.0, -28.0, 0],
	[&"tape_3", &"radio_tape", 1, &"newspaper", 9.0, -19.5, 0],
	[&"tape_4", &"radio_tape", 1, &"stadium", -60.0, 2.0, 0],
	[&"tape_5", &"radio_tape", 1, &"campus", -40.0, 1.6, 0],
	[&"tape_6", &"radio_tape", 1, &"electronics", 7.0, -15.4, 0],
]

## Shore and sea floor, measured on MapLayout.
const ANYWHERE: Array[Array] = [
	# --- conchas-rainha: beaches ---
	[&"shell_1", &"queen_shell", 1, 0.0, 2231.0, 0],
	[&"shell_2", &"queen_shell", 1, 1004.0, 2253.0, 0],
	[&"shell_3", &"queen_shell", 1, -983.0, 2206.0, 0],
	[&"shell_4", &"queen_shell", 1, -1628.0, 2238.0, 0],
	[&"shell_5", &"queen_shell", 1, 3603.0, 379.0, 0],
	[&"shell_6", &"queen_shell", 1, -3608.0, 1172.0, 0],
	# --- garrafas com carta: lonely shores ---
	[&"bottle_1", &"bottle_letter", 1, 2731.0, 2459.0, 0],
	[&"bottle_2", &"bottle_letter", 1, 3643.0, 1183.0, 0],
	[&"bottle_3", &"bottle_letter", 1, 3628.0, -1178.0, 0],
	[&"bottle_4", &"bottle_letter", 1, 1576.0, -3539.0, 0],
	[&"bottle_5", &"bottle_letter", 1, 0.0, -3607.0, 0],
	[&"bottle_6", &"bottle_letter", 1, -1561.0, -3506.0, 0],
	[&"bottle_7", &"bottle_letter", 1, -3494.0, -2017.0, 0],
	[&"bottle_8", &"bottle_letter", 1, -3646.0, -383.0, 0],
	# --- moedas de naufrágio: under water ---
	[&"coin_1", &"wreck_coin", 1, 0.0, 2294.0, 0],
	[&"coin_2", &"wreck_coin", 1, 491.0, 2314.0, 0],
	[&"coin_3", &"wreck_coin", 1, 1029.0, 2311.0, 0],
	[&"coin_4", &"wreck_coin", 1, -482.0, 2271.0, 0],
	[&"coin_5", &"wreck_coin", 1, -1007.0, 2263.0, 0],
	[&"coin_6", &"wreck_coin", 1, -2875.0, 2589.0, 0],
	[&"coin_7", &"wreck_coin", 1, -3580.0, 2067.0, 0],
	[&"coin_8", &"wreck_coin", 1, 3749.0, -394.0, 0],
	[&"coin_9", &"wreck_coin", 1, 1601.0, -3597.0, 0],
	[&"coin_10", &"wreck_coin", 1, -3630.0, 381.0, 0],
]

## Containers by region style for the random ones.
const RANDOM_BOX: Dictionary = {
	&"port": &"crate",
	&"industrial": &"crate",
	&"workers": &"toolbox",
	&"beach": &"cooler",
}


## All rows as {uid, what, quantity, position, hours}; position.y is the
## terrain height and still has to be settled on the real ground.
static func spots() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for row in NEAR:
		var poi := PoiCatalog.get_poi(row[3])
		if poi.is_empty():
			push_warning("pickup at unknown place: %s" % row[3])
			continue
		result.append(_spot(row[0], row[1], row[2], beside(poi, row[4], row[5]), row[6]))
	for row in ANYWHERE:
		var at := Vector3(row[3], MapLayout.height_at(row[3], row[4]), row[4])
		result.append(_spot(row[0], row[1], row[2], at, row[5]))
	return result


static func _spot(
	uid: StringName, what: StringName, quantity: int, at: Vector3, hours: int
) -> Dictionary:
	return {"uid": uid, "what": what, "quantity": quantity, "position": at, "hours": hours}


## Point beside a building: `side` along the facade, `out` away from it.
static func beside(poi: Dictionary, side: float, out: float) -> Vector3:
	var facing: Vector3 = poi["facing"]
	var right := facing.cross(Vector3.UP).normalized()
	var at: Vector3 = poi["pos"] + right * side + facing * out
	at.y = MapLayout.height_at(at.x, at.z)
	return at
