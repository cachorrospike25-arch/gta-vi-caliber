class_name Newspaper
extends RefCounted
## Front page of the Diário da Ilha. Headlines wait for story flags or
## statistics and are printed once, newest first.

signal printed(headline: Dictionary)

const KEEP: int = 40
const PER_EDITION: int = 3

## Newest first: {"id", "title", "body", "section", "day"}
var pages: Array[Dictionary] = []
var _printed: Dictionary = {}


## Prints up to PER_EDITION headlines whose condition now holds.
func update() -> void:
	var room := PER_EDITION
	for item in HeadlineData.HEADLINES:
		if room == 0:
			return
		if not _printed.has(item["id"]) and StoryState.check(item["if"]):
			_print_page(item)
			room -= 1


## Prints one headline by id, whatever its condition (mission actions).
func publish(id: StringName) -> void:
	for item in HeadlineData.HEADLINES:
		if item["id"] == id and not _printed.has(id):
			_print_page(item)


func front_page() -> Dictionary:
	return pages[0] if not pages.is_empty() else {}


func reset() -> void:
	pages.clear()
	_printed.clear()


func to_save() -> Dictionary:
	return {"pages": pages, "printed": _printed.keys()}


func from_save(saved: Dictionary) -> void:
	reset()
	pages.assign(saved.get("pages", []))
	for id: StringName in saved.get("printed", []):
		_printed[id] = true


func _print_page(item: Dictionary) -> void:
	_printed[item["id"]] = true
	var page := {
		"id": item["id"],
		"title": item["title"],
		"body": item["body"],
		"section": item.get("section", "Cidade"),
		"day": Clock.day,
	}
	pages.push_front(page)
	if pages.size() > KEEP:
		pages.resize(KEEP)
	Events.notify.emit("Diário da Ilha: %s" % item["title"], &"info")
	printed.emit(page)
