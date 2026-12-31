extends MissionStep
## Photograph subjects. Data: subjects: [{at | actor, label, lift}], reach
## (metres). Raise the camera with the aim key, shoot with the fire key.

const GOOD_FOCUS: float = 0.55
const CAMERA_FOV: float = 38.0

var _taken: Array[bool] = []
var _camera: Camera3D = null
var _camera_before: Camera3D = null


func _start() -> void:
	Inventory.equip(&"")
	for i in (data["subjects"] as Array).size():
		var subject: Dictionary = data["subjects"][i]
		_taken.append(not StoryState.check(subject.get("if", "")))
		if not _taken[i]:
			mark("photo_%d" % i, _point(i), subject.get("label", "Fotografar"), run.color(), 0.0)
	Events.notify.emit("Mire para erguer a câmera. Dispare para fotografar.", &"info")


func _text(source: String) -> String:
	var wanted := (data["subjects"] as Array).size()
	return "%s (%d/%d)" % [source, _taken.count(true), wanted] if wanted > 1 else source


func _point(index: int) -> Vector3:
	var subject: Dictionary = data["subjects"][index]
	var base := (
		stage.find(subject["actor"]).position if subject.has("actor") else spot(subject["at"])
	)
	return base + Vector3.UP * float(subject.get("lift", 1.4))


func _tick(_delta: float) -> void:
	if not MissionHero.is_real() or run.overlay == null:
		return
	if not Input.is_action_pressed("aim") or MissionHero.is_driving():
		_lower_camera()
		return
	_raise_camera()
	var best := _best_subject()
	var focus: float = best["focus"]
	var caption: String = "Procure o assunto da foto"
	if best["index"] >= 0:
		var subject: Dictionary = data["subjects"][best["index"]]
		caption = subject.get("label", data["text"])
		if focus < GOOD_FOCUS:
			caption += "  ·  enquadre melhor"
	run.overlay.viewfinder.show_view(caption, focus)
	if Input.is_action_just_pressed("fire"):
		run.overlay.viewfinder.flash()
		Sound.play(&"camera")
		if best["index"] >= 0 and focus >= GOOD_FOCUS:
			_take(best["index"])


func _best_subject() -> Dictionary:
	var result := {"index": -1, "focus": 0.0}
	for i in _taken.size():
		if _taken[i]:
			continue
		var point := _point(i)
		var focus := framing(
			_camera.global_transform, point, float(data.get("reach", 70.0)), CAMERA_FOV
		)
		if focus > result["focus"] and _is_clear(point):
			result = {"index": i, "focus": focus}
	return result


## 0..1 quality of the framing: centred and close enough. Pure, unit-tested.
static func framing(camera: Transform3D, point: Vector3, reach: float, fov: float) -> float:
	var local := camera.affine_inverse() * point
	if local.z >= 0.0:
		return 0.0
	var distance := local.length()
	if distance > reach:
		return 0.0
	var off := rad_to_deg(Vector3.FORWARD.angle_to(local))
	var centred := clampf(1.0 - off / (fov * 0.5), 0.0, 1.0)
	return centred * lerpf(1.0, 0.75, distance / reach)


func _is_clear(point: Vector3) -> bool:
	var from := _camera.global_position
	var query := PhysicsRayQueryParameters3D.create(from, point, Layers.WORLD)
	var hit := _camera.get_world_3d().direct_space_state.intersect_ray(query)
	return hit.is_empty() or (hit["position"] as Vector3).distance_to(point) < 6.0


func _take(index: int) -> void:
	_taken[index] = true
	unmark("photo_%d" % index)
	Game.add_stat(&"photos_taken")
	if _taken.count(false) == 0:
		done()
	else:
		run.announce(objective())


func _raise_camera() -> void:
	if _camera != null:
		_camera.global_transform = _camera_before.global_transform
		return
	_camera_before = stage.get_viewport().get_camera_3d()
	_camera = Camera3D.new()
	_camera.fov = CAMERA_FOV
	_camera.far = 6000.0
	stage.add_child(_camera)
	_camera.global_transform = _camera_before.global_transform
	_camera.make_current()


func _lower_camera() -> void:
	if _camera == null:
		return
	run.overlay.viewfinder.hide()
	if is_instance_valid(_camera_before):
		_camera_before.make_current()
	_camera.queue_free()
	_camera = null


func _stop() -> void:
	_lower_camera()


func _autoplay(_delta: float) -> void:
	var next := _taken.find(false)
	if next >= 0:
		MissionHero.step_out()
		MissionHero.put(MissionPlace.ground(_point(next).x + 9.0, _point(next).z + 6.0))
		_take(next)
