extends Node3D
## Obstacle course for the scripted playtest. +Z is south, the player starts
## at the origin looking north (-Z). Everything is a plain box.

const LANE: float = 14.0


func box(size: Vector3, at: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = Layers.WORLD
	var shape := CollisionShape3D.new()
	var solid := BoxShape3D.new()
	solid.size = size
	shape.shape = solid
	body.add_child(shape)
	var mesh := MeshInstance3D.new()
	var look := BoxMesh.new()
	look.size = size
	mesh.mesh = look
	body.add_child(mesh)
	body.position = at
	add_child(body)
	return body


func build() -> void:
	box(Vector3(260.0, 1.0, 260.0), Vector3(0.0, -0.5, 0.0))
	# Lane 1: six steps of 18 cm, then a platform.
	for index in 6:
		var height := 0.18 * float(index + 1)
		box(Vector3(4.0, height, 0.32), Vector3(LANE, height * 0.5, -4.0 - 0.32 * index))
	box(Vector3(4.0, 1.08, 4.0), Vector3(LANE, 0.54, -7.76))
	# Lane 2: a wall to vault.
	box(Vector3(4.0, 0.95, 0.3), Vector3(LANE * 2.0, 0.475, -5.0))
	# Lane 3: a block to climb.
	box(Vector3(4.0, 1.9, 4.0), Vector3(LANE * 3.0, 0.95, -6.0))
	# Lane 4: ladder on a tower.
	box(Vector3(4.0, 4.0, 4.0), Vector3(LANE * 4.0, 2.0, -6.0))
	ladder(Vector3(LANE * 4.0, 0.0, -3.9), 4.0)
	# Lane 5: a beam to crouch under.
	box(Vector3(4.0, 1.0, 3.0), Vector3(LANE * 5.0, 1.85, -6.0))
	# Lane 6: a slope too steep to stand on.
	var slope := box(Vector3(6.0, 1.0, 14.0), Vector3(LANE * 6.0, 2.2, -8.0))
	slope.rotation.x = deg_to_rad(58.0)


## An Area3D in the group "ladders" whose -Z points at the wall.
func ladder(foot: Vector3, height: float) -> void:
	var area := Area3D.new()
	area.collision_layer = Layers.INTERACTABLE
	area.collision_mask = 0
	area.add_to_group("ladders")
	var shape := CollisionShape3D.new()
	var solid := BoxShape3D.new()
	solid.size = Vector3(0.6, height, 0.3)
	shape.shape = solid
	shape.position.y = height * 0.5
	area.add_child(shape)
	area.position = foot
	add_child(area)


## A pier in deep water far from the course. `at` is on the sea surface.
func pier(at: Vector3) -> void:
	box(Vector3(60.0, 1.0, 60.0), at + Vector3(0.0, -14.0, 0.0))
	box(Vector3(6.0, 3.0, 4.0), at + Vector3(0.0, -0.7, -7.0))
