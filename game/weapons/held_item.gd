class_name HeldItem
extends Node3D
## An item in somebody's hand: model, muzzle point and the little motion of
## coming out of the pocket. Origin is the grip, the front is -Z.

var item: ItemDef

var _model: Node3D
var _muzzle: Node3D


func _init(new_item: ItemDef) -> void:
	item = new_item
	name = String(item.id).to_pascal_case()
	_model = ItemModels.create(item)
	add_child(_model)
	_muzzle = _model.find_child("Muzzle", true, false) as Node3D


## 0 = still in the pocket, 1 = in position.
func pose(ready: float) -> void:
	var eased := 1.0 - pow(1.0 - clampf(ready, 0.0, 1.0), 3.0)
	_model.position = Vector3(0.0, lerpf(-0.16, 0.0, eased), lerpf(0.1, 0.0, eased))
	_model.rotation.x = lerpf(-1.1, 0.0, eased)
	_model.scale = Vector3.ONE * lerpf(0.55, 1.0, eased)


func muzzle_position() -> Vector3:
	return _muzzle.global_position if _muzzle != null else global_position - global_basis.z * 0.4
