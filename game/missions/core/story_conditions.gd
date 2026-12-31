class_name StoryConditions
extends RefCounted
## The small condition language of mission data, dialogue, messages and
## headlines. Pure: values come from a lookup callable.
##
##   "caetano=aliado"           equal
##   "!morro"                   unset, false, 0 or empty
##   "done:m04, prova=nadia"    comma means and
##   "final=justica | livre"    bar means or (binds weaker than comma)
##   "rep:hill>=20"             numeric comparison (>= <= > <)

const OPERATORS: PackedStringArray = [">=", "<=", "!=", "=", ">", "<"]

static var _cache: Dictionary = {}


## True when the expression holds. An empty expression always holds.
static func check(expression: String, lookup: Callable) -> bool:
	if expression.is_empty():
		return true
	for alternative: Array in parse(expression):
		var holds := true
		for term: Dictionary in alternative:
			if not _term_holds(term, lookup.call(term["key"])):
				holds = false
				break
		if holds:
			return true
	return false


## Array of alternatives, each an array of {"key", "op", "value"}.
static func parse(expression: String) -> Array:
	if _cache.has(expression):
		return _cache[expression]
	var result: Array = []
	for part in expression.split("|", false):
		var terms: Array = []
		for raw in part.split(",", false):
			terms.append(_parse_term(raw.strip_edges()))
		result.append(terms)
	_cache[expression] = result
	return result


## Every term of the expression, flat (the validator checks keys and values).
static func terms(expression: String) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if expression.is_empty():
		return result
	for alternative: Array in parse(expression):
		for term: Dictionary in alternative:
			result.append(term)
	return result


static func _parse_term(raw: String) -> Dictionary:
	if raw.begins_with("!"):
		return {"key": raw.substr(1).strip_edges(), "op": "!", "value": ""}
	for operator in OPERATORS:
		var at := raw.find(operator)
		if at > 0:
			return {
				"key": raw.substr(0, at).strip_edges(),
				"op": operator,
				"value": raw.substr(at + operator.length()).strip_edges(),
			}
	return {"key": raw, "op": "?", "value": ""}


static func _term_holds(term: Dictionary, value: Variant) -> bool:
	var wanted: String = term["value"]
	match term["op"]:
		"?":
			return _is_set(value)
		"!":
			return not _is_set(value)
		"=":
			return _is_set(value) and _text(value) == wanted or (wanted == "0" and not value)
		"!=":
			return _text(value) != wanted
	return _compare(term["op"], _number(value), wanted.to_float())


static func _compare(operator: String, left: float, right: float) -> bool:
	match operator:
		">=":
			return left >= right
		"<=":
			return left <= right
		">":
			return left > right
	return left < right


static func _is_set(value: Variant) -> bool:
	if value is String or value is StringName:
		return not String(value).is_empty()
	return bool(value) if value != null else false


static func _text(value: Variant) -> String:
	return "" if value == null else str(value)


static func _number(value: Variant) -> float:
	if value is int or value is float or value is bool:
		return float(value)
	return String(value).to_float() if value is String or value is StringName else 0.0
