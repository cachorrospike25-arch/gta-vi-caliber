class_name SaveSlots
extends RefCounted
## Names and summaries of the save files, on top of SaveSystem.
##
## Main always continues from the automatic slot, so loading another one
## first makes it the automatic one (promote). The slot itself stays as it is.

const QUICK: String = "quick"
const MANUAL_COUNT: int = 6


static func manual() -> PackedStringArray:
	var result := PackedStringArray()
	for index in MANUAL_COUNT:
		result.append("slot_%d" % (index + 1))
	return result


static func all() -> PackedStringArray:
	var result := PackedStringArray([SaveSystem.AUTOSAVE_SLOT, QUICK])
	result.append_array(manual())
	return result


static func title(slot: String) -> String:
	if slot == SaveSystem.AUTOSAVE_SLOT:
		return "Automático"
	if slot == QUICK:
		return "Rápido"
	return "Registro %s" % slot.trim_prefix("slot_")


## What the menus show about a slot; {} when it is empty or unreadable.
## slot, saved_at, day, minutes, position, region, money, completed, seconds
static func summary(slot: String) -> Dictionary:
	if not SaveSystem.has_save(slot):
		return {}
	var payload := SaveSystem.read_payload(slot)
	if payload.is_empty():
		return {}
	var data: Dictionary = payload["data"]
	var clock: Dictionary = data.get("clock", {})
	var money: Dictionary = data.get("economy", {})
	var position: Vector3 = (data.get("player", {}) as Dictionary).get("position", Vector3.ZERO)
	var game: Dictionary = data.get("game", {})
	return {
		"slot": slot,
		"saved_at": float(payload.get("saved_at", 0.0)),
		"day": int(clock.get("day", 1)),
		"minutes": float(clock.get("minutes", 480.0)),
		"position": position,
		"region": MapLayout.region_at(position.x, position.z)["name"],
		"money": int(money.get("cash", 0)) + int(money.get("bank", 0)),
		"completed": (data.get("missions", {}) as Dictionary).get("completed", []).size(),
		"seconds": float((game.get("stats", {}) as Dictionary).get(&"play_seconds", 0.0)),
	}


## Most recent readable slot, or "".
static func newest() -> String:
	var best := ""
	var best_time := -1.0
	for slot in all():
		if not SaveSystem.has_save(slot):
			continue
		var saved_at := float(SaveSystem.read_payload(slot).get("saved_at", -1.0))
		if saved_at > best_time:
			best_time = saved_at
			best = slot
	return best


## Makes `slot` the one that "continue" loads. False when it has no file.
static func promote(slot: String) -> bool:
	if SaveSystem.read_payload(slot).is_empty():
		return false
	if slot == SaveSystem.AUTOSAVE_SLOT:
		return true
	var from := "%s/%s.sav" % [SaveSystem.SAVE_DIR, slot]
	var to := "%s/%s.sav" % [SaveSystem.SAVE_DIR, SaveSystem.AUTOSAVE_SLOT]
	SaveSystem.delete_slot(SaveSystem.AUTOSAVE_SLOT)
	var copied := false
	for ending: String in ["", ".bak"]:
		if FileAccess.file_exists(from + ending):
			copied = DirAccess.copy_absolute(from + ending, to + ending) == OK or copied
	return copied


## Why saving is not allowed right now, or "".
static func refusal() -> String:
	if Game.player == null:
		return "Não há jogo em andamento."
	if Game.player.is_down():
		return "Espere Ravi se levantar."
	if Police.level > 0:
		return "Despiste a Guarda Civil antes de salvar."
	return ""


## "26/12, 14:05" from a unix time, in the player's own time zone.
static func real_date(unix: float) -> String:
	var bias: int = Time.get_time_zone_from_system().get("bias", 0)
	var date := Time.get_datetime_dict_from_unix_time(int(unix) + bias * 60)
	return (
		"%02d/%02d/%d, %02d:%02d"
		% [date["day"], date["month"], date["year"], date["hour"], date["minute"]]
	)
