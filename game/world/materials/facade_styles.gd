class_name FacadeStyles
extends RefCounted
## Window systems used by facade.gdshader. Each style becomes one column of a
## small float texture; walls refer to it by number.

enum Kind { WINDOW, CURTAIN, SHOP, ROLLER, BLIND, COBOGO, SASH }
enum Use { HOME, OFFICE, SHOP, HOTEL, NONE }

const ROWS: int = 5
const DEFAULTS: Dictionary = {
	"margin": 0.75,
	"sill": 0.95,
	"head": 0.5,
	"recess": 0.18,
	"frame": Color("#ECE8DE"),
	"frame_width": 0.055,
	"panes": Vector2(2, 1),
	"kind": Kind.WINDOW,
	"use": Use.HOME,
	"glass": Color("#9FB3B5"),
	"mirror": 0.12,
	"shutters": 0.06,
	"curtains": 0.75,
	"gloss": 0.0,
	"metal": 0.0,
}
const TABLE: Dictionary = {
	&"blind": {"kind": Kind.BLIND, "use": Use.NONE},
	&"home": {},
	&"home_tall":
	{"margin": 0.8, "sill": 0.12, "head": 0.45, "shutters": 0.3, "frame": Color("#3B5B49")},
	&"home_wide":
	{
		"margin": 0.42,
		"sill": 0.9,
		"frame": Color("#4A4E50"),
		"panes": Vector2(3, 1),
		"recess": 0.14
	},
	&"home_small": {"margin": 1.05, "sill": 1.45, "head": 0.55, "panes": Vector2(1, 1)},
	&"balcony_door":
	{"margin": 0.3, "sill": 0.06, "head": 0.38, "recess": 0.22, "frame": Color("#5B6165")},
	&"cobogo":
	{
		"margin": 0.1,
		"sill": 0.12,
		"head": 0.12,
		"kind": Kind.COBOGO,
		"frame": Color("#E2D9C6"),
		"recess": 0.1
	},
	&"colonial":
	{
		"margin": 0.8,
		"sill": 0.75,
		"head": 0.55,
		"recess": 0.28,
		"shutters": 0.4,
		"frame": Color("#2F5F86")
	},
	&"colonial_door":
	{
		"margin": 0.75,
		"sill": 0.05,
		"head": 0.6,
		"recess": 0.3,
		"shutters": 0.5,
		"frame": Color("#2F6F5B")
	},
	&"curtain_blue":
	{
		"margin": 0.0,
		"sill": 0.9,
		"head": 0.0,
		"recess": 0.04,
		"kind": Kind.CURTAIN,
		"use": Use.OFFICE,
		"glass": Color("#6F98AE"),
		"mirror": 0.62,
		"frame": Color("#C3CACD"),
		"panes": Vector2(1, 1),
		"gloss": 0.85,
		"metal": 0.5,
		"curtains": 0.4
	},
	&"curtain_dark":
	{
		"margin": 0.0,
		"sill": 0.7,
		"head": 0.0,
		"recess": 0.05,
		"kind": Kind.CURTAIN,
		"use": Use.OFFICE,
		"glass": Color("#46525A"),
		"mirror": 0.7,
		"frame": Color("#23282B"),
		"gloss": 0.8,
		"metal": 0.55,
		"curtains": 0.35
	},
	&"curtain_sea":
	{
		"margin": 0.0,
		"sill": 0.8,
		"head": 0.0,
		"recess": 0.04,
		"kind": Kind.CURTAIN,
		"use": Use.OFFICE,
		"glass": Color("#6FAFA4"),
		"mirror": 0.6,
		"frame": Color("#E8ECEA"),
		"panes": Vector2(2, 1),
		"gloss": 0.85,
		"metal": 0.4,
		"curtains": 0.4
	},
	&"ribbon":
	{
		"margin": 0.0,
		"sill": 0.95,
		"head": 0.45,
		"recess": 0.24,
		"use": Use.OFFICE,
		"frame": Color("#3F4548"),
		"panes": Vector2(2, 1),
		"mirror": 0.35,
		"curtains": 0.55
	},
	&"office_grid":
	{
		"margin": 0.34,
		"sill": 0.42,
		"head": 0.36,
		"recess": 0.5,
		"use": Use.OFFICE,
		"frame": Color("#2E3438"),
		"panes": Vector2(1, 1),
		"mirror": 0.4,
		"curtains": 0.5
	},
	&"office_slot":
	{
		"margin": 0.5,
		"sill": 0.0,
		"head": 0.0,
		"recess": 0.4,
		"use": Use.OFFICE,
		"frame": Color("#4B4238"),
		"panes": Vector2(1, 2),
		"mirror": 0.5
	},
	&"shop":
	{
		"margin": 0.14,
		"sill": 0.32,
		"head": 0.95,
		"recess": 0.4,
		"kind": Kind.SHOP,
		"use": Use.SHOP,
		"frame": Color("#3C4144"),
		"frame_width": 0.07,
		"mirror": 0.05,
		"glass": Color("#C9D4D2")
	},
	&"lobby":
	{
		"margin": 0.06,
		"sill": 0.04,
		"head": 0.5,
		"recess": 0.6,
		"use": Use.OFFICE,
		"frame": Color("#2B3034"),
		"panes": Vector2(2, 2),
		"mirror": 0.3,
		"curtains": 0.0
	},
	&"roller":
	{
		"margin": 0.3,
		"sill": 0.0,
		"head": 0.7,
		"recess": 0.22,
		"kind": Kind.ROLLER,
		"use": Use.NONE,
		"frame": Color("#7E8A8C")
	},
	&"hotel":
	{
		"margin": 0.22,
		"sill": 0.08,
		"head": 0.35,
		"recess": 0.3,
		"use": Use.HOTEL,
		"frame": Color("#D9DEDE"),
		"mirror": 0.3,
		"curtains": 0.9
	},
	&"sash":
	{
		"margin": 0.55,
		"sill": 1.5,
		"head": 0.7,
		"recess": 0.3,
		"kind": Kind.SASH,
		"use": Use.OFFICE,
		"frame": Color("#3D5148"),
		"frame_width": 0.06,
		"panes": Vector2(5, 4),
		"mirror": 0.08,
		"curtains": 0.0
	},
	&"vent":
	{
		"margin": 0.12,
		"sill": 4.2,
		"head": 0.7,
		"recess": 0.12,
		"kind": Kind.SASH,
		"use": Use.OFFICE,
		"frame": Color("#6A7070"),
		"panes": Vector2(4, 1),
		"mirror": 0.1,
		"curtains": 0.0
	},
	&"hill":
	{
		"margin": 0.95,
		"sill": 0.95,
		"head": 0.72,
		"recess": 0.12,
		"frame": Color("#B9BDBC"),
		"shutters": 0.12,
		"curtains": 0.6
	},
	&"hill_door":
	{
		"margin": 1.05,
		"sill": 0.0,
		"head": 0.6,
		"recess": 0.12,
		"kind": Kind.ROLLER,
		"use": Use.NONE,
		"frame": Color("#6E4A32")
	},
	&"villa":
	{
		"margin": 0.08,
		"sill": 0.05,
		"head": 0.35,
		"recess": 0.45,
		"frame": Color("#2A2D2F"),
		"panes": Vector2(1, 1),
		"mirror": 0.35,
		"curtains": 0.45,
		"shutters": 0.0
	},
	&"timber":
	{
		"margin": 0.82,
		"sill": 0.9,
		"head": 0.5,
		"recess": 0.2,
		"shutters": 0.35,
		"frame": Color("#6B4A32"),
		"panes": Vector2(2, 2)
	},
	&"terminal":
	{
		"margin": 0.0,
		"sill": 0.3,
		"head": 0.2,
		"recess": 0.08,
		"kind": Kind.CURTAIN,
		"use": Use.HOTEL,
		"glass": Color("#8FB4B8"),
		"mirror": 0.45,
		"frame": Color("#DDE1E0"),
		"panes": Vector2(2, 3),
		"curtains": 0.0
	},
}

static var _names: Array = TABLE.keys()


static func id(name: StringName) -> int:
	return maxi(_names.find(name), 0)


static func build_texture() -> ImageTexture:
	var image := Image.create(_names.size(), ROWS, false, Image.FORMAT_RGBAF)
	for column in _names.size():
		var style: Dictionary = DEFAULTS.duplicate()
		style.merge(TABLE[_names[column]], true)
		var frame: Color = style["frame"]
		var glass: Color = style["glass"]
		var panes: Vector2 = style["panes"]
		image.set_pixel(
			column, 0, Color(style["margin"], style["sill"], style["head"], style["recess"])
		)
		image.set_pixel(column, 1, Color(frame.r, frame.g, frame.b, style["frame_width"]))
		image.set_pixel(
			column, 2, Color(panes.x, panes.y, float(style["kind"]), float(style["use"]))
		)
		image.set_pixel(column, 3, Color(glass.r, glass.g, glass.b, style["mirror"]))
		image.set_pixel(
			column, 4, Color(style["shutters"], style["curtains"], style["gloss"], style["metal"])
		)
	return ImageTexture.create_from_image(image)
