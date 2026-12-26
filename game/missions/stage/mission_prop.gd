class_name MissionProp
extends MissionActor
## A thing the story needs: a crate, a radio, a valve. Data keys: prop
## (model id of MissionProps), at/pos, glow (beacon ring), carried.

var picked: bool = false


func use_up() -> void:
	picked = true
	clear_prompt()
	hide_node()


func _create_node() -> Node3D:
	var model := MissionProps.build(data.get("prop", &"crate"))
	stage.add_child(model)
	model.global_position = position
	model.rotation.y = yaw
	if data.get("glow", true):
		model.add_child(MissionWorldMarker.create_glint())
	return model


func _may_show() -> bool:
	return not picked


func to_save() -> Dictionary:
	var saved := super()
	saved["picked"] = picked
	return saved


func from_save(saved: Dictionary) -> void:
	super(saved)
	picked = saved.get("picked", false)
