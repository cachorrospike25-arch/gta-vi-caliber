extends Node
## Global signal bus (autoload `Events`). Modules never reach into each other:
## they emit here and listen here. Add signals only at the end of a section.
# gdlint: disable=unused-argument
@warning_ignore_start("unused_signal")

# --- lifecycle ---
signal game_started(is_new_game: bool)
signal game_saved(slot: String)
signal game_loaded(slot: String)
signal pause_changed(paused: bool)

# --- time & weather ---
signal hour_changed(hour: int)
signal day_changed(day: int)
signal weather_changed(weather_id: StringName)

# --- player ---
signal player_spawned(player: Node3D)
signal player_health_changed(health: float, max_health: float)
signal player_armor_changed(armor: float)
signal player_stamina_changed(ratio: float)
signal player_downed(cause: StringName)
signal player_respawned
signal player_entered_vehicle(vehicle: Node3D)
signal player_exited_vehicle(vehicle: Node3D)
signal player_entered_region(region_id: StringName, display_name: String)
signal player_entered_interior(poi_id: StringName)
signal player_exited_interior(poi_id: StringName)
signal outfit_changed(outfit: Dictionary)

# --- world reactions ---
## Something scary happened: NPCs in radius react (flee, duck, gawk).
signal danger_raised(position: Vector3, radius: float, intensity: float)
## Police listen. kind: &"theft", &"assault", &"shooting", &"collision",
## &"vandalism", &"trespass", &"evading". severity: 1 (petty) .. 5 (extreme).
signal crime_committed(kind: StringName, position: Vector3, severity: int, offender: Node3D)
signal npc_downed(npc: Node3D, by: Node3D)
signal vehicle_destroyed(vehicle: Node3D)
signal poi_discovered(poi_id: StringName)
signal random_event_started(event_id: StringName, position: Vector3)
signal random_event_ended(event_id: StringName, success: bool)

# --- police ---
signal wanted_level_changed(level: int)
## state: &"none", &"pursuit" (seen), &"search" (lost sight)
signal wanted_state_changed(state: StringName)

# --- economy & inventory ---
signal money_changed(cash: int, bank: int)
signal transaction(amount: int, reason: String)
signal property_changed(property_id: StringName, owned: bool)
signal garage_changed
signal inventory_changed
signal equipped_changed(item_id: StringName)
signal ammo_changed(in_clip: int, reserve: int)

# --- missions ---
signal mission_started(mission_id: StringName)
signal mission_objective_changed(mission_id: StringName, text: String)
signal mission_completed(mission_id: StringName)
signal mission_failed(mission_id: StringName, reason: String)
## Marker shown on minimap/map/world. color picks the icon tint.
signal marker_added(marker_id: StringName, position: Vector3, label: String, color: Color)
signal marker_removed(marker_id: StringName)
signal waypoint_changed(active: bool, position: Vector3)

# --- interface requests ---
## kind: &"info", &"success", &"warning", &"money", &"phone"
signal notify(text: String, kind: StringName)
signal subtitle(speaker: String, text: String, seconds: float)
## Shop UI request: shop_id is a POI id. Economy + Interface own this flow.
signal shop_requested(shop_id: StringName)
signal garage_requested(garage_id: StringName)
signal property_requested(property_id: StringName)
signal bank_requested(bank_id: StringName)
signal wardrobe_requested
