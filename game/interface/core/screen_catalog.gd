class_name ScreenCatalog
extends RefCounted
## Every page that InterfaceRoot.open() knows. Pages load on first use.

const DIR: String = "res://interface/screens/"

static var _scripts: Dictionary = {
	&"main_menu": DIR + "main_menu_screen.gd",
	&"saves": DIR + "saves_screen.gd",
	&"credits": DIR + "credits_screen.gd",
	&"pause": DIR + "pause_screen.gd",
	&"options": DIR + "options_screen.gd",
	&"map": DIR + "map_screen.gd",
	&"inventory": DIR + "inventory_screen.gd",
	&"missions": DIR + "missions_screen.gd",
	&"shop": DIR + "shop_screen.gd",
	&"confirm": DIR + "confirm_screen.gd",
}


## Lets another part of the interface add or replace a page.
static func register(id: StringName, script_path: String) -> void:
	_scripts[id] = script_path


static func has_screen(id: StringName) -> bool:
	return _scripts.has(id)


static func ids() -> Array[StringName]:
	var result: Array[StringName] = []
	result.assign(_scripts.keys())
	return result


static func create(id: StringName) -> UiScreen:
	if not _scripts.has(id):
		push_warning("unknown screen: %s" % id)
		return null
	var screen: UiScreen = (load(_scripts[id]) as GDScript).new()
	screen.id = id
	screen.name = String(id).to_pascal_case()
	return screen
