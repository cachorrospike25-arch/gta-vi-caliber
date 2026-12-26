class_name ItemPickup
extends Interactable
## Something lying in the world that can be picked up. Costs nothing per
## frame: the glow pulses in its shader.

signal taken(pickup: ItemPickup)

## Pseudo item: goes to the wallet instead of the bag.
const CASH: StringName = &"cash"
const HALO_SHADER: String = "res://inventory/fx/halo.gdshader"
const REACH: float = 1.5
const TINTS: Dictionary = {
	&"equipment": Color(0.93, 0.5, 0.24),
	&"ammo": Color(0.9, 0.82, 0.64),
	&"consumable": Color(0.45, 0.85, 0.62),
	&"tool": Color(0.25, 0.72, 0.69),
	&"collectible": Color(1.0, 0.8, 0.36),
	&"mission": Color(0.95, 0.93, 0.88),
}

static var _halos: Dictionary = {}
static var _halo_mesh: PlaneMesh = null

var item_id: StringName = &""
var quantity: int = 1
## Identity for the save file; &"" for things nobody has to remember.
var uid: StringName = &""
## Collected by walking over it (money, ammunition). Off for things the
## player just dropped.
var auto_collect: bool = false

var _gone: bool = false


## Builds a pickup. Add it to the tree and set its global_position (feet
## height); see PickupManager for the ones the world spawns.
static func place(id: StringName, amount: int = 1, new_uid: StringName = &"") -> ItemPickup:
	var pickup := ItemPickup.new()
	pickup.item_id = id
	pickup.quantity = maxi(amount, 1)
	pickup.uid = new_uid
	pickup.name = "Pickup_%s" % id
	pickup._build()
	return pickup


## "Pegar Atadura", "Pegar Pinos de Pressão (12)", "Pegar R$ 40".
static func prompt_text(id: StringName, amount: int) -> String:
	if id == CASH:
		return "Pegar R$ %d" % amount
	var item := ItemDb.get_item(id)
	if item == null:
		return "Pegar"
	return "Pegar %s" % item.name if amount <= 1 else "Pegar %s (%d)" % [item.name, amount]


func _build() -> void:
	prompt = prompt_text(item_id, quantity)
	priority = 1
	var shape := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = REACH * 0.55
	shape.shape = sphere
	shape.position.y = 0.3
	add_child(shape)
	add_child(_make_halo())
	var model := _make_model()
	model.name = "Model"
	add_child(model)
	interacted.connect(_on_interacted)
	var item := ItemDb.get_item(item_id)
	auto_collect = item_id == CASH or (item != null and item.category == &"ammo")
	if auto_collect:
		add_to_group("auto_pickups")


func _make_model() -> Node3D:
	if item_id == CASH:
		return WorldModels.cash(quantity)
	var item := ItemDb.get_item(item_id)
	var model := ItemModels.create(item)
	# Lying on its side with a random turn, resting on the ground.
	var box := WorldModels.bounds_of(model)
	var holder := Node3D.new()
	holder.add_child(model)
	var lies_flat := item != null and InventoryRules.is_hand_item(item) and box.size.y > 0.12
	if lies_flat:
		model.rotation.z = PI * 0.5
		box = Transform3D(model.basis, Vector3.ZERO) * box
	model.position = Vector3(-box.get_center().x, -box.position.y + 0.02, -box.get_center().z)
	holder.rotation.y = randf() * TAU
	return holder


func _make_halo() -> MeshInstance3D:
	var category := &"collectible"
	if item_id != CASH and ItemDb.get_item(item_id) != null:
		category = ItemDb.get_item(item_id).category
	if _halo_mesh == null:
		_halo_mesh = PlaneMesh.new()
		_halo_mesh.size = Vector2(1.1, 1.1)
	if not _halos.has(category):
		var material := ShaderMaterial.new()
		material.shader = load(HALO_SHADER)
		material.set_shader_parameter("tint", TINTS.get(category, Color.WHITE))
		_halos[category] = material
	var halo := MeshInstance3D.new()
	halo.name = "Halo"
	halo.mesh = _halo_mesh
	halo.material_override = _halos[category]
	halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	halo.position.y = 0.04
	halo.visibility_range_end = 45.0
	halo.visibility_range_end_margin = 8.0
	halo.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	return halo


func _on_interacted(by: Node3D) -> void:
	collect(by)


## Moves as much as fits into the bag. Returns true when nothing is left.
func collect(by: Node3D) -> bool:
	if _gone:
		return true
	var amount := quantity
	if item_id == CASH:
		Economy.earn(quantity, "Dinheiro encontrado")
	else:
		amount = Inventory.add(item_id, quantity)
	if amount <= 0:
		Events.notify.emit("Sem espaço para %s." % ItemDb.get_item(item_id).name, &"warning")
		return false
	if uid != &"":
		Inventory.discover(item_id)
	if item_id != CASH:
		Events.notify.emit(_receipt(amount), &"success")
	quantity -= amount
	Sound.play_at(&"cash" if item_id == CASH else &"pickup", global_position)
	Game.add_stat(&"items_found", amount if item_id != CASH else 1)
	if quantity > 0:
		prompt = prompt_text(item_id, quantity)
		return false
	_gone = true
	enabled = false
	taken.emit(self)
	_fly_to(by)
	return true


func _receipt(amount: int) -> String:
	var item := ItemDb.get_item(item_id)
	var text := item.name if amount == 1 else "%s ×%d" % [item.name, amount]
	if uid != &"" and item.data.has("set"):
		var found := mini(int(Inventory.discovered.get(item_id, 0)), int(item.data["set"]))
		text += "  %d/%d" % [found, item.data["set"]]
	return text


## Short hop into the hand instead of blinking out.
func _fly_to(by: Node3D) -> void:
	collision_layer = 0
	$Halo.visible = false
	if by == null or not is_inside_tree():
		queue_free()
		return
	var tween := create_tween().set_parallel()
	tween.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	var goal := by.global_position + Vector3.UP * 0.95
	tween.tween_property(self, "global_position", goal, 0.2)
	tween.tween_property(self, "scale", Vector3.ONE * 0.25, 0.2)
	tween.chain().tween_callback(queue_free)
