class_name UiPalette
extends RefCounted
## Colours of the interface: ivory lettering on blue steel, rust accents,
## the thin lines of a navigation chart. Everything visual reads from here.

const DEEP := Color("0c1319")
const STEEL_900 := Color("111b23")
const STEEL_800 := Color("18242e")
const STEEL_700 := Color("20303c")
const STEEL_600 := Color("2b3a46")
const STEEL_500 := Color("3d5061")
const STEEL_400 := Color("607789")
const STEEL_300 := Color("93a7b5")
const IVORY := Color("f3ede0")
const IVORY_SOFT := Color("cfcabd")
const RUST := Color("b5532a")
const RUST_BRIGHT := Color("e0733f")
const RUST_DARK := Color("6d3018")
const SAND := Color("e6cfa3")
const TEAL := Color("3fa7a0")
const TEAL_BRIGHT := Color("62cfc6")
const BUOY := Color("e8b23a")
const DANGER := Color("d9482f")

## Marker tints that stay apart for the common kinds of colour blindness.
const SAFE_MARKERS: Dictionary = {
	&"mission": Color("f0e442"),
	&"side": Color("56b4e9"),
	&"police": Color("cc79a7"),
	&"danger": Color("d55e00"),
	&"good": Color("56b4e9"),
	&"waypoint": Color("ffffff"),
}
const MARKERS: Dictionary = {
	&"mission": Color("e8b23a"),
	&"side": Color("62cfc6"),
	&"police": Color("5c9dff"),
	&"danger": Color("d9482f"),
	&"good": Color("62cfc6"),
	&"waypoint": Color("e0733f"),
}


## Meaning-based tint, honouring the colour-blind-safe option.
static func marker(meaning: StringName) -> Color:
	var table := SAFE_MARKERS if bool(UiPrefs.read(&"colorblind_markers")) else MARKERS
	return table.get(meaning, IVORY)


static func faded(color: Color, alpha: float) -> Color:
	return Color(color.r, color.g, color.b, color.a * alpha)


## Tint of a notification or a ledger entry.
static func for_kind(kind: StringName) -> Color:
	match kind:
		&"success":
			return TEAL_BRIGHT
		&"warning":
			return BUOY
		&"money":
			return SAND
		&"phone":
			return STEEL_300
	return IVORY
