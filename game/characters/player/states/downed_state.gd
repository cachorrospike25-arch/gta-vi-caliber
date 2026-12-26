class_name PlayerDownedState
extends PlayerState
## Out of health: the body settles, then an ambulance brings the player to
## the nearest hospital and the bill comes out of the wallet.

const FADE_SECONDS: float = 0.7
const HOURS_LOST: float = 3.0

var _time: float = 0.0
var _leaving: bool = false


func enter(_previous: StringName, args: Dictionary) -> void:
	_time = 0.0
	_leaving = false
	player.velocity = args.get("velocity", player.velocity)
	player.equipment.holster()
	player.body.set_height(PlayerTuning.CROUCH_HEIGHT)
	player.visual.play(&"fall")
	player.camera.shake(0.4)


func tick(delta: float) -> void:
	_time += delta
	if player.water_depth > PlayerTuning.FLOAT_DEPTH:
		var offset := player.water_depth - PlayerTuning.FLOAT_DEPTH
		player.velocity.y = PlayerMotion.float_speed(offset, player.velocity.y, delta)
	elif not player.is_on_floor():
		player.velocity.y -= PlayerTuning.FALL_GRAVITY * delta
	var friction := 7.0 if player.is_on_floor() else 1.0
	player.velocity.x = move_toward(player.velocity.x, 0.0, friction * delta)
	player.velocity.z = move_toward(player.velocity.z, 0.0, friction * delta)
	player.body.move_free()
	if _time > PlayerTuning.DOWNED_SECONDS and not _leaving:
		_leaving = true
		_respawn()


func _respawn() -> void:
	var tree := player.get_tree()
	var place := _hospital()
	var fee := mini(PlayerTuning.HOSPITAL_FEE, Economy.cash + Economy.bank)
	player.respawning.emit(place["name"], fee)
	await tree.create_timer(FADE_SECONDS, false).timeout
	if not _still_here():
		return
	player.held = true
	player.teleport(place["pos"], place["yaw"])
	if Game.world != null:
		await Game.world.prepare_area(player.global_position)
		if not _still_here():
			return
	player.held = false
	player.snap_to_ground()
	if fee > 0:
		Economy.spend(fee, "Atendimento hospitalar")
	Game.add_stat(&"times_downed")
	if Game.is_playing():
		Clock.advance(HOURS_LOST * 60.0)
	player.vitals.revive()
	player.visual.stop()
	player.change_state(&"ground")
	Events.player_respawned.emit()
	Events.notify.emit(_farewell(place["name"], fee), &"info")


func _still_here() -> bool:
	return is_instance_valid(player) and player.is_inside_tree()


static func _farewell(place: String, fee: int) -> String:
	if fee <= 0:
		return "Você teve alta: %s. Desta vez, por conta da casa." % place
	return "Você teve alta: %s. Atendimento: R$ %d." % [place, fee]


## Nearest hospital door, or the spawn point in test scenes without a map.
func _hospital() -> Dictionary:
	if Game.world == null:
		var at := player.global_position + Vector3.UP * 0.5
		for node in player.get_tree().get_nodes_in_group("spawn_points"):
			at = (node as Node3D).global_position
		return {"name": "Enfermaria", "pos": at, "yaw": 0.0}
	var poi := PoiCatalog.nearest(&"hospital", player.global_position)
	var facing: Vector3 = poi["facing"]
	return {
		"name": poi["name"],
		"pos": poi["pos"] + facing * 2.2,
		"yaw": PlayerMotion.yaw_of(facing),
	}


func rig_speed() -> float:
	return 0.0


func camera_mode() -> StringName:
	return &"downed"
