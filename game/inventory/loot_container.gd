class_name LootContainer
extends Interactable
## A box that can be opened: crate, toolbox, cooler or strongbox. What does
## not fit in the bag is left lying in front of it.

signal opened(container: LootContainer)

const KINDS: Dictionary = {
	&"crate": {"prompt": "Abrir caixote", "seconds": 0.7, "sound": &"impact_wood"},
	&"toolbox": {"prompt": "Abrir caixa de ferramentas", "seconds": 0.5, "sound": &"clank"},
	&"cooler": {"prompt": "Abrir isopor", "seconds": 0.4, "sound": &"trunk"},
	&"strongbox": {"prompt": "Arrombar cofre", "seconds": 4.0, "sound": &"wrench"},
}
const MODEL_PATH: String = "res://inventory/models/box_%s.glb"
const WALK_AWAY: float = 2.4

var kind: StringName = &"crate"
var uid: StringName = &""
var is_open: bool = false

var _lid: Node3D = null
var _user: Player = null
var _progress: float = 0.0


static func build(new_kind: StringName, new_uid: StringName = &"") -> LootContainer:
	var box := LootContainer.new()
	box.kind = new_kind if KINDS.has(new_kind) else &"crate"
	box.uid = new_uid
	box.name = "Loot_%s" % box.kind
	box._assemble()
	return box


func _assemble() -> void:
	prompt = KINDS[kind]["prompt"]
	priority = 1
	var path := MODEL_PATH % kind
	var model: Node3D = null
	if ResourceLoader.exists(path):
		model = (load(path) as PackedScene).instantiate() as Node3D
	else:
		model = WorldModels.plain_box()
	model.name = "Model"
	add_child(model)
	_lid = model.find_child("Lid", true, false) as Node3D
	var box := WorldModels.bounds_of(model)
	var reach := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = maxf(box.size.x, box.size.z) * 0.5 + 0.35
	reach.shape = sphere
	reach.position.y = box.size.y * 0.5
	add_child(reach)
	var solid := StaticBody3D.new()
	solid.collision_layer = Layers.PROP
	solid.collision_mask = 0
	solid.set_meta(&"surface", &"wood" if kind == &"crate" else &"metal")
	var hull := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = box.size
	hull.shape = shape
	hull.position = box.get_center()
	solid.add_child(hull)
	add_child(solid)
	interacted.connect(_on_interacted)
	set_physics_process(false)


func _on_interacted(by: Node3D) -> void:
	_user = by as Player
	if _user == null or is_open:
		return
	enabled = false
	_progress = 0.0
	set_physics_process(true)
	Sound.play_at(KINDS[kind]["sound"], global_position, -4.0)


func _physics_process(delta: float) -> void:
	if not is_instance_valid(_user) or _user.is_down() or _walked_away():
		_stop()
		return
	_progress += delta
	var needed: float = KINDS[kind]["seconds"]
	_user.action_progress = clampf(_progress / needed, 0.0, 1.0)
	if kind == &"strongbox" and fmod(_progress, 0.8) < delta:
		Sound.play_at(&"wrench", global_position)
		CombatFx.sparks(global_position + Vector3.UP * 0.5, Vector3.UP, 0.4)
	if _progress >= needed:
		_user.action_progress = 0.0
		open(_user)
		set_physics_process(false)


func _walked_away() -> bool:
	return _user.global_position.distance_to(global_position) > WALK_AWAY


func _stop() -> void:
	if is_instance_valid(_user):
		_user.action_progress = 0.0
	enabled = true
	set_physics_process(false)


## Opens the lid and hands over the contents.
func open(by: Player) -> void:
	show_open(true)
	opened.emit(self)
	Game.add_stat(&"containers_opened")
	var random := RandomNumberGenerator.new()
	random.randomize()
	for entry in LootTable.roll(kind, random):
		_give(entry["id"], entry["quantity"], by)
	if kind == &"strongbox":
		Events.danger_raised.emit(global_position, 15.0, 0.3)
		CombatNoise.crime(by, &"theft", global_position, 1)


func _give(id: StringName, amount: int, by: Node3D) -> void:
	var loose := ItemPickup.place(id, amount)
	get_parent().add_child(loose)
	loose.global_position = global_position + global_basis.z * 0.7
	loose.collect(by)


## Lid up without giving anything: already emptied before.
func show_open(animated: bool) -> void:
	is_open = true
	enabled = false
	if _lid == null:
		return
	var angle := deg_to_rad(-105.0)
	if not animated:
		_lid.rotation.x = angle
		return
	var tween := create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(_lid, "rotation:x", angle, 0.45)
