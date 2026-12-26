class_name TreeProps
extends RefCounted
## Street and forest trees. Three steps each: branches and many leaf cards up
## close, a light version further out, one painted card in the distance.

const CLOSE: float = 46.0
## Beyond this every tree is one painted card, all species in one draw call.
const MIDDLE: float = 140.0
const FAR: float = 100000.0
const BARK_BROWN := Color("#7A6652")
const BARK_GRAY := Color("#A39A8B")

static var _random: RandomNumberGenerator = RandomNumberGenerator.new()


static func add_all() -> void:
	var wide_leaf := LeafKit.BROAD
	var fine := LeafKit.FINE
	# name, height, trunk, crown radius (wide, tall), cell, picture, tint
	_leafy(&"tree_round", 7.6, 2.7, Vector2(2.9, 2.6), wide_leaf, 0, Color("#E9F2DC"), 5)
	_leafy(&"tree_broad", 8.6, 3.4, Vector2(4.5, 2.0), fine, 1, Color("#EEF6E0"), 7)
	_leafy(&"tree_ipe", 8.2, 3.0, Vector2(2.7, 2.4), LeafKit.BLOSSOM, 2, Color("#FFFFFF"), 5)
	_leafy(&"tree_small", 4.4, 1.7, Vector2(1.6, 1.4), fine, 6, Color("#F2F6E4"), 3)
	_leafy(&"tree_forest", 14.0, 6.4, Vector2(3.6, 3.6), wide_leaf, 0, Color("#C9DDB8"), 6)
	_leafy(&"tree_dry", 6.0, 2.6, Vector2(2.6, 1.7), wide_leaf, 7, Color("#E4DDB0"), 4)
	_pine(&"tree_pine", 13.0)
	_palm(&"palm_royal", 11.5, 15, false)
	_palm(&"palm_coco", 8.6, 14, true)
	_card()


static func _leafy(
	name: StringName,
	height: float,
	trunk: float,
	crown: Vector2,
	cell: int,
	picture: int,
	tint: Color,
	blobs: int
) -> void:
	_random.seed = hash(name)
	var heart := Vector3(0.0, height - crown.y, 0.0)
	var spots: Array[Vector3] = [Vector3(0.0, heart.y + crown.y * 0.35, 0.0)]
	for i in blobs - 1:
		var turn := TAU * i / (blobs - 1) + _random.randf_range(-0.35, 0.35)
		var out := crown.x * _random.randf_range(0.5, 0.62)
		var y := heart.y + crown.y * _random.randf_range(-0.42, 0.1)
		spots.append(Vector3(cos(turn) * out, y, sin(turn) * out))
	var kind := PropLibrary.add(name, true).body(Vector3(0.36, 3.0, 0.36))
	var bark := BARK_GRAY if name == &"tree_ipe" else BARK_BROWN
	var lean := Vector3(_random.randf_range(-0.2, 0.2), 0.0, _random.randf_range(-0.2, 0.2))
	var width := 0.13 + height * 0.012
	var size := crown.x * 0.62
	for step in 2:
		var wood := MeshBatch.new()
		wood.pen(bark, Mat.BARK)
		_trunk(wood, trunk, width, lean, 8 if step == 0 else 4)
		var leaves := MeshBatch.new()
		if step == 0:
			for spot in spots:
				_limb(wood, Vector3(lean.x, trunk * 0.92, lean.z), spot, width * 0.5)
		var count := 19 if step == 0 else 5
		var scale := 1.0 if step == 0 else 1.75
		for spot in spots:
			LeafKit.pen(leaves, tint, 0.16, 0.55 if step == 0 else 0.2, 0.0, 0.55)
			LeafKit.blob(
				leaves,
				spot,
				Vector3(size, size * crown.y / crown.x * 1.15, size),
				count,
				size * 1.12 * scale,
				LeafKit.cluster_uv(cell),
				heart,
				crown.x,
				_random
			)
		kind.lod(wood, leaves, 0.0 if step == 0 else CLOSE, CLOSE if step == 0 else MIDDLE)
	_picture(kind, picture, Vector2(crown.x * 2.25, height * 1.24), tint)


static func _pine(name: StringName, height: float) -> void:
	_random.seed = hash(name)
	var kind := PropLibrary.add(name, true).body(Vector3(0.4, 4.0, 0.4))
	var tint := Color("#DDE8D6")
	for step in 2:
		var wood := MeshBatch.new()
		wood.pen(Color("#6E5642"), Mat.BARK)
		_trunk(wood, height * 0.95, 0.24, Vector3.ZERO, 7 if step == 0 else 4)
		var leaves := MeshBatch.new()
		var tiers := 11 if step == 0 else 6
		for i in tiers:
			var t := float(i) / (tiers - 1)
			var y := lerpf(height * 0.2, height * 0.97, t)
			var wide := lerpf(3.1, 0.55, pow(t, 0.8))
			var heart := Vector3(0.0, y - wide * 0.5, 0.0)
			var cards := (4 if t < 0.7 else 3) if step == 0 else 2
			for k in cards:
				var turn := TAU * k / cards + i * 1.1
				var out := Vector3(cos(turn), -0.42, sin(turn)).normalized()
				var side := Vector3(-sin(turn), 0.0, cos(turn))
				LeafKit.pen(leaves, tint, 0.1 + 0.2 * t, 0.2, _random.randf(), 0.25)
				LeafKit.card(
					leaves,
					Vector3(0.0, y, 0.0) + out * wide * 0.48,
					side * wide * 0.8,
					out * wide * 0.62,
					LeafKit.cluster_uv(LeafKit.NEEDLES),
					heart,
					wide * 1.1
				)
		kind.lod(wood, leaves, 0.0 if step == 0 else CLOSE, CLOSE if step == 0 else MIDDLE)
	_picture(kind, 3, Vector2(6.4, height * 1.1), tint)


