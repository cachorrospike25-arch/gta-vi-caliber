extends RefCounted
## Money, shops and garages keep their books straight.


func _node(which: String) -> Node:
	return (Engine.get_main_loop() as SceneTree).root.get_node(which)


func test_paying_uses_the_bank_when_cash_runs_out() -> bool:
	var economy := _node("Economy")
	economy.call("reset_state")
	var before: int = int(economy.get("cash")) + int(economy.get("bank"))
	economy.call("earn", 500, "teste")
	var paid: bool = economy.call("spend", 300, "teste")
	var after: int = int(economy.get("cash")) + int(economy.get("bank"))
	var refused: bool = not economy.call("spend", 99999999, "teste")
	economy.call("reset_state")
	return paid and after == before + 200 and refused


func test_every_shop_sells_something() -> bool:
	for kind: StringName in [
		&"convenience",
		&"restaurant",
		&"clothing",
		&"dealership",
		&"gear",
		&"electronics",
		&"realtor",
		&"bank",
		&"barber"
	]:
		for poi in PoiCatalog.of_kind(kind):
			if Shops.offers(poi["id"]).is_empty():
				push_error("%s sells nothing" % poi["id"])
				return false
	return true


func test_fines_grow_with_the_stars() -> bool:
	return (
		Services.fine_amount(1) < Services.fine_amount(3)
		and Services.fine_amount(3) < Services.fine_amount(5)
	)
