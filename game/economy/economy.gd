extends Node
## STUB (owner: Economy). Money, prices, properties (autoload `Economy`).

const START_CASH: int = 350

var cash: int = START_CASH
var bank: int = 0
## Owned property POI ids.
var properties: Array[StringName] = [&"home_workshop"]


func _ready() -> void:
	SaveSystem.register("economy", self)


func earn(amount: int, reason: String = "") -> void:
	cash += maxi(amount, 0)
	_changed(amount, reason)


## Takes cash first, then the bank card. False when there is not enough.
func spend(amount: int, reason: String = "") -> bool:
	if not can_afford(amount):
		return false
	var from_cash := mini(cash, amount)
	cash -= from_cash
	bank -= amount - from_cash
	_changed(-amount, reason)
	return true


func can_afford(amount: int) -> bool:
	return amount >= 0 and cash + bank >= amount


func deposit(amount: int) -> bool:
	if amount <= 0 or amount > cash:
		return false
	cash -= amount
	bank += amount
	Events.money_changed.emit(cash, bank)
	return true


func withdraw(amount: int) -> bool:
	if amount <= 0 or amount > bank:
		return false
	bank -= amount
	cash += amount
	Events.money_changed.emit(cash, bank)
	return true


func owns(property_id: StringName) -> bool:
	return property_id in properties


func _changed(amount: int, reason: String) -> void:
	Events.money_changed.emit(cash, bank)
	Events.transaction.emit(amount, reason)


func reset_state() -> void:
	cash = START_CASH
	bank = 0
	properties = [&"home_workshop"]


func save_data() -> Dictionary:
	return {"cash": cash, "bank": bank, "properties": properties}


func load_data(data: Dictionary) -> void:
	cash = data.get("cash", START_CASH)
	bank = data.get("bank", 0)
	properties.assign(data.get("properties", []))
	Events.money_changed.emit(cash, bank)
