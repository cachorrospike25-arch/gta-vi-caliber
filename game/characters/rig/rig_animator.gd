class_name RigAnimator
extends RefCounted
## Puts one body into motion. Layers, bottom to top: stance or gait, weapon
## pose, action (RigActions), torso pitch, glance. Every frame one RigPose is
## put together and written to the skeleton; a change of stance fades over
## from the last pose shown.

signal finished(action: StringName)

const STANCE_FADE := 0.22
const SEATED: Array[StringName] = [&"sit", &"drive", &"ride"]
## Seconds between two updates by detail level.
const PACE: Array[float] = [0.0, 0.03, 0.09, 1.0e9]
const LOOK_YAW := deg_to_rad(72.0)
const LOOK_PITCH := deg_to_rad(38.0)

var _rig: Node3D
var _skeleton: Skeleton3D
var _bones: RigBones
var _clips: ClipLibrary
var _gait: GaitBlend
var _pose: RigPose
## Last pose shown, kept while a change of stance fades.
var _old: Array[Quaternion] = []
var _old_root := Vector3.ZERO
var _fade := 0.0
var _shown := false

var _size := 1.0
var _sole := 0.0
var _hips_rest := Vector3.ZERO
var _level := 0
var _owed := 0.0

var _speed := 0.0
var _stance: StringName = &"stand"
var _turn := 0.0
var _phase := 0.0
var _time := 0.0
var _last_place := Vector3.INF
var _course := Vector2(0.0, 1.0)

var _aim := 0.0
var _aim_goal := 0.0
var _pitch := 0.0
var _grip: StringName = &"none"
var _armed := 0.0

var _action: StringName = &""
var _action_clip: ClipLibrary.Clip
var _action_time := 0.0
var _action_end := 0.0
var _action_weight := 0.0
var _action_leaving := false
var _talking := false

var _look_point := Vector3.ZERO
var _look_goal := 0.0
var _look := 0.0
var _glance := Vector2.ZERO


func _init(rig: Node3D, skeleton: Skeleton3D) -> void:
	_rig = rig
	_skeleton = skeleton
	_bones = RigBones.of(skeleton)
	_clips = ClipLibrary.of((rig as CharacterRig).profile.body)
	_gait = GaitBlend.new(_clips.strides)
	_pose = RigPose.new(_bones.count)
	_hips_rest = skeleton.get_bone_rest(_bones.hips).origin
	_time = randf() * 20.0


static func has_action(action: StringName) -> bool:
	return RigActions.has(action)


func set_body(size: float, sole: float) -> void:
	_size = size
	_sole = sole


func set_locomotion(speed: float, stance: StringName, turn: float) -> void:
	_speed = speed
	_turn = turn
	if stance != _stance:
		_stance = stance
		_begin_fade()


func set_aim(weight: float, pitch: float, grip: StringName) -> void:
	_aim_goal = clampf(weight, 0.0, 1.0)
	_pitch = pitch
	if grip != _grip:
		_grip = grip
		_begin_fade()


func play(action: StringName) -> bool:
	if not RigActions.has(action):
		return false
	_begin_fade()
	if _action != &"" and not _action_leaving:
		finished.emit.call_deferred(_action)
	_start(RigActions.resolve(action))
	return true


func stop() -> void:
	_action_leaving = true


func set_talking(talking: bool) -> void:
	_talking = talking
	if talking and _action == &"":
		play(&"sit_talk" if _stance == &"sit" else [&"talk", &"talk_b"].pick_random())
	elif not talking and _action in [&"talk", &"talk_b", &"sit_talk"]:
		stop()


func look_at_point(point: Vector3, weight: float) -> void:
	_look_point = point
	_look_goal = weight


func stop_looking() -> void:
	_look_goal = 0.0


func set_detail(level: int) -> void:
	_level = clampi(level, 0, PACE.size() - 1)


func process(delta: float) -> void:
	_owed += delta
	if _shown and _owed < PACE[_level]:
		return
	var step := minf(_owed, 0.25)
	_owed = 0.0
	_time += step
	_follow_course(step)
	_build(step)
	_write(step)


# --- layers ------------------------------------------------------------------


func _build(delta: float) -> void:
	var bones := _bones.all[mini(_level, 1)]
	_lay_stance(delta, bones)
	_lay_weapon(delta)
	_lay_action(delta)
	_tilt_torso()
	_turn_head(delta)


