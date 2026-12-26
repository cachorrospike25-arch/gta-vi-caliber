class_name AmbientDriver
extends RefCounted
## Whoever drives an ambient vehicle: only a profile until the camera comes
## close, then a visible body in the seat. Becomes an Npc when pulled out.

const SHOW_AT: float = 34.0
const MAX_SHOWN: Array[int] = [3, 7, 12, 18]

static var _shown: int = 0

var profile: CharacterProfile
var rig: CharacterRig = null


static func random(wealth: float, role: StringName, dice: RandomNumberGenerator) -> AmbientDriver:
	var driver := AmbientDriver.new()
	driver.profile = CharacterFactory.random_profile(dice, role, wealth)
	return driver


## Shows or hides the body; called a few times per second.
func watch(vehicle: Vehicle, distance: float) -> void:
	var quality := clampi(int(Settings.value(&"quality")), 0, 3)
	if rig == null:
		if distance < SHOW_AT and _shown < MAX_SHOWN[quality]:
			_sit(vehicle)
	elif distance > SHOW_AT * 1.3:
		_hide()


func _sit(vehicle: Vehicle) -> void:
	rig = CharacterFactory.create(profile)
	_shown += 1
	vehicle.visual.add_child(rig)
	rig.transform = vehicle.seats.local_place(0)
	rig.set_locomotion(0.0, vehicle.seat_stance(0), 0.0)
	rig.set_detail(2)


func _hide() -> void:
	if rig != null:
		if is_instance_valid(rig):
			rig.queue_free()
		rig = null
		_shown -= 1


func release() -> void:
	_hide()


## Puts the person on the street as an Npc.
func step_out(vehicle: Vehicle, spot: Vector3) -> Npc:
	_hide()
	var yaw := vehicle.global_rotation.y + PI * 0.5
	var person: Npc = null
	if Game.population != null:
		person = Game.population.spawn_persistent(profile, spot, yaw)
	else:
		person = Npc.create(profile)
		vehicle.get_parent().add_child(person)
		person.global_position = spot
		person.rotation.y = yaw
	return person
