class_name CharacterRig
extends Node3D
## Visual body plus animation. Origin at the feet, faces -Z. Bodies (Player,
## Npc) own the physics; the rig only shows it.
##
## Seats: for the stances "sit", "drive" and "ride" the origin is the point
## where the hips touch the cushion, not the floor.

signal action_finished(action: StringName)

## Height in metres of the modelled bodies.
const BASE_HEIGHT: Dictionary = {&"male": 1.739, &"female": 1.6}
const AVERAGE_HEIGHT: Dictionary = {&"male": 1.76, &"female": 1.64}
const NEAR := 0
const REDUCED := 1
const FAR := 2
const FROZEN := 3

var profile: CharacterProfile
var skeleton: Skeleton3D
var animator: RigAnimator
var face: FaceAnimator

var _look: CharacterLook
var _nodes: Array[MeshInstance3D] = []
var _head_mount: BoneAttachment3D
var _hands: Dictionary = {}
var _held: Dictionary = {}
var _detail := NEAR
var _mesh_level := -1
var _is_player := false


func _ready() -> void:
	if profile != null and skeleton == null:
		apply_profile(profile)


func _process(delta: float) -> void:
	if animator != null:
		animator.process(delta)
	if face != null and _mesh_level == 0:
		face.process(delta)


## Rebuilds the look from a changed profile (wardrobe, barber).
func apply_profile(new_profile: CharacterProfile) -> void:
	var same_body := skeleton != null and profile != null and profile.body == new_profile.body
	profile = new_profile
	if not same_body:
		_build_skeleton()
	for node in _nodes:
		node.queue_free()
	_nodes.clear()
	_look = CharacterLook.of(profile)
	for part in _look.parts:
		_nodes.append(_part_node(part))
	var size := body_scale()
	skeleton.scale = Vector3.ONE * size
	animator.set_body(size, _look.sole)
	_mesh_level = -1
	_show_level(_level_for(_detail))


## Actual height in metres, shoes not counted.
func body_height() -> float:
	return AVERAGE_HEIGHT[profile.body] * profile.height


func body_scale() -> float:
	return body_height() / BASE_HEIGHT[profile.body]


## Continuous state, call every frame. speed in m/s along the facing.
## stance: &"stand", &"crouch", &"air", &"swim", &"sit", &"drive", &"ride",
## &"climb"
func set_locomotion(speed: float, stance: StringName = &"stand", turn: float = 0.0) -> void:
	if animator != null:
		animator.set_locomotion(speed, stance, turn)


## Aiming pose blends the torso toward pitch (radians); weight 0..1.
## grip: &"none", &"one_hand", &"two_hand", &"melee"
func set_aim(weight: float, pitch: float, grip: StringName = &"one_hand") -> void:
	if animator != null:
		animator.set_aim(weight, pitch, grip)


## One-shot, see RigAnimator.ACTIONS. Emits action_finished at the end.
func play_action(action: StringName) -> void:
	if animator == null or not animator.play(action):
		action_finished.emit.call_deferred(action)


func stop_action() -> void:
	if animator != null:
		animator.stop()


func has_action(action: StringName) -> bool:
	return RigAnimator.has_action(action)


## &"neutral", &"happy", &"angry", &"scared", &"sad", &"surprised", &"pain"
func set_expression(expression: StringName, weight: float = 1.0) -> void:
	if face != null:
		face.set_expression(expression, weight)


func set_talking(talking: bool) -> void:
	if face != null:
		face.talking = talking
	if animator != null:
		animator.set_talking(talking)


## Head and eyes follow a point in the world; call again to move it.
func look_at_point(point: Vector3, weight: float = 1.0) -> void:
	if animator != null:
		animator.look_at_point(point, weight)


func stop_looking() -> void:
	if animator != null:
		animator.stop_looking()


## Puts a model in a hand (&"right"/&"left"); null clears it.
func hold(item: Node3D, hand: StringName = &"right") -> void:
	var old: Node3D = _held.get(hand)
	if is_instance_valid(old) and old != item:
		old.queue_free()
	_held.erase(hand)
	if item == null or not _hands.has(hand):
		return
	if item.get_parent() != null:
		item.get_parent().remove_child(item)
	(_hands[hand] as Node3D).add_child(item)
	item.transform = Transform3D.IDENTITY
	_held[hand] = item


