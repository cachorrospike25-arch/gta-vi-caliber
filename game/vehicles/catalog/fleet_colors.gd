class_name FleetColors
extends RefCounted
## Factory paints, grouped by the kind of buyer.

const SETS: Dictionary = {
	&"popular":
	[
		Color(0.88, 0.88, 0.86),
		Color(0.60, 0.62, 0.64),
		Color(0.07, 0.08, 0.09),
		Color(0.52, 0.06, 0.06),
		Color(0.09, 0.24, 0.45),
		Color(0.36, 0.60, 0.56),
		Color(0.80, 0.62, 0.12),
	],
	&"family":
	[
		Color(0.62, 0.64, 0.66),
		Color(0.06, 0.065, 0.075),
		Color(0.86, 0.86, 0.84),
		Color(0.24, 0.27, 0.30),
		Color(0.08, 0.17, 0.32),
		Color(0.32, 0.05, 0.08),
		Color(0.42, 0.40, 0.34),
	],
	&"field":
	[
		Color(0.34, 0.40, 0.27),
		Color(0.70, 0.60, 0.44),
		Color(0.80, 0.80, 0.77),
		Color(0.10, 0.11, 0.12),
		Color(0.55, 0.16, 0.06),
		Color(0.16, 0.28, 0.36),
	],
	&"sport":
	[
		Color(0.86, 0.26, 0.03),
		Color(0.62, 0.03, 0.04),
		Color(0.94, 0.70, 0.04),
		Color(0.04, 0.17, 0.52),
		Color(0.04, 0.045, 0.05),
		Color(0.90, 0.90, 0.90),
		Color(0.22, 0.52, 0.20),
	],
	&"luxury":
	[
		Color(0.03, 0.032, 0.038),
		Color(0.16, 0.18, 0.20),
		Color(0.55, 0.56, 0.57),
		Color(0.05, 0.10, 0.20),
		Color(0.20, 0.03, 0.05),
		Color(0.84, 0.83, 0.79),
	],
	&"pastel":
	[
		Color(0.44, 0.66, 0.62),
		Color(0.86, 0.80, 0.66),
		Color(0.60, 0.16, 0.12),
		Color(0.36, 0.50, 0.66),
		Color(0.80, 0.58, 0.42),
		Color(0.10, 0.12, 0.13),
	],
	&"work":
	[
		Color(0.88, 0.88, 0.86),
		Color(0.80, 0.50, 0.08),
		Color(0.12, 0.26, 0.44),
		Color(0.48, 0.08, 0.06),
		Color(0.24, 0.36, 0.26),
	],
}


static func of(set_id: StringName) -> Array[Color]:
	var list: Array[Color] = []
	list.assign(SETS.get(set_id, SETS[&"popular"]))
	return list
