class_name MissionPhone
extends RefCounted
## Messages and calls from the cast. Entries of PhoneData arrive when their
## condition holds, one at a time and never on top of a conversation.

signal received(message: Dictionary)

const CHECK_SECONDS: float = 2.0
const GAP_SECONDS: float = 14.0
const KEEP: int = 80

## Newest first: {"id", "from", "name", "text", "day", "time", "read"}
var inbox: Array[Dictionary] = []

var _sent: Dictionary = {}
var _check: float = 0.0
var _gap: float = 4.0


func tick(delta: float, in_mission: bool, talking: bool) -> void:
	_check -= delta
	_gap -= delta
	if _check > 0.0 or _gap > 0.0 or talking:
		return
	_check = CHECK_SECONDS
	for item in PhoneData.MESSAGES:
		if _sent.has(item["id"]) or not item.has("if"):
			continue
		if in_mission and not item.get("urgent", false):
			continue
		if StoryState.check(item["if"]):
			_arrive(item)
			return


## Sends one entry now (mission actions).
func deliver(id: StringName) -> void:
	for item in PhoneData.MESSAGES:
		if item["id"] == id and not _sent.has(id):
			_arrive(item)


func unread() -> int:
	return inbox.filter(func(message: Dictionary) -> bool: return not message["read"]).size()


func mark_all_read() -> void:
	for message in inbox:
		message["read"] = true


func reset() -> void:
	inbox.clear()
	_sent.clear()
	_gap = 4.0


func to_save() -> Dictionary:
	return {"inbox": inbox, "sent": _sent.keys()}


func from_save(saved: Dictionary) -> void:
	reset()
	inbox.assign(saved.get("inbox", []))
	for id: StringName in saved.get("sent", []):
		_sent[id] = true


func _arrive(item: Dictionary) -> void:
	_sent[item["id"]] = true
	_gap = GAP_SECONDS
	var message := {
		"id": item["id"],
		"from": item["from"],
		"name": Cast.display_name(item["from"]),
		"text": item["text"],
		"day": Clock.day,
		"time": Clock.time_text(),
		"read": false,
	}
	inbox.push_front(message)
	if inbox.size() > KEEP:
		inbox.resize(KEEP)
	Sound.play(&"phone_message")
	Events.notify.emit("%s: %s" % [message["name"], message["text"]], &"phone")
	received.emit(message)
