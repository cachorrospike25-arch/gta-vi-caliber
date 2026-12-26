class_name LooseProp
extends RigidBody3D
## A bin, a cone, a mailbox. While it stands it sleeps and the tile's
## MultiMesh draws it; once something knocks it over it takes its own mesh and
## leaves the crowd.

const MOVED: float = 0.03

var _kind: PropKind
var _crowd: MultiMesh
var _index: int = 0
var _home: Transform3D


func setup(kind: PropKind, at: Transform3D, crowd: MultiMesh, index: int) -> void:
	_kind = kind
	_crowd = crowd
	_index = index
	_home = at.orthonormalized()
	transform = _home
	collision_layer = Layers.PROP
	collision_mask = Layers.SOLID | Layers.PLAYER
	mass = kind.mass
	sleeping = true
	var holder := CollisionShape3D.new()
	holder.shape = kind.shape
	holder.position.y = kind.solid.y * 0.5
	add_child(holder)
	set_physics_process(false)
	sleeping_state_changed.connect(_on_sleep_changed)


func _on_sleep_changed() -> void:
	set_physics_process(not sleeping and _crowd != null)


func _physics_process(_delta: float) -> void:
	var is_turned := transform.basis.y.y < 0.999
	if not is_turned and position.distance_to(_home.origin) < MOVED:
		return
	set_physics_process(false)
	_crowd.set_instance_transform(_index, Transform3D(Basis.from_scale(Vector3.ZERO), _home.origin))
	_crowd = null
	var view := MeshInstance3D.new()
	view.mesh = _kind.lods[0][0]
	view.visibility_range_end = (_kind.lods[0][1] as Vector4).w
	add_child(view)
