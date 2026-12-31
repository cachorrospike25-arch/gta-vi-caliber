extends Node
## Money, properties and the clothes Ravi owns (autoload `Economy`). No
## operation ever leaves a negative balance.

const START_CASH: int = 350

var cash: int = START_CASH
var bank: int = 0
## Owned property POI ids.
var properties: Array[StringName] = [&"home_workshop"]
## Garments bought so far, whether worn or not.
var closet: Array[StringName] = []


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


## Forced payment: takes what there is and returns how much that was.
func charge(amount: int, reason: String = "") -> int:
	var taken := clampi(amount, 0, balance())
	if taken > 0:
		spend(taken, reason)
	return taken


func balance() -> int:
	return cash + bank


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


## Buys a place of PoiCatalog. False when it is not for sale or too dear.
func buy_property(property_id: StringName) -> bool:
	var poi := PoiCatalog.get_poi(property_id)
	var price: int = poi.get("price", 0)
	if price <= 0 or owns(property_id) or not spend(price, poi["name"]):
		return false
	properties.append(property_id)
	Events.property_changed.emit(property_id, true)
	return true


func _changed(amount: int, reason: String) -> void:
	Events.money_changed.emit(cash, bank)
	Events.transaction.emit(amount, reason)


func reset_state() -> void:
	cash = START_CASH
	bank = 0
	properties = [&"home_workshop"]
	closet = []


func save_data() -> Dictionary:
	return {"cash": cash, "bank": bank, "properties": properties, "closet": closet}


func load_data(data: Dictionary) -> void:
	cash = data.get("cash", START_CASH)
	bank = data.get("bank", 0)
	properties.assign(data.get("properties", []))
	closet.assign(data.get("closet", []))
	Events.money_changed.emit(cash, bank)
