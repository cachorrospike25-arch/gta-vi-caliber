class_name Shops
extends RefCounted
## What every counter of the island sells. offers() lists it, buy() does it.
##
## Offer keys: tab, title, detail, price (0 free, negative: Ravi receives),
## act (StringName) and its arguments, and optional icon (Texture2D),
## color, state (shown instead of the price), closes (leave the shop).

const FOOD: Dictionary = {
	&"convenience": [&"water", &"coffee", &"energy_drink", &"bread", &"cane_sweet", &"bandage"],
	&"fuel": [&"water", &"coffee", &"energy_drink", &"cane_sweet"],
	&"market": [&"water", &"cashew_juice", &"bread", &"crab_pastel", &"cane_sweet"],
	&"restaurant": [&"water", &"cashew_juice", &"coffee", &"crab_pastel", &"moqueca"],
	&"bar": [&"water", &"coffee", &"cashew_juice", &"crab_pastel"],
	&"club": [&"water", &"energy_drink", &"cashew_juice"],
	&"mall": [&"water", &"coffee", &"energy_drink", &"crab_pastel"],
	&"hospital": [&"bandage", &"first_aid"],
}
const TOOLS: Array[StringName] = [
	&"flashlight", &"binoculars", &"photo_camera", &"repair_kit", &"dive_kit", &"parachute"
]
const SLOT_NAMES: Dictionary = {
	&"top": "Camisas",
	&"outer": "Casacos",
	&"bottom": "Calças",
	&"shoes": "Calçados",
	&"hat": "Chapéus",
	&"glasses": "Óculos",
	&"bag": "Bolsas",
}
const WORKSHOP_TABS: Dictionary = {
	"color": "Pintura",
	"finish": "Pintura",
	"two_tone": "Pintura",
	"color2": "Pintura",
	"rim": "Rodas",
	"rim_color": "Rodas",
	"tyre": "Rodas",
	"suspension": "Rodas",
	"spoiler": "Carroceria",
	"kit": "Carroceria",
	"tint": "Carroceria",
	"neon": "Carroceria",
	"plate_style": "Carroceria",
	"horn": "Carroceria",
}
const WORKSHOP_REACH: float = 16.0
const HEAL_FEE: int = 80
## Places of these kinds have a counter at the door.
const KINDS: Array[StringName] = [
	&"convenience",
	&"fuel",
	&"market",
	&"restaurant",
	&"bar",
	&"club",
	&"mall",
	&"hospital",
	&"gear",
	&"electronics",
	&"clothing",
	&"barber",
	&"custom_shop",
	&"dealership",
	&"safehouse",
	&"garage",
	&"realtor",
	&"bank",
	&"police",
]


static func has_counter(kind: StringName) -> bool:
	return kind in KINDS


static func title(shop: StringName) -> String:
	if shop == &"wardrobe":
		return "Guarda-roupa"
	return PoiCatalog.get_poi(shop).get("name", "Balcão")


static func greeting(shop: StringName) -> String:
	var poi := PoiCatalog.get_poi(shop)
	if poi.is_empty():
		return "O que você já tem"
	return (
		"%s, %s"
		% [
			MapLayout.region_at(poi["pos"].x, poi["pos"].z)["name"],
			UiFormat.hours(poi["hours"]).to_lower()
		]
	)


static func empty_text(shop: StringName) -> String:
	match PoiCatalog.get_poi(shop).get("kind", &""):
		&"custom_shop":
			return "Estacione um veículo na frente da oficina e fale de novo."
		&"police":
			return "Nenhum veículo seu no pátio."
	return "Nada à venda agora."


