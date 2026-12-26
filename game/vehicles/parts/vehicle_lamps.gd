class_name VehicleLamps
extends RefCounted
## Lamp switches of one vehicle, sent to the shaders, plus one real light cone
## when the camera is close. The number of cones is limited fleet-wide.

const CONE_RANGE: Array[float] = [0.0, 34.0, 55.0, 80.0]
const MAX_CONES: Array[int] = [1, 3, 6, 10]
const BLINK_SECONDS: float = 0.38

static var _cones: int = 0

var vehicle: Vehicle
var headlights: bool = false
var hazard: bool = false
## -1 left, 0 off, 1 right.
var indicator: int = 0
var beacon: bool = false
var cabin: bool = false
var brake: float = 0.0
var reverse: bool = false
var broken: Vector4 = Vector4.ZERO

var _cone: SpotLight3D = null
var _blink: float = 0.0
var _lit: bool = true


func _init(owner: Vehicle) -> void:
	vehicle = owner


func tick(delta: float) -> void:
	var blinking := hazard or indicator != 0
	if blinking:
		_blink += delta
		if _blink > BLINK_SECONDS:
			_blink = 0.0
			_lit = not _lit
	else:
		_lit = true
		_blink = 0.0
	refresh()


func refresh() -> void:
	var low := 1.0 if headlights else 0.0
	var flash := 1.0 if _lit else 0.0
	var visual := vehicle.visual
	visual.set_value(
		&"lamps_a", Vector4(low, low, 1.0 if brake > 0.05 else 0.0, 1.0 if reverse else 0.0)
	)
	visual.set_value(
		&"lamps_b",
		Vector4(
			flash if hazard or indicator < 0 else 0.0,
			flash if hazard or indicator > 0 else 0.0,
			1.0 if beacon else 0.0,
			1.0 if cabin else 0.0
		)
	)


## Flashes all indicators once (unlocking).
func wink() -> void:
	hazard = true
	refresh()
	Sound.play_at(&"lock_beep", vehicle.global_position, -6.0)
	vehicle.get_tree().create_timer(0.5).timeout.connect(_end_wink)


func _end_wink() -> void:
	hazard = false
	if is_instance_valid(vehicle):
		refresh()


func break_lamp(corner: int) -> void:
	broken[corner] = 1.0
	vehicle.visual.set_value(&"broken", broken)
	_place_cone()


func mend() -> void:
	broken = Vector4.ZERO
	vehicle.visual.set_value(&"broken", broken)
	_place_cone()


## Adds or removes the light cone; called a few times per second.
func update_cone(distance: float) -> void:
	var quality := clampi(int(Settings.value(&"quality")), 0, 3)
	var both_gone := broken.x > 0.5 and broken.y > 0.5
	var wanted := headlights and not both_gone and distance < CONE_RANGE[quality]
	if vehicle.driven_by_player():
		wanted = headlights and not both_gone
	if wanted and _cone == null and (_cones < MAX_CONES[quality] or vehicle.driven_by_player()):
		_make_cone(quality)
	elif not wanted and _cone != null:
		drop_cone()


func _make_cone(quality: int) -> void:
	_cone = SpotLight3D.new()
	_cone.light_color = Color(1.0, 0.94, 0.84)
	_cone.light_energy = 5.0
	_cone.spot_range = 46.0
	_cone.spot_angle = 34.0
	_cone.spot_attenuation = 0.9
	_cone.spot_angle_attenuation = 1.3
	_cone.light_volumetric_fog_energy = 0.4
	_cone.distance_fade_enabled = true
	_cone.distance_fade_begin = 60.0
	_cone.distance_fade_length = 20.0
	_cone.shadow_enabled = quality >= 2 and vehicle.driven_by_player()
	vehicle.visual.add_child(_cone)
	_cones += 1
	_place_cone()


func _place_cone() -> void:
	if _cone == null:
		return
	var spots := vehicle.visual.model.spots("head")
	var size := vehicle.spec.size
	var at := Vector3(0.0, 0.7, -size.z * 0.5)
	if not spots.is_empty():
		at = Vector3(0.0, spots[0].y, spots[0].z)
		if spots.size() > 1 and broken.x > 0.5:
			at.x = maxf(spots[0].x, spots[1].x)
		elif spots.size() > 1 and broken.y > 0.5:
			at.x = minf(spots[0].x, spots[1].x)
	_cone.position = at + Vector3(0.0, 0.05, -0.12)
	_cone.rotation = Vector3(deg_to_rad(-4.5), 0.0, 0.0)


func drop_cone() -> void:
	if _cone != null:
		_cone.queue_free()
		_cone = null
		_cones -= 1
