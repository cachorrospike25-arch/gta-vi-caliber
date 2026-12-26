class_name RegionTracker
extends Node
## Watches the player and announces region changes and secret discoveries.

const INTERVAL: float = 0.5
const DISCOVER_RADIUS: float = 45.0

var current: StringName = &""

var _timer: float = 0.0
var _discovered: Dictionary = {}


func _ready() -> void:
	SaveSystem.register("discoveries", self)


func _process(delta: float) -> void:
	_timer += delta
	if _timer < INTERVAL or Game.player == null:
		return
	_timer = 0.0
	var position := Game.player.global_position
	var region := MapLayout.region_at(position.x, position.z)
	if region["id"] != current:
		current = region["id"]
		Events.player_entered_region.emit(current, region["name"])
	for poi in PoiCatalog.all():
		if poi["secret"] and not _discovered.has(poi["id"]):
			if position.distance_to(poi["pos"]) < DISCOVER_RADIUS:
				_discovered[poi["id"]] = true
				Game.add_stat(&"secrets_found")
				Events.poi_discovered.emit(poi["id"])


func is_discovered(id: StringName) -> bool:
	return _discovered.has(id)


func reset_state() -> void:
	_discovered.clear()


func save_data() -> Dictionary:
	return {"discovered": _discovered.keys()}


func load_data(data: Dictionary) -> void:
	_discovered.clear()
	for id: StringName in data.get("discovered", []):
		_discovered[id] = true