static func offers(shop: StringName) -> Array[Dictionary]:
	if shop == &"wardrobe":
		return _wardrobe(true)
	var poi := PoiCatalog.get_poi(shop)
	var kind: StringName = poi.get("kind", &"")
	var list: Array[Dictionary] = []
	if FOOD.has(kind):
		list.append_array(_items(FOOD[kind], "Balcão"))
	match kind:
		&"fuel":
			list.append_array(_fuel(poi["pos"]))
		&"hospital":
			list.append(_offer("Atendimento", "Curativo completo", HEAL_FEE, &"heal", &"hospital"))
		&"gear":
			list.append_array(_gear())
		&"electronics":
			list.append_array(_items(TOOLS, "Aparelhos"))
		&"clothing":
			list.append_array(_wardrobe(false))
		&"mall":
			list.append_array(_wardrobe(false))
			list.append_array(_items(TOOLS, "Aparelhos"))
		&"barber":
			list.append_array(_barber())
		&"custom_shop":
			list.append_array(_workshop(poi["pos"]))
		&"dealership":
			list.append_array(_dealership())
		&"safehouse", &"garage":
			list.append_array(_home(poi))
		&"realtor":
			list.append_array(_realtor())
		&"bank":
			list.append_array(_bank())
		&"police":
			list.append_array(_pound(&"impounded"))
	for offer in list:
		offer["shop"] = shop
		if int(offer["price"]) > 0 and offer["act"] in [&"item", &"wear"]:
			offer["price"] = ceili(int(offer["price"]) * _factor(poi))
	return list


static func _factor(poi: Dictionary) -> float:
	return Reputation.price_factor(poi["region"]) if poi.has("region") else 1.0


static func _offer(
	tab: String, text: String, price: int, act: StringName, icon: StringName, more: Dictionary = {}
) -> Dictionary:
	var result := {
		"tab": tab,
		"title": text,
		"price": price,
		"act": act,
		"detail": "",
		"icon": UiIcons.texture(icon),
	}
	result.merge(more, true)
	return result


# --- lists -------------------------------------------------------------------


static func _items(ids: Array, tab: String) -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	for id: StringName in ids:
		var item := ItemDb.get_item(id)
		if item == null:
			continue
		var more := {"id": id, "detail": item.description, "icon": UiIcons.for_item(item)}
		var has := Inventory.count(id)
		if has > 0:
			more["detail"] += "\nVocê tem %d." % has
		if has >= item.max_stack:
			more["state"] = "Completo"
		list.append(_offer(tab, item.name, item.price, &"item", &"consumable", more))
	return list


static func _gear() -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	var gear: Array = ItemDb.of_category(&"equipment").filter(
		func(item: ItemDef) -> bool: return item.price > 0
	)
	list.append_array(
		_items(gear.map(func(item: ItemDef) -> StringName: return item.id), "Equipamento")
	)
	var ammo: Array = ItemDb.of_category(&"ammo").map(
		func(item: ItemDef) -> StringName: return item.id
	)
	for offer in _items(ammo, "Munição"):
		var item := ItemDb.get_item(offer["id"])
		offer["count"] = clampi(item.max_stack / 6, 1, 30)
		offer["price"] = item.price * int(offer["count"])
		offer["title"] = "%s (%d)" % [item.name, offer["count"]]
		list.append(offer)
	list.append_array(_items([&"cork_vest", &"plate_vest", &"bandage", &"first_aid"], "Proteção"))
	list.append_array(_items([&"lockpick", &"dry_bag"], "Ferramentas"))
	return list


static func _fuel(at: Vector3) -> Array[Dictionary]:
	var car := vehicle_at(at)
	if car == null or car.fuel > 0.99:
		return []
	var litres := (1.0 - car.fuel) * car.tank_litres()
	var detail := "%s, faltam %d litros." % [car.spec.full_name(), roundi(litres)]
	var price := maxi(roundi(litres * 1.4), 1)
	return [_offer("Bomba", "Encher o tanque", price, &"refuel", &"fuel", {"detail": detail})]


static func _wardrobe(only_owned: bool) -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	var profile := _customer()
	for slot in Wardrobe.SLOTS:
		if only_owned and slot in [&"outer", &"hat", &"glasses", &"bag"]:
			if not Wardrobe.worn(profile.outfit, slot).is_empty():
				list.append(
					_offer(SLOT_NAMES[slot], "Tirar", 0, &"undress", &"cross", {"slot": slot})
				)
		for id in Wardrobe.in_slot(slot, profile.body):
			var data := Wardrobe.garment(id)
			var tags: Array = data.get("tags", [])
			var is_mine := id in Economy.closet
			var is_worn: bool = Wardrobe.worn(profile.outfit, slot).get("id", &"") == id
			if only_owned and not is_mine and not is_worn:
				continue
			if not only_owned and (&"police" in tags or &"medic" in tags or &"tactical" in tags):
				continue
			var more := {"id": id, "slot": slot, "color": (data["colors"] as Array)[0]}
			if is_worn:
				more["state"] = "Vestindo"
			# Press shirts and uniforms without a price belong to missions.
			if not (is_mine or is_worn) and int(data["price"]) <= 0:
				continue
			var price: int = 0 if is_mine else data["price"]
			list.append(_offer(SLOT_NAMES[slot], data["name"], price, &"wear", &"clothing", more))
	return list


