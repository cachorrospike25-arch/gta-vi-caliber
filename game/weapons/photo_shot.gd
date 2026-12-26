class_name PhotoShot
extends RefCounted
## Takes a picture with the fish-eye camera: works out who and what is in the
## frame and tells everybody through Player.photo_taken. Missions decide
## what a picture is worth.

const PEOPLE_RANGE: float = 90.0
const VEHICLE_RANGE: float = 140.0
const PLACE_RANGE: float = 900.0
const MAX_SUBJECTS: int = 12


## Returns the photo and emits it: position, direction, fov, hour, day,
## region, subjects [{node, kind, id, name, distance, share}], pois [ids].
## share: 0..1, how large the subject is in the frame.
static func take(player: Player) -> Dictionary:
	var camera := player.camera.camera_node()
	var photo := {
		"position": camera.global_position,
		"direction": -camera.global_basis.z,
		"fov": camera.fov,
		"hour": Clock.hour(),
		"day": Clock.day,
		"region": MapLayout.region_at(camera.global_position.x, camera.global_position.z)["id"],
		"subjects": subjects_in(player, camera),
		"pois": places_in(camera),
	}
	Sound.play_at(&"camera_shutter", player.global_position)
	Game.add_stat(&"photos_taken")
	player.photo_taken.emit(photo)
	return photo


## People, vehicles and anything in the group "photo_subjects", largest in
## the frame first. Things behind walls or smoke do not count.
static func subjects_in(player: Player, camera: Camera3D) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	var tree := player.get_tree()
	for group: Array in [
		["photo_subjects", &"object", PLACE_RANGE, 1.0],
		["npcs", &"person", PEOPLE_RANGE, 1.2],
		["vehicles", &"vehicle", VEHICLE_RANGE, 0.8],
	]:
		for node in tree.get_nodes_in_group(group[0]):
			var subject := node as Node3D
			if subject == null or not subject.is_visible_in_tree():
				continue
			var middle := subject.global_position + Vector3.UP * float(group[3])
			var gap := middle.distance_to(camera.global_position)
			if gap > group[2] or not camera.is_position_in_frustum(middle):
				continue
			if not _is_visible(player, camera.global_position, middle, subject):
				continue
			found.append(_describe(subject, group[1], gap, camera.fov))
	found.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["share"] > b["share"])
	return found.slice(0, MAX_SUBJECTS)


static func _describe(subject: Node3D, kind: StringName, gap: float, fov: float) -> Dictionary:
	var tall := 1.8 if kind == &"person" else 2.0
	var id: StringName = &""
	if subject.has_meta(&"photo_id"):
		id = subject.get_meta(&"photo_id")
	elif subject is Vehicle and (subject as Vehicle).spec != null:
		id = (subject as Vehicle).spec.id
	return {
		"node": subject,
		"kind": kind,
		"id": id,
		"name": String(subject.get_meta(&"photo_name", subject.name)),
		"distance": gap,
		"share": share_of_frame(tall, gap, fov),
	}


## Height of a subject as a share of the picture height.
static func share_of_frame(tall: float, distance: float, fov: float) -> float:
	var frame := 2.0 * maxf(distance, 0.1) * tan(deg_to_rad(fov) * 0.5)
	return clampf(tall / frame, 0.0, 1.0)


static func _is_visible(player: Player, from: Vector3, to: Vector3, subject: Node3D) -> bool:
	var ignore: Array[RID] = [player.get_rid()]
	if subject is CollisionObject3D:
		ignore.append((subject as CollisionObject3D).get_rid())
	return Hitscan.is_clear(from, to, player.get_world_3d(), ignore)


## Named places whose front is in the frame. Landmarks count from far away.
static func places_in(camera: Camera3D) -> Array[StringName]:
	var found: Array[StringName] = []
	if Game.world == null:
		return found
	for poi in PoiCatalog.all():
		var middle: Vector3 = poi["pos"] + Vector3.UP * 4.0
		var gap := middle.distance_to(camera.global_position)
		var limit := PLACE_RANGE if poi["kind"] == &"landmark" else 160.0
		if gap < limit and camera.is_position_in_frustum(middle):
			found.append(poi["id"])
	return found
