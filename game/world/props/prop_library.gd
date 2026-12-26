class_name PropLibrary
extends RefCounted
## All repeated objects by name. Built once on the main thread while the game
## loads; worker threads only read it afterwards.

static var _kinds: Dictionary = {}


static func ensure_built() -> void:
	if not _kinds.is_empty():
		return
	WorldMaterials.ensure_built()
	TreeProps.add_all()
	NatureProps.add_all()
	StreetProps.add_all()
	SiteProps.add_all()


static func kind(name: StringName) -> PropKind:
	return _kinds.get(name)


static func names() -> Array:
	return _kinds.keys()


## Registers a kind. `is_landmark`: visible as far as the tile itself.
static func add(name: StringName, is_landmark: bool = false) -> PropKind:
	var result := PropKind.new()
	result.is_landmark = is_landmark
	_kinds[name] = result
	return result