static func _customer() -> CharacterProfile:
	return Game.player.profile if Game.player != null else CharacterFactory.named_profile(&"ravi")


static func _barber() -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	var profile := _customer()
	var hair := Wardrobe.hairstyles(profile.body)
	for id: StringName in hair:
		var more := {"field": "hair_style", "value": id}
		if profile.hair_style == id:
			more["state"] = "Atual"
		list.append(
			_offer("Cabelo", hair[id]["name"], hair[id]["price"], &"groom", &"barber", more)
		)
	for id: StringName in Wardrobe.beards():
		var beard: Dictionary = Wardrobe.beards()[id]
		var more := {"field": "facial_hair", "value": id}
		if profile.facial_hair == id:
			more["state"] = "Atual"
		list.append(_offer("Barba", beard["name"], beard["price"], &"groom", &"beard", more))
	for id: StringName in Wardrobe.hair_colors():
		var tint: Dictionary = Wardrobe.hair_colors()[id]
		var more := {"field": "hair_color", "value": tint["color"], "color": tint["color"]}
		if profile.hair_color.is_equal_approx(tint["color"]):
			more["state"] = "Atual"
		list.append(_offer("Cor", tint["name"], 45, &"groom", &"paint", more))
	return list


static func _workshop(at: Vector3) -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	var car := vehicle_at(at)
	if car != null:
		var cost := Services.repair_cost(car.spec, car.health)
		var state := "Em ordem" if car.health > 99.0 else ""
		list.append(
			_offer(
				"Serviço",
				"Consertar tudo",
				cost,
				&"repair",
				&"repair",
				{
					"detail": "%s, %d%% inteiro." % [car.spec.full_name(), roundi(car.health)],
					"state": state
				}
			)
		)
		for option in VehicleCustomization.options(car.spec):
			var slot: String = option["slot"]
			var more := {
				"slot": slot,
				"value": option["value"],
				"detail": VehicleCustomization.SLOTS[slot],
			}
			var tab: String = WORKSHOP_TABS.get(slot, "Desempenho")
			var text := "%s: %s" % [VehicleCustomization.SLOTS[slot], option["name"]]
			if option["value"] is Color:
				more["color"] = option["value"]
			if car.customization.has(slot) and car.customization[slot] == option["value"]:
				more["state"] = "Instalado"
			list.append(_offer(tab, text, option["price"], &"customize", &"custom_shop", more))
	list.append_array(_pound(&"destroyed"))
	return list


static func _pound(state: StringName) -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	for item in Garage.vehicles:
		if item["state"] != state:
			continue
		var spec := VehicleCatalog.get_spec(item["spec"])
		var fee := Services.tow_fee(spec, state == &"destroyed")
		var detail := "Volta para a garagem de origem."
		list.append(
			_offer(
				"Resgate",
				spec.full_name(),
				fee,
				&"recover",
				&"car",
				{"uid": item["uid"], "detail": detail, "icon": UiIcons.for_vehicle(spec)}
			)
		)
	return list


static func _dealership() -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	for spec in VehicleCatalog.all():
		if spec.price <= 0 or spec.category in [&"police", &"ambulance", &"service", &"taxi"]:
			continue
		var detail := (
			"%d km/h, %d lugares.\nEntregue na Oficina Monteiro ou na sua garagem com vaga."
			% [roundi(spec.top_speed * 3.6), spec.seats]
		)
		list.append(
			_offer(
				"Veículos",
				spec.full_name(),
				spec.price,
				&"vehicle",
				&"car",
				{"id": spec.id, "detail": detail, "icon": UiIcons.for_vehicle(spec)}
			)
		)
	return list