static func _palm(name: StringName, height: float, fronds: int, is_coco: bool) -> void:
	_random.seed = hash(name)
	var kind := PropLibrary.add(name, true).body(Vector3(0.42, 4.0, 0.42))
	var tint := Color("#F0F4DC") if is_coco else Color("#E2EED6")
	var bark := Color("#9A8468") if is_coco else Color("#C4BDB0")
	var bend := Vector3(1.7, 0.0, 0.6) if is_coco else Vector3.ZERO
	var top := Vector3(bend.x, height, bend.z)
	var cell := LeafKit.FROND_COCO if is_coco else LeafKit.FROND_ROYAL
	for step in 2:
		var wood := MeshBatch.new()
		wood.pen(bark, Mat.BARK)
		var sides := 9 if step == 0 else 4
		var parts := 7 if step == 0 else 2
		for i in parts:
			var a := float(i) / parts
			var b := float(i + 1) / parts
			var from := Vector3(bend.x * a * a, height * a, bend.z * a * a)
			var to := Vector3(bend.x * b * b, height * b, bend.z * b * b)
			var wide := lerpf(0.26, 0.15, pow(a, 0.6)) if is_coco else lerpf(0.3, 0.2, a)
			var next := lerpf(0.26, 0.15, pow(b, 0.6)) if is_coco else lerpf(0.3, 0.2, b)
			_cone(wood, from, to, wide, next, sides)
		if not is_coco:
			wood.pen(Color("#7E9A55"), Mat.STUCCO)
			_cone(wood, top, top + Vector3.UP * 1.3, 0.21, 0.13, sides)
		elif step == 0:
			for i in 7:
				var turn := TAU * i / 7.0
				wood.pen(Color("#8A8A3C") if i % 3 > 0 else Color("#7B5B36"), Mat.STUCCO)
				var at := top + Vector3(cos(turn) * 0.27, -0.24, sin(turn) * 0.27)
				ShapeKit.lathe(
					wood,
					Transform3D(Basis.IDENTITY, at),
					PackedVector2Array([Vector2(0, -0.15), Vector2(0.13, 0), Vector2(0, 0.15)]),
					6
				)
		var leaves := MeshBatch.new()
		var crown := top + Vector3.UP * (0.1 if is_coco else 1.25)
		var count := fronds if step == 0 else fronds - 5
		for i in count:
			var turn := i * 2.39996
			var tier := float(i) / count
			var lift := lerpf(1.25, -0.35 if is_coco else 0.12, tier)
			var size := Vector2(3.7, 1.15) if is_coco else Vector2(3.3, 1.35)
			LeafKit.pen(leaves, tint.darkened(tier * 0.12), 0.42, 0.4, _random.randf(), 0.6)
			LeafKit.frond(
				leaves,
				crown,
				turn,
				lift,
				size * _random.randf_range(0.88, 1.08),
				1.75 if is_coco else 1.35,
				LeafKit.frond_uv(cell),
				5 if step == 0 else 2,
				0.42
			)
		kind.lod(
			wood, leaves, 0.0 if step == 0 else CLOSE * 1.3, CLOSE * 1.3 if step == 0 else MIDDLE
		)
	_picture(kind, 5 if is_coco else 4, Vector2(7.4, height * 1.38), tint)


static func _picture(kind: PropKind, cell: int, size: Vector2, tint: Color) -> void:
	kind.picture = cell
	kind.picture_size = size
	kind.picture_tint = tint


## Whole tree on one card; the shader keeps it turned to the viewer and takes
## picture and size from the instance.
static func _card() -> void:
	var card := MeshBatch.new()
	LeafKit.pen(card, Color.WHITE, 0.0, 0.0, 0.0, 0.3)
	var corners: Array[Vector3] = [
		Vector3(-0.5, 0, 0), Vector3(0.5, 0, 0), Vector3(0.5, 1, 0), Vector3(-0.5, 1, 0)
	]
	var out: Array[Vector3] = [Vector3.BACK, Vector3.BACK, Vector3.BACK, Vector3.BACK]
	card.quad_smooth(corners, out, LeafKit.picture_uv(0))
	PropLibrary.add(&"tree_card", true).lod(null, card, MIDDLE, FAR, &"billboard")


static func _trunk(
	batch: MeshBatch, height: float, width: float, lean: Vector3, sides: int
) -> void:
	_cone(batch, Vector3(0, -0.4, 0), Vector3(0, 0.35, 0), width * 1.75, width * 1.1, sides)
	var middle := lean * 0.4 + Vector3.UP * height * 0.55
	_cone(batch, Vector3(0, 0.35, 0), middle, width * 1.1, width * 0.86, sides)
	_cone(batch, middle, lean + Vector3.UP * height, width * 0.86, width * 0.6, sides)


static func _limb(batch: MeshBatch, from: Vector3, to: Vector3, width: float) -> void:
	var knee := from.lerp(to, 0.5) + Vector3(0.0, -0.18, 0.0)
	_cone(batch, from, knee, width, width * 0.7, 5)
	_cone(batch, knee, to, width * 0.7, width * 0.25, 4)


## Tapered round piece between two points.
static func _cone(
	batch: MeshBatch, from: Vector3, to: Vector3, wide: float, narrow: float, sides: int
) -> void:
	var up := (to - from).normalized()
	var guide := Vector3.RIGHT if absf(up.x) < 0.9 else Vector3.BACK
	var x := guide.cross(up).normalized()
	ShapeKit.cylinder(
		batch,
		Transform3D(Basis(x, up, x.cross(up)), from),
		wide,
		narrow,
		from.distance_to(to),
		sides,
		false
	)
