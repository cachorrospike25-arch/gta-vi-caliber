class_name LeafKit
extends RefCounted
## Cards from the foliage atlas. Normals point away from the crown centre so
## that a handful of flat cards is lit like one round, leafy mass.

## Cells of foliage.png.
const BROAD: int = 0
const FINE: int = 1
const BLOSSOM: int = 2
const NEEDLES: int = 3
const FROND_ROYAL: int = 0
const FROND_COCO: int = 1
const FROND_BANANA: int = 2
const FROND_FERN: int = 3
const GRASS: int = 0
const DRY_GRASS: int = 1
const REED: int = 2
const FLOWERS: int = 3
const CORN: int = 4
const CANE: int = 5
const AGAVE: int = 6
const DEAD_GRASS: int = 7


static func cluster_uv(index: int) -> Rect2:
	return Rect2(index * 0.25 + 0.002, 0.248, 0.246, -0.246)


static func frond_uv(index: int) -> Rect2:
	@warning_ignore("integer_division")
	return Rect2((index % 2) * 0.5, 0.25 + (index / 2) * 0.125 + 0.123, 0.499, -0.121)


static func tall_uv(index: int) -> Rect2:
	return Rect2(index * 0.125 + 0.002, 0.749, 0.121, -0.247)


static func picture_uv(index: int) -> Rect2:
	return Rect2(index * 0.125 + 0.002, 0.999, 0.121, -0.247)


## Pen for leaves: tint, sway 0..1, flutter 0..1, wind phase 0..1, glow 0..1.
static func pen(
	batch: MeshBatch, color: Color, sway: float, flutter: float, phase: float, glow: float
) -> void:
	batch.pen(color, int(sway * 255), int(flutter * 255), int(phase * 255), int(glow * 255))


## One card. `heart` is the crown centre, `reach` its radius (for shading).
static func card(
	batch: MeshBatch,
	center: Vector3,
	right: Vector3,
	up: Vector3,
	uv: Rect2,
	heart: Vector3,
	reach: float
) -> void:
	var corners: Array[Vector3] = [
		center - right - up, center + right - up, center + right + up, center - right + up
	]
	var turned: Array[Vector3] = []
	for corner in corners:
		turned.append((corner - heart + Vector3.UP * reach * 0.35).normalized())
	var out := (center - heart).length() / maxf(reach, 0.01)
	var lift := (center.y - heart.y) / maxf(reach, 0.01) * 0.5 + 0.5
	batch.color.a = clampf(0.26 + 0.42 * out + 0.36 * lift, 0.2, 1.0)
	batch.quad_smooth(corners, turned, uv)


## Leafy ball: cards spread over a squashed sphere.
static func blob(
	batch: MeshBatch,
	center: Vector3,
	radius: Vector3,
	count: int,
	card_size: float,
	uv: Rect2,
	heart: Vector3,
	reach: float,
	random: RandomNumberGenerator
) -> void:
	for i in count:
		var y := 1.0 - 1.7 * (i + 0.5) / count
		var ring := sqrt(maxf(1.0 - y * y, 0.0))
		var turn := i * 2.39996 + random.randf_range(-0.4, 0.4)
		var out := Vector3(cos(turn) * ring, y, sin(turn) * ring)
		var depth := random.randf_range(0.62, 0.95)
		var at := center + out * radius * depth
		var face := (out + _any(random) * 0.75).normalized()
		var right := face.cross(Vector3.UP if absf(face.y) < 0.9 else Vector3.RIGHT).normalized()
		var up := right.cross(face)
		var spin := random.randf() * TAU
		var size := card_size * random.randf_range(0.8, 1.2) * 0.5
		batch.code_c = random.randi() % 256
		card(
			batch,
			at,
			(right * cos(spin) + up * sin(spin)) * size,
			(up * cos(spin) - right * sin(spin)) * size,
			uv,
			heart,
			reach
		)


## Upright cards crossing in the middle (grass, crops, reeds).
static func tuft(
	batch: MeshBatch, at: Vector3, size: Vector2, cards: int, uv: Rect2, turn: float = 0.0
) -> void:
	for i in cards:
		var angle := turn + PI * i / cards
		var side := Vector3(cos(angle), 0.0, sin(angle)) * size.x * 0.5
		var corners: Array[Vector3] = [
			at - side, at + side, at + side + Vector3.UP * size.y, at - side + Vector3.UP * size.y
		]
		var up: Array[Vector3] = [Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP]
		var first := batch.colors.size()
		var sway := batch.code_a
		batch.code_a = 0
		batch.quad_smooth(corners, up, uv)
		batch.code_a = sway
		# Roots stay put and dark, tips move and catch the light.
		for k: int in [0, 1]:
			batch.colors[first + k].a = 0.45
		for k: int in [2, 3]:
			batch.custom[(first + k) * 4] = sway


## Arching leaf of a palm, banana plant or fern, folded along its rib.
static func frond(
	batch: MeshBatch,
	root: Vector3,
	turn: float,
	lift: float,
	size: Vector2,
	droop: float,
	uv: Rect2,
	parts: int,
	fold: float = 0.3
) -> void:
	var flat := Vector3(cos(turn), 0.0, sin(turn))
	var across := Vector3(-flat.z, 0.0, flat.x)
	var at := root
	var angle := lift
	var sway := batch.code_a
	for i in parts:
		var along := flat * cos(angle) + Vector3.UP * sin(angle)
		var over := across.cross(along).normalized()
		if over.y < 0.0:
			over = -over
		var next := at + along * size.x / parts
		var next_angle := angle - droop / parts
		var next_along := flat * cos(next_angle) + Vector3.UP * sin(next_angle)
		var next_over := across.cross(next_along).normalized()
		if next_over.y < 0.0:
			next_over = -next_over
		var u0 := uv.position.x + uv.size.x * i / parts
		var u1 := uv.position.x + uv.size.x * (i + 1) / parts
		batch.code_a = int(sway * (i + 1.0) / parts)
		batch.color.a = 0.62 + 0.38 * (i + 1.0) / parts
		for side: float in [-1.0, 1.0]:
			var edge := across * size.y * 0.5 * side
			var a := at + edge - over * size.y * 0.5 * fold
			var b := next + edge - next_over * size.y * 0.5 * fold
			var middle := uv.position.y + uv.size.y * 0.5
			var v := middle + uv.size.y * 0.5 * side
			var n := (over + across * side * fold + Vector3.UP * 0.4).normalized()
			batch.quad_n(
				a,
				at,
				next,
				b,
				n,
				Vector2(u0, v),
				Vector2(u0, middle),
				Vector2(u1, middle),
				Vector2(u1, v)
			)
		at = next
		angle = next_angle
	batch.code_a = sway


static func _any(random: RandomNumberGenerator) -> Vector3:
	return Vector3(
		random.randf_range(-1.0, 1.0), random.randf_range(-1.0, 1.0), random.randf_range(-1.0, 1.0)
	)