static func _home(poi: Dictionary) -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	var id: StringName = poi["id"]
	if not Economy.owns(id):
		var detail := "Lugar seguro para salvar, dormir, trocar de roupa e guardar veículos."
		var state := "Em breve" if int(poi["price"]) <= 0 else ""
		return [
			_offer(
				"Imóvel",
				"Comprar",
				poi["price"],
				&"property",
				&"key",
				{"id": id, "detail": detail, "icon": UiIcons.texture(&"safehouse"), "state": state}
			)
		]
	if poi["kind"] == &"safehouse":
		list.append(
			_offer(
				"Casa",
				"Dormir e salvar",
				0,
				&"sleep",
				&"bed",
				{"detail": "Oito horas de sono. Ravi acorda inteiro.", "closes": true}
			)
		)
		list.append(_offer("Casa", "Trocar de roupa", 0, &"wardrobe", &"clothing"))
	var car := vehicle_at(poi["pos"])
	if car != null and car.spec.category != &"boat":
		list.append(
			_offer(
				"Garagem",
				"Guardar " + car.spec.full_name(),
				0,
				&"put_away",
				&"garage",
				{
					"id": id,
					"detail":
					"%d de %d vagas ocupadas." % [Garage.stored_in(id).size(), Garage.capacity(id)]
				}
			)
		)
	for item in Garage.stored_in(id):
		var spec := VehicleCatalog.get_spec(item["spec"])
		var more := {"uid": item["uid"], "icon": UiIcons.for_vehicle(spec), "closes": true}
		match item["state"]:
			&"out":
				more["state"] = "Na rua"
			&"destroyed":
				more["state"] = "Destruído"
				more["detail"] = "Resgate em qualquer oficina."
			&"impounded":
				more["state"] = "Apreendido"
				more["detail"] = "Retire em qualquer posto da Guarda Civil."
		list.append(_offer("Garagem", "Tirar " + spec.full_name(), 0, &"bring_out", &"car", more))
		if item["state"] == &"stored":
			var worth := Garage.value_of(item)
			list.append(
				_offer("Vender", spec.full_name(), -worth, &"sell", &"cash", {"uid": item["uid"]})
			)
	return list


static func _realtor() -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	for poi in PoiCatalog.all():
		if int(poi["price"]) <= 0:
			continue
		var more := {
			"id": poi["id"], "detail": MapLayout.region_at(poi["pos"].x, poi["pos"].z)["name"]
		}
		if Economy.owns(poi["id"]):
			more["state"] = "Seu"
		list.append(_offer("Imóveis", poi["name"], poi["price"], &"property", poi["kind"], more))
	return list


static func _bank() -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	var steps := [[100, "100"], [1000, "1.000"], [10000, "10.000"], [0, "tudo"]]
	for act: Array in [
		[&"deposit", "Depositar", Economy.cash], [&"withdraw", "Sacar", Economy.bank]
	]:
		for step: Array in steps:
			var amount: int = act[2] if step[0] == 0 else step[0]
			var more := {
				"amount": amount,
				"detail":
				(
					"Vivo: %s\nBanco: %s"
					% [UiFormat.money(Economy.cash), UiFormat.money(Economy.bank)]
				),
				"state": UiFormat.money(amount),
			}
			if amount > 0 and amount <= act[2]:
				list.append(_offer(act[1], "%s %s" % [act[1], step[1]], 0, act[0], &"bank", more))
	return list


# --- doing it ----------------------------------------------------------------


## Carries an offer out. Returns "" or why it was refused.
static func buy(offer: Dictionary) -> String:
	var price: int = offer["price"]
	if price > 0 and not Economy.can_afford(price):
		return "Falta dinheiro: custa %s." % UiFormat.money(price)
	if offer["act"] in [&"deposit", &"withdraw"]:
		var ok: bool = Economy.call(offer["act"], offer["amount"])
		return "" if ok else "Valor indisponível."
	if offer.get("state", "") != "":
		return "%s." % offer["state"]
	return _carry_out(offer, price)


