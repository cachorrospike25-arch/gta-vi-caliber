class_name NetSnare
extends Node3D
## The weighted net of the Tarrafa: a bundle in flight, a cage of rope around
## whoever it catches, a tangle on the ground when it misses.

const GROUND_SECONDS: float = 6.0

var _mesh: MeshInstance3D = MeshInstance3D.new()
var _victim: Node3D = null
var _left: float = 1.0
var _age: float = 0.0


func _init() -> void:
	var shape := SphereMesh.new()
	shape.radius = 0.5
	shape.height = 1.0
	shape.radial_segments = 20
	shape.rings = 10
	shape.material = FxMaterials.net()
	_mesh.mesh = shape
	_mesh.scale = Vector3(0.5, 0.5, 0.35)
	add_child(_mesh)


func _ready() -> void:
	set_physics_process(_victim != null or _left < 1.0)


func _process(delta: float) -> void:
	_age += delta
	if _victim == null and get_parent() is Projectile:
		var open := minf(_age * 4.0, 1.0)
		_mesh.scale = Vector3(0.4 + open * 1.5, 0.4 + open * 1.5, 0.35)


## Closes around a body and lets go after `seconds`.
func wrap(victim: Node3D, seconds: float) -> void:
	_victim = victim
	_left = seconds
	reparent(victim, false)
	transform = Transform3D(Basis.IDENTITY, Vector3.UP * 0.92)
	_mesh.scale = Vector3(1.5, 2.6, 1.5)
	var tween := create_tween()
	tween.tween_property(_mesh, "scale", Vector3(1.02, 1.95, 1.02), 0.25)
	tween.tween_interval(maxf(seconds - 0.7, 0.1))
	tween.tween_property(_mesh, "scale", Vector3(1.7, 0.08, 1.7), 0.45)
	tween.parallel().tween_property(self, "position:y", 0.05, 0.45)
	tween.tween_interval(1.0)
	tween.tween_callback(queue_free)


## Missed: flops on the ground and fades.
func lie_down(at: Vector3, _normal: Vector3) -> void:
	reparent(CombatFx.world(self), false)
	global_transform = Transform3D(Basis.IDENTITY, at + Vector3.UP * 0.06)
	_mesh.scale = Vector3(2.2, 0.1, 2.2)
	var tween := create_tween()
	tween.tween_interval(GROUND_SECONDS)
	tween.tween_property(_mesh, "scale", Vector3(0.01, 0.01, 0.01), 0.4)
	tween.tween_callback(queue_free)
