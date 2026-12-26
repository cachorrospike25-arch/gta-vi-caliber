class_name PlayerBody
extends RefCounted
## Physical side of the player: the capsule, climbing kerbs and stairs,
## headroom checks and nudging loose props. States call move_ground() or
## move_free() once per tick.

var player: Player
## Vertical jump caused by a step this tick; the visual and the camera smooth
## it away so stairs feel like a ramp.
var step_offset: float = 0.0

var _shape: CapsuleShape3D = CapsuleShape3D.new()
var _node: CollisionShape3D
var _headroom_query: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
var _headroom_shape: CapsuleShape3D = CapsuleShape3D.new()


func _init(owner: Player, node: CollisionShape3D) -> void:
	player = owner
	_node = node
	_shape.radius = PlayerTuning.RADIUS
	_node.shape = _shape
	_headroom_shape.radius = PlayerTuning.RADIUS - 0.03
	_headroom_query.shape = _headroom_shape
	_headroom_query.collision_mask = Layers.SOLID
	_headroom_query.exclude = [owner.get_rid()]
	owner.floor_max_angle = PlayerTuning.FLOOR_ANGLE
	owner.floor_snap_length = PlayerTuning.SNAP_LENGTH
	owner.floor_constant_speed = true
	owner.max_slides = 5
	set_height(PlayerTuning.STAND_HEIGHT)


func set_height(height: float) -> void:
	if is_equal_approx(_shape.height, height) and _node.position.y > 0.0:
		return
	_shape.height = height
	_node.position.y = height * 0.5


func height() -> float:
	return _shape.height


func set_solid(solid: bool) -> void:
	player.collision_layer = Layers.PLAYER if solid else 0
	player.collision_mask = Layers.SOLID if solid else 0


## Is there space for a body of this height with its feet at `at`?
func fits(at: Vector3, body_height: float) -> bool:
	_headroom_shape.height = maxf(body_height - 0.08, _headroom_shape.radius * 2.0)
	_headroom_query.transform = Transform3D(
		Basis.IDENTITY, at + Vector3.UP * (body_height * 0.5 + 0.04)
	)
	var space := player.get_world_3d().direct_space_state
	return space.intersect_shape(_headroom_query, 1).is_empty()


## Metres of air under the feet (300 when nothing is below).
func height_above_ground() -> float:
	var from := player.global_position + Vector3.UP * 0.2
	var query := PhysicsRayQueryParameters3D.create(
		from, from + Vector3.DOWN * 300.0, Layers.SOLID, [player.get_rid()]
	)
	var hit := player.get_world_3d().direct_space_state.intersect_ray(query)
	return 300.0 if hit.is_empty() else player.global_position.y - hit["position"].y


## Walks with step-up, floor snapping and prop pushing. Returns true while
## the feet have ground (including the ticks spent rolling over a kerb).
func move_ground(delta: float) -> bool:
	var before := player.global_position.y
	var was_on_floor := player.is_on_floor()
	var climbed := _step_up(delta)
	if climbed > 0.0:
		player.global_position.y += climbed
	player.move_and_slide()
	_push_props()
	var change := player.global_position.y - before
	var flat_speed := Vector2(player.velocity.x, player.velocity.z).length()
	# Slopes also move the body up and down; only the part a walkable slope
	# cannot explain is a step.
	var natural := flat_speed * delta * 1.05 + 0.01
	if was_on_floor and absf(change) > natural:
		step_offset -= change - signf(change) * natural
		step_offset = clampf(step_offset, -0.5, 0.5)
	return player.is_on_floor() or climbed > 0.0


func move_free() -> void:
	player.move_and_slide()
	_push_props()


## Height to lift the body so this tick's motion clears a kerb or stair.
func _step_up(delta: float) -> float:
	var flat := Vector3(player.velocity.x, 0.0, player.velocity.z)
	var speed := flat.length()
	if speed < 0.15:
		return 0.0
	var ahead := flat / speed
	var reach := maxf(speed * delta, 0.03)
	var from := player.global_transform
	if not _is_blocked_by_step(from, ahead * reach):
		return 0.0
	var hit := KinematicCollision3D.new()
	var lift := PlayerTuning.STEP_HEIGHT
	if player.test_move(from, Vector3.UP * lift, hit):
		lift = hit.get_travel().y
	var raised := from.translated(Vector3.UP * lift)
	var forward := ahead * maxf(reach, PlayerTuning.RADIUS * 0.6)
	if lift < 0.04 or player.test_move(raised, forward):
		return 0.0
	raised = raised.translated(forward)
	if not player.test_move(raised, Vector3.DOWN * (lift + 0.02), hit):
		return 0.0
	var climbed := lift + hit.get_travel().y
	if climbed < 0.015 or not _is_walkable(raised.origin, ahead, lift):
		return 0.0
	return climbed


## Something steep and solid right ahead (a slope or a loose prop is not a
## step).
func _is_blocked_by_step(from: Transform3D, motion: Vector3) -> bool:
	var hit := KinematicCollision3D.new()
	if not player.test_move(from, motion, hit):
		return false
	if hit.get_normal().y > cos(player.floor_max_angle):
		return false
	return not hit.get_collider() is RigidBody3D or hit.get_collider() is Vehicle


## The capsule rests on the lip of a step, so its contact normal is useless;
## a ray just past the lip tells what the foot will actually stand on.
func _is_walkable(at: Vector3, ahead: Vector3, lift: float) -> bool:
	var origin := at + ahead * (PlayerTuning.RADIUS * 0.9) + Vector3.UP * 0.1
	var query := PhysicsRayQueryParameters3D.create(
		origin, origin + Vector3.DOWN * (lift + 0.3), Layers.SOLID, [player.get_rid()]
	)
	var hit := player.get_world_3d().direct_space_state.intersect_ray(query)
	return hit.is_empty() or hit["normal"].y > cos(player.floor_max_angle)


func _push_props() -> void:
	for index in player.get_slide_collision_count():
		var contact := player.get_slide_collision(index)
		var prop := contact.get_collider() as RigidBody3D
		if prop == null or prop is Vehicle or prop.freeze:
			continue
		var push := -contact.get_normal()
		push.y = 0.0
		var closing := player.velocity.length() - prop.linear_velocity.dot(push)
		if closing > 0.0:
			var strength := minf(prop.mass, 40.0) * minf(closing, 4.0) * 0.12
			prop.apply_impulse(push * strength, contact.get_position() - prop.global_position)


## Decays the leftover step height. Called once per rendered frame.
func settle_step(delta: float) -> float:
	step_offset = CameraFeel.exp_smoothed(step_offset, 0.0, 13.0, delta)
	if absf(step_offset) < 0.002:
		step_offset = 0.0
	return step_offset