static func _carry_out(offer: Dictionary, price: int) -> String:
	match offer["act"]:
		&"item":
			return _buy_item(offer, price)
		&"wear", &"undress":
			return _dress(offer, price)
		&"groom":
			var profile := Game.player.profile.copy()
			profile.set(offer["field"], offer["value"])
			Economy.spend(price, "Barbearia")
			Game.player.set_profile(profile)
		&"heal":
			if Game.player.health >= Game.player.max_health:
				return "Você está inteiro."
			Economy.spend(price, "Atendimento médico")
			Game.player.heal(Game.player.max_health)
		&"property":
			if not Economy.buy_property(offer["id"]):
				return "Este lugar não está à venda."
		&"sleep":
			_sleep()
		&"wardrobe":
			Events.wardrobe_requested.emit()
		_:
			return _vehicle_business(offer, price)
	return ""


static func _buy_item(offer: Dictionary, price: int) -> String:
	var amount: int = offer.get("count", 1)
	var fits := Inventory.add(offer["id"], amount)
	if fits <= 0:
		return "Não cabe na mochila."
	Economy.spend(ceili(price * float(fits) / amount), offer["title"])
	return ""


static func _dress(offer: Dictionary, price: int) -> String:
	var outfit := Game.player.profile.outfit.duplicate(true)
	if offer["act"] == &"undress":
		outfit.erase(offer["slot"])
	else:
		if price > 0:
			Economy.spend(price, offer["title"])
		for slot in Wardrobe.SLOTS:
			var old: StringName = Wardrobe.worn(outfit, slot).get("id", &"")
			if old != &"" and old not in Economy.closet:
				Economy.closet.append(old)
		if offer["id"] not in Economy.closet:
			Economy.closet.append(offer["id"])
		outfit[offer["slot"]] = Wardrobe.wear(offer["id"])
	Game.player.set_outfit(outfit)
	return ""


static func _vehicle_business(offer: Dictionary, price: int) -> String:
	match offer["act"]:
		&"vehicle":
			return _deliver(offer, price)
		&"recover":
			return "" if Garage.recover(offer["uid"]) else "Não deu para resgatar."
		&"sell":
			Garage.sell(offer["uid"])
			return ""
		&"bring_out":
			var door: Vector3 = PoiCatalog.get_poi(offer["shop"])["pos"]
			return "" if Garage.bring_out(offer["uid"], door) != null else "A rua está bloqueada."
	return _work_on_vehicle(offer, price)


static func _deliver(offer: Dictionary, price: int) -> String:
	var garage := _free_garage()
	if garage == &"":
		return "Suas garagens estão cheias."
	Economy.spend(price, offer["title"])
	Garage.add_vehicle(offer["id"], {}, garage)
	Events.notify.emit("Entregue em: %s." % title(garage), &"success")
	return ""


## What needs the vehicle parked in front of the counter.
static func _work_on_vehicle(offer: Dictionary, price: int) -> String:
	var here := Game.player.global_position
	var car := vehicle_at(PoiCatalog.get_poi(offer.get("shop", &"")).get("pos", here))
	if car == null:
		return "O veículo não está mais aqui."
	match offer["act"]:
		&"put_away":
			return "" if Garage.put_away(car, offer["id"]) else "Garagem cheia."
		&"refuel":
			Economy.spend(price, "Combustível")
			car.refuel(1.0)
		&"repair":
			Economy.spend(price, "Conserto")
			car.repair(100.0)
		&"customize":
			var custom := car.customization.duplicate(true)
			custom[offer["slot"]] = offer["value"]
			if price > 0:
				Economy.spend(price, "Oficina")
			car.apply_customization(custom)
	return ""


static func _sleep() -> void:
	Clock.advance(8.0 * 60.0)
	Game.player.heal(Game.player.max_health)
	SaveSystem.save()
	Events.notify.emit("Ravi dormiu. Jogo salvo.", &"success")


static func _free_garage() -> StringName:
	for id: StringName in Economy.properties:
		if Garage.has_room(id):
			return id
	return &""


## The vehicle business is done with: the one Ravi sits in, else the
## nearest empty one within reach of the counter.
static func vehicle_at(at: Vector3) -> Vehicle:
	if Game.player == null:
		return null
	if Game.player.vehicle != null:
		return Game.player.vehicle
	var last: Variant = Game.player.vehicles.last
	if is_instance_valid(last) and (last as Vehicle).health > 0.0:
		if (last as Vehicle).global_position.distance_to(at) < WORKSHOP_REACH:
			return last
	return null
