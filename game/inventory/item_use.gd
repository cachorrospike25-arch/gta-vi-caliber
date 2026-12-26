class_name ItemUse
extends RefCounted
## What happens when something is eaten, drunk, worn or switched on.

## Tools that work by themselves: the hint shown when used from the bag.
const PASSIVE_TOOLS: Dictionary = {
	&"lockpick": "Chegue perto de um carro trancado e tente entrar.",
	&"dive_kit": "O kit é usado sozinho quando você mergulha.",
	&"parachute": "Em queda livre, aperte pular para abrir.",
	&"backpack": "A mochila já está nas suas costas.",
}


## Applies the effect and takes the item when it is spent. Returns false,
## with a hint on screen, when it would be wasted.
static func apply(item: ItemDef, player: Player) -> bool:
	if player == null or player.is_down():
		return false
	var refusal := why_not(item, player)
	if refusal != "":
		Events.notify.emit(refusal, &"info")
		return false
	if item.category == &"tool":
		return _use_tool(item, player)
	consume(item, player)
	return true


## Reason in Portuguese why using it now is pointless, or "".
static func why_not(item: ItemDef, player: Player) -> String:
	var data := item.data
	if item.category == &"tool":
		return _tool_refusal(data.get("tool", &""), player)
	if item.category != &"consumable":
		return "Isto não se usa assim."
	if data.has("armor"):
		return "O colete já está inteiro." if player.armor >= PlayerVitals.MAX_ARMOR else ""
	var heals: bool = data.get("heal", 0.0) > 0.0 and player.health < player.max_health
	var refreshes: bool = data.get("stamina", 0.0) > 0.0 and player.vitals.stamina_ratio() < 0.98
	if heals or refreshes or data.has("boost"):
		return ""
	return "Você está inteiro. Guarde para depois."


static func consume(item: ItemDef, player: Player) -> void:
	var data := item.data
	Inventory.remove(item.id)
	player.vitals.heal(data.get("heal", 0.0))
	if data.has("stamina"):
		player.vitals.stamina = minf(
			player.vitals.stamina + float(data["stamina"]), PlayerTuning.STAMINA_MAX
		)
		player.vitals.winded = false
	if data.has("boost"):
		player.vitals.boost_left = maxf(player.vitals.boost_left, data["boost"])
	if data.has("armor"):
		player.vitals.add_armor(data["armor"])
		Sound.play_at(&"armor", player.global_position)
	else:
		Sound.play_at(&"heal", player.global_position)
	Game.add_stat(&"items_used")


static func _tool_refusal(tool: StringName, player: Player) -> String:
	if tool != &"repair_kit":
		return PASSIVE_TOOLS.get(tool, "")
	var car := _repair_target(player)
	if car == null:
		return "Chegue perto de um veículo parado."
	return "Este veículo não precisa de conserto." if car.health >= car.max_health else ""


static func _use_tool(item: ItemDef, player: Player) -> bool:
	match item.data.get("tool", &""):
		&"flashlight":
			player.equipment.toggle_flashlight()
			return true
		&"repair_kit":
			repair(_repair_target(player), item.data["repair"])
			Inventory.remove(item.id)
			return true
	return false


static func _repair_target(player: Player) -> Vehicle:
	var car := player.vehicle if player.vehicle != null else player.vehicles.nearest()
	if car == null or car.linear_velocity.length() > 1.5:
		return null
	return car


static func repair(car: Vehicle, amount: float) -> void:
	if car.has_method(&"repair"):
		car.call(&"repair", amount)
	else:
		car.health = minf(car.health + amount, car.max_health)
	Sound.play_at(&"wrench", car.global_position)
	Events.notify.emit("Remendo feito. Aguenta até a oficina.", &"success")
