class_name LoosePanel
extends RigidBody3D
## A door, bonnet or bumper that came off. Few at a time, gone after a while.

const LIMIT: int = 10
const LIFE_SECONDS: float = 26.0

static var _live: Array[LoosePanel] = []

var _left: float = LIFE_SECONDS


## piece: {"mesh", "transform", "origin"} from VehicleVisual.remove_part().
static func throw(vehicle: Vehicle, piece: Dictionary) -> void:
	if not vehicle.is_inside_tree():
		return
	while _live.size() >= LIMIT:
		var oldest: LoosePanel = _live.pop_front()
		if is_instance_valid(oldest):
			oldest.queue_free()
	var panel := LoosePanel.new()
	var mesh: Mesh = piece["mesh"]
	var box := mesh.get_aabb()
	var shape := BoxShape3D.new()
	shape.size = box.size.max(Vector3.ONE * 0.05) * 0.86
	var node := CollisionShape3D.new()
	node.shape = shape
	node.position = box.get_center()
	panel.add_child(node)
	var view := MeshInstance3D.new()
	view.mesh = mesh
	for key: StringName in [&"paint_a", &"paint_b", &"wear", &"glass_state"]:
		view.set_instance_shader_parameter(key, vehicle.visual.get_value(key))
	panel.add_child(view)
	panel.mass = 14.0
	panel.collision_layer = Layers.PROP
	panel.collision_mask = Layers.WORLD
	panel.linear_damp = 0.3
	panel.angular_damp = 0.6
	vehicle.get_parent().add_child(panel)
	panel.global_transform = piece["transform"]
	var out := (panel.global_transform * box.get_center() - vehicle.global_position).normalized()
	panel.linear_velocity = vehicle.linear_velocity * 0.8 + out * 2.0 + Vector3.UP * 1.6
	panel.angular_velocity = Vector3(randf_range(-4, 4), randf_range(-3, 3), randf_range(-4, 4))
	_live.append(panel)


func _process(delta: float) -> void:
	_left -= delta
	if _left <= 0.0:
		_live.erase(self)
		queue_free()
