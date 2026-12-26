class_name RigAnimator
extends RefCounted

signal finished(action: StringName)


func _init(_rig: Node3D, _skeleton: Skeleton3D) -> void:
	pass


static func has_action(_action: StringName) -> bool:
	return false


func process(_delta: float) -> void:
	pass


func set_body(_size: float, _sole: float) -> void:
	pass


func set_locomotion(_speed: float, _stance: StringName, _turn: float) -> void:
	pass


func set_aim(_weight: float, _pitch: float, _grip: StringName) -> void:
	pass


func play(_action: StringName) -> bool:
	return false


func stop() -> void:
	pass


func set_talking(_talking: bool) -> void:
	pass


func look_at_point(_point: Vector3, _weight: float) -> void:
	pass


func stop_looking() -> void:
	pass


func set_detail(_level: int) -> void:
	pass
