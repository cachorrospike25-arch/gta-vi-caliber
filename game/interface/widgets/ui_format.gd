class_name UiFormat
extends RefCounted
## Number, money, distance and date texts in Brazilian Portuguese.

const WEEKDAYS: PackedStringArray = [
	"Segunda-feira",
	"Terça-feira",
	"Quarta-feira",
	"Quinta-feira",
	"Sexta-feira",
	"Sábado",
	"Domingo"
]
const WEATHER: Dictionary = {
	&"clear": "Céu limpo",
	&"cloudy": "Nublado",
	&"fog": "Neblina",
	&"rain": "Chuva",
	&"storm": "Tempestade",
}


## 1850000 -> "1.850.000"
static func thousands(value: int) -> String:
	var digits := str(absi(value))
	var result := ""
	while digits.length() > 3:
		result = "." + digits.right(3) + result
		digits = digits.left(digits.length() - 3)
	return ("-" if value < 0 else "") + digits + result


static func money(value: int) -> String:
	return ("- $ " if value < 0 else "$ ") + thousands(absi(value))


static func signed_money(value: int) -> String:
	return ("+ $ " if value >= 0 else "- $ ") + thousands(absi(value))


## 1234.5 -> "1.234,5"
static func decimal(value: float, places: int = 1) -> String:
	var scaled := snappedf(absf(value), pow(10.0, -places))
	var whole := int(scaled)
	var rest := String.num(scaled - whole, places).trim_prefix("0").replace(".", ",")
	if places > 0:
		rest = "," + rest.trim_prefix(",").rpad(places, "0")
	var minus := "-" if value < 0.0 and scaled > 0.0 else ""
	return minus + thousands(whole) + (rest if places > 0 else "")


static func distance(meters: float) -> String:
	if meters < 1000.0:
		return "%d m" % (roundi(meters / 10.0) * 10 if meters >= 100.0 else roundi(meters))
	return "%s km" % decimal(meters / 1000.0, 1)


static func percent(ratio: float, places: int = 0) -> String:
	return decimal(ratio * 100.0, places) + "%"


static func signed_percent(ratio: float, places: int = 1) -> String:
	return ("+" if ratio >= 0.0 else "") + percent(ratio, places)


static func weekday(day: int) -> String:
	return WEEKDAYS[posmod(day - 1, 7)]


static func day_text(day: int) -> String:
	return "Dia %d, %s" % [day, weekday(day).to_lower()]


static func clock(minutes: float) -> String:
	return "%02d:%02d" % [int(minutes) / 60, int(minutes) % 60]


static func hours(open_close: Array) -> String:
	if int(open_close[0]) == 0 and int(open_close[1]) == 24:
		return "Aberto 24 horas"
	return "%02dh às %02dh" % [int(open_close[0]), int(open_close[1]) % 24]


static func weather(id: StringName) -> String:
	return WEATHER.get(id, "Tempo instável")


## 3725 -> "1 h 02 min"
static func duration(seconds: float) -> String:
	var total := int(seconds) / 60
	if total < 60:
		return "%d min" % total
	return "%d h %02d min" % [total / 60, total % 60]


static func plural(count: int, one: String, many: String) -> String:
	return "%d %s" % [count, one if count == 1 else many]
