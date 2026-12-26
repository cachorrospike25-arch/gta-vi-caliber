class_name MissionJournal
extends RefCounted
## What has been played: completed missions, race records, job levels.

## Mission id -> {"day", "count", "seconds"}
var records: Dictionary = {}
## Race id -> {"best": seconds, "place": best place}
var races: Dictionary = {}
## Job kind -> shifts completed.
var jobs: Dictionary = {}


func note_completed(id: StringName, seconds: float) -> void:
	var record: Dictionary = records.get(id, {"day": Clock.day, "count": 0, "seconds": seconds})
	record["count"] += 1
	record["seconds"] = minf(record["seconds"], seconds)
	records[id] = record


func record_race(id: StringName, seconds: float, place: int) -> void:
	var record: Dictionary = races.get(id, {"best": seconds, "place": place})
	record["best"] = minf(record["best"], seconds)
	record["place"] = mini(record["place"], place)
	races[id] = record


func job_level(kind: StringName) -> int:
	return int(jobs.get(kind, 0))


## Log for the interface: active first, then finished, newest last.
func entries(active: StringName) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for mission in MissionDb.all():
		var id: StringName = mission["id"]
		if id != active and not records.has(id):
			continue
		var record: Dictionary = records.get(id, {})
		var entry := {
			"id": id,
			"title": mission["title"],
			"kind": mission["kind"],
			"act": mission.get("act", 0),
			"summary": mission.get("summary", ""),
			"status": &"active" if id == active else &"completed",
			"day": record.get("day", 0),
			"count": record.get("count", 0),
			"best_time": races.get(id, {}).get("best", 0.0),
			"can_replay": id != active and can_replay(mission),
		}
		result.append(entry)
	return result


static func can_replay(mission: Dictionary) -> bool:
	return mission.get("replay", mission["kind"] != &"main" or mission.get("act", 0) < 5)


func reset() -> void:
	records.clear()
	races.clear()
	jobs.clear()


func to_save() -> Dictionary:
	return {"records": records, "races": races, "jobs": jobs}


func from_save(saved: Dictionary) -> void:
	records = saved.get("records", {})
	races = saved.get("races", {})
	jobs = saved.get("jobs", {})