func _lay_stance(delta: float, bones: PackedInt32Array) -> void:
	match _stance:
		&"sit":
			_pose.lay(_clips.clip(&"sit"), _time, bones, 1.0)
		&"drive", &"ride":
			_lay_seat(bones)
		&"air":
			_pose.lay(_clips.clip(&"air"), _time, bones, 1.0)
		&"swim":
			_lay_travel(&"swim_idle", &"swim", delta, bones)
		&"climb":
			_phase = fposmod(_phase + _speed / (_clips.stride(&"climb") * _size) * delta, 1.0)
			_pose.lay(_clips.clip(&"climb"), _phase, bones, 1.0)
		_:
			_lay_gait(delta, bones)


func _lay_seat(bones: PackedInt32Array) -> void:
	var name := String(_stance)
	var steer := clampf(_turn, -1.0, 1.0)
	_pose.lay(_clips.clip(_stance), _time, bones, 1.0 - absf(steer))
	if absf(steer) > 0.001:
		var side := StringName(name + ("_left" if steer > 0.0 else "_right"))
		_pose.add(_clips.clip(side), _time, bones, absf(steer))


func _lay_travel(
	rest: StringName, travel: StringName, delta: float, bones: PackedInt32Array
) -> void:
	var share := clampf(_speed / 0.9, 0.0, 1.0)
	_phase = fposmod(_phase + _speed / (_clips.stride(travel) * _size) * delta, 1.0)
	_pose.lay(_clips.clip(rest), _time, bones, 1.0 - share)
	if share > 0.0:
		_pose.add(_clips.clip(travel), _phase, bones, share)


func _lay_gait(delta: float, bones: PackedInt32Array) -> void:
	var crouched := _stance == &"crouch"
	_gait.solve(_speed * _course.y, _speed * _course.x, _turn, _size, crouched)
	_phase = fposmod(_phase + _gait.cadence * delta, 1.0)
	var rest := &"crouch_idle" if crouched else &"idle"
	_pose.lay(_clips.clip(rest), _time, bones, 1.0 - _gait.moving)
	for i in _gait.count:
		var weight := _gait.weights[i] * _gait.moving
		if weight > 0.001:
			_pose.add(_clips.clip(_gait.names[i]), _phase, bones, weight)


## Arms with something in them: lowered, raised while aiming.
func _lay_weapon(delta: float) -> void:
	_aim = move_toward(_aim, _aim_goal, delta * 7.0)
	var held := _grip != &"none" and _stance in [&"stand", &"crouch", &"air"]
	_armed = move_toward(_armed, 1.0 if held else 0.0, delta * 6.0)
	if _armed <= 0.0 or not held:
		return
	var low := &"low_two" if _grip == &"two_hand" else &"low_one"
	var high := &"aim_two" if _grip == &"two_hand" else &"aim_one"
	var arms := _bones.upper[0]
	if _grip == &"melee":
		if _aim > 0.0:
			_pose.cover(_clips.clip(&"melee_ready"), _time, arms, _aim)
		return
	var rest := _armed * (1.0 if _grip == &"two_hand" else 0.75) * (1.0 - _aim)
	if rest > 0.01:
		_pose.cover(_clips.clip(low), _time, arms, rest)
	if _aim > 0.01:
		_pose.cover(_clips.clip(high), _time, arms, _aim)


func _lay_action(delta: float) -> void:
	if _action == &"":
		return
	var plan: Dictionary = RigActions.LIST[_action]
	_action_time += delta
	var over := not _action_clip.loop and _action_time >= _action_end
	if over and plan.has("then"):
		var done := _action
		_begin_fade()
		_start(plan["then"])
		_action_weight = 1.0
		finished.emit(done)
		plan = RigActions.LIST[_action]
	elif over:
		_action_leaving = true
	var goal := 0.0 if _action_leaving else 1.0
	var pace: float = plan.get("fade_out", 0.2) if _action_leaving else plan.get("fade_in", 0.2)
	_action_weight = move_toward(_action_weight, goal, delta / maxf(pace, 0.01))
	if _action_leaving and _action_weight <= 0.0:
		var ended := _action
		_action = &""
		finished.emit(ended)
		return
	var weight := smoothstep(0.0, 1.0, _action_weight)
	var at := _action_time * float(plan.get("speed", 1.0)) + float(plan.get("from", 0.0))
	match int(plan.get("part", RigActions.GESTURE)):
		RigActions.WHOLE:
			_pose.cover(_action_clip, at, _bones.all[0], weight)
			_pose.cover_root(_action_clip, at, weight)
		RigActions.EXTRA:
			_pose.top(_action_clip, at, _bones.upper[0], weight)
		_:
			_pose.cover(_action_clip, at, _bones.upper[0], weight)
			var still := 1.0 - _gait.moving
			if still > 0.05 and _stance == &"stand":
				_pose.cover(_action_clip, at, _bones.lower[0], weight * still)
				_pose.cover_root(_action_clip, at, weight * still)


