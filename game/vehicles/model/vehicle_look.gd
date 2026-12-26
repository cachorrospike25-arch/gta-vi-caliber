class_name VehicleLook
extends RefCounted
## Turns colours, plates and wear into the per-instance shader values that the
## vehicle materials read (materials/vehicle_common.gdshaderinc).

const GLYPHS: String = " ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789-.%/"
const LETTERS: String = "ABCDEFGHJKLMNPRSTUVXZ"


static func linear(color: Color, last: float) -> Vector4:
	var c := color.srgb_to_linear()
	return Vector4(c.r, c.g, c.b, last)


static func paint(visual: VehicleVisual, color: Color, finish: int = 0) -> void:
	visual.set_value(&"paint_a", linear(color, float(finish)))


## mode: 0 none, 1 roof, 2 lower body, 3 stripes, 4 bonnet.
static func second_tone(visual: VehicleVisual, color: Color, mode: int) -> void:
	visual.set_value(&"paint_b", linear(color, float(mode)))


## Plate text, up to eight characters, packed four to a number.
static func plate_value(text: String, style: int = 0) -> Vector4:
	var line := text.to_upper().left(8)
	var pad := (8 - line.length()) / 2
	line = " ".repeat(pad) + line
	line = line.rpad(8, " ")
	var words := [0, 0]
	for i in 8:
		var letter := maxi(GLYPHS.find(line[i]), 0)
		words[i / 4] |= letter << (6 * (i % 4))
	return Vector4(float(words[0]), float(words[1]), float(style), 0.0)


## Plates of Ilhavera: three letters, a digit, a letter, two digits.
static func random_plate(random: RandomNumberGenerator) -> String:
	var text := ""
	for i in 3:
		text += LETTERS[random.randi() % LETTERS.length()]
	text += " %d" % (random.randi() % 10)
	text += LETTERS[random.randi() % LETTERS.length()]
	return text + "%02d" % (random.randi() % 100)