func held(hand: StringName = &"right") -> Node3D:
	var item: Node3D = _held.get(hand)
	return item if is_instance_valid(item) else null


## Point on the body in world space: &"head", &"hand_r", &"hand_l", &"chest".
func body_point(place: StringName) -> Vector3:
	if skeleton == null:
		return global_position + Vector3.UP * 1.5
	var bones := {&"head": "head", &"hand_r": "hand.R", &"hand_l": "hand.L", &"chest": "chest"}
	var bone := skeleton.find_bone(bones.get(place, "chest"))
	return skeleton.global_transform * skeleton.get_bone_global_pose(bone).origin


## The player keeps full detail and animates every frame.
func set_is_player(is_player: bool) -> void:
	_is_player = is_player
	if is_player:
		set_detail(NEAR)


## 0 full, 1 reduced, 2 far (cheap pose updates), 3 frozen.
func set_detail(level: int) -> void:
	if _is_player:
		level = NEAR
	if level == _detail and _mesh_level >= 0:
		return
	_detail = level
	if animator != null:
		animator.set_detail(level)
	if _look != null:
		_show_level(_level_for(level))


func detail() -> int:
	return _detail


func _level_for(level: int) -> int:
	return mini(level, 1)


func _build_skeleton() -> void:
	if skeleton != null:
		_held.clear()
		skeleton.queue_free()
	skeleton = CharacterParts.skeleton(profile.body)
	skeleton.name = "Body"
	add_child(skeleton)
	# The bodies are modelled facing +Z of the glTF space, that is -Z here.
	_head_mount = _attachment("head")
	_hands = {&"right": _hand_mount("hand.R"), &"left": _hand_mount("hand.L")}
	animator = RigAnimator.new(self, skeleton)
	animator.finished.connect(func(action: StringName) -> void: action_finished.emit(action))
	face = FaceAnimator.new()
	face.random.seed = profile.face_seed


func _attachment(bone: String) -> BoneAttachment3D:
	var mount := BoneAttachment3D.new()
	mount.name = "On_%s" % bone.replace(".", "_")
	mount.bone_name = bone
	skeleton.add_child(mount)
	return mount


func _hand_mount(bone: String) -> Node3D:
	var grip := Node3D.new()
	grip.name = "Grip"
	_attachment(bone).add_child(grip)
	grip.transform = RigGrip.transform_of(bone)
	return grip


func _part_node(part: CharacterLook.Part) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = part.key.get_file()
	if part.mount == &"body":
		skeleton.add_child(node)
		node.skin = CharacterParts.skin(profile.body)
		node.skeleton = NodePath("..")
	else:
		_head_mount.add_child(node)
		if part.mount != &"face":
			node.transform = HeadFit.transform_of(part, profile, _look.shapes)
	for key: StringName in part.uniforms:
		node.set_instance_shader_parameter(key, part.uniforms[key])
	return node


func _show_level(level: int) -> void:
	if level == _mesh_level:
		return
	_mesh_level = level
	for i in _nodes.size():
		var part := _look.parts[i]
		var node := _nodes[i]
		var mesh := CharacterParts.mesh("%s_%d" % [part.key, level])
		if mesh == null:
			mesh = CharacterParts.mesh(part.key + "_0")
		node.mesh = mesh
		if mesh == null:
			continue
		if part.surfaces.is_empty():
			node.material_override = part.material
		else:
			for surface in mesh.get_surface_count():
				node.set_surface_override_material(surface, part.surfaces[surface])
		if part.shaped:
			_apply_shapes(node, mesh)
	if face != null:
		var speakers: Array[MeshInstance3D] = []
		for i in _nodes.size():
			if _look.parts[i].key.ends_with("/head") or _look.parts[i].mount == &"face":
				speakers.append(_nodes[i])
		face.bind(speakers, _look.shapes)


func _apply_shapes(node: MeshInstance3D, mesh: Mesh) -> void:
	var index := CharacterParts.shape_index(mesh)
	for shape: StringName in _look.shapes:
		if index.has(shape):
			node.set_blend_shape_value(index[shape], _look.shapes[shape])