## Shares the pitch of the aim among the bones of the back.
func _tilt_torso() -> void:
	if _aim <= 0.01 or absf(_pitch) < 0.01:
		return
	var part := Quaternion(Vector3.RIGHT, -_pitch * _aim * 0.3)
	for bone in [_bones.spine, _bones.middle, _bones.chest]:
		_pose.turns[bone] = _pose.settled(bone) * part


func _turn_head(delta: float) -> void:
	_look = move_toward(_look, _look_goal, delta * 3.0)
	if _look <= 0.0 or _level > 1:
		return
	var eyes := _rig.global_position + Vector3.UP * 1.55 * _size
	var to := _rig.global_basis.inverse() * (_look_point - eyes)
	var yaw := atan2(-to.x, -to.z)
	if absf(yaw) > LOOK_YAW * 1.6:
		yaw = 0.0
	var goal := Vector2(
		clampf(yaw, -LOOK_YAW, LOOK_YAW),
		clampf(atan2(to.y, Vector2(to.x, to.z).length()), -LOOK_PITCH, LOOK_PITCH)
	)
	_glance = _glance.lerp(goal, 1.0 - exp(-7.0 * delta))
	var half := (
		Quaternion(Vector3.UP, _glance.x * 0.5 * _look)
		* Quaternion(Vector3.RIGHT, -_glance.y * 0.5 * _look)
	)
	_pose.turns[_bones.neck] = _pose.settled(_bones.neck) * half
	_pose.turns[_bones.head] = _pose.settled(_bones.head) * half


# --- output ------------------------------------------------------------------


func _write(delta: float) -> void:
	var fading := _fade > 0.0 and _shown
	var share := 1.0
	if fading:
		_fade = maxf(_fade - delta, 0.0)
		share = smoothstep(0.0, 1.0, 1.0 - _fade / STANCE_FADE)
	var root := _pose.root
	if _stance not in SEATED:
		root.y += _sole / _size
	if fading:
		root = _old_root.lerp(root, share)
	for bone: int in _bones.all[mini(_level, 1) if _shown else 0]:
		var turn := _pose.settled(bone)
		if fading:
			turn = _old[bone].slerp(turn, share)
		_pose.turns[bone] = turn
		_skeleton.set_bone_pose_rotation(bone, turn)
	_pose.root = root
	_skeleton.set_bone_pose_position(_bones.hips, _hips_rest + root)
	_shown = true


func _begin_fade() -> void:
	if not _shown:
		return
	_old = _pose.turns.duplicate()
	for i in _old.size():
		_old[i] = _old[i].normalized()
	_old_root = _pose.root
	_fade = STANCE_FADE


func _start(action: StringName) -> void:
	var plan: Dictionary = RigActions.LIST[action]
	_action = action
	_action_clip = _clips.clip(RigActions.clip_of(action))
	_action_time = 0.0
	_action_end = plan.get("seconds", _action_clip.length - float(plan.get("from", 0.0)))
	_action_leaving = false
	_action_weight = 0.0


## Direction of travel in the body's own frame, from where it really went:
## (right, ahead). Lets a body that aims walk sideways and backwards.
func _follow_course(delta: float) -> void:
	var here := _rig.global_position
	var moved := here - _last_place
	_last_place = here
	var goal := Vector2(0.0, 1.0)
	moved.y = 0.0
	if _speed > 0.3 and moved.length() > 0.15 * delta and moved.length() < 1.0:
		var own := _rig.global_basis.inverse() * moved.normalized()
		var way := Vector2(own.x, -own.z)
		if way.y < 0.85:
			goal = way.normalized()
	_course = _course.lerp(goal, 1.0 - exp(-9.0 * delta))
	if _course.length_squared() < 0.05:
		_course = goal
	_course = _course.normalized()
