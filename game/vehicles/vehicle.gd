class_name Vehicle
extends VehicleBody3D
## Drivable vehicle (owner: Vehicles). Idle until a driver enters. The player
## drives with input; AI drives with set_controls(). Control math is delegated
## to VehicleMotion (pure, unit-tested). Groups "vehicles" and "damageable".

@export var max_engine_force: float = 2600.0
@export var max_brake: float = 55.0
@export var max_steer: float = 0.55
@export var top_speed: float = 38.0
## Speed (m/s) at which available steering lock is halved.
@export var steer_falloff_speed: float = 12.0
## How fast the wheels track the steering target (rad/s).
@export var steer_speed: float = 3.5
@export var max_health: float = 100.0
## Velocity change (m/s) in a single physics tick that starts counting as a
## crash — normal driving, braking, and landings stay below this.
@export var impact_threshold: float = 6.0
@export var impact_damage_scale: float = 4.0
## Engine output fraction left when barely alive (limp-home floor).
@export var limp_floor: float = 0.25

var health: float = 100.0
var spec: VehicleSpec = null
## Saved look and upgrades: {"color", "wheels", "suspension", "upgrades"...}
var customization: Dictionary = {}
## True once the player bought it (kept by the garage, not theft).
var player_owned: bool = false
var ai_controls: Vector4 = Vector4.ZERO

var _driver: Node3D = null
var _prev_velocity: Vector3 = Vector3.ZERO

@onready var _camera: Camera3D = $CameraPivot/SpringArm/Camera
@onready var _exit_point: Marker3D = $ExitPoint


func has_driver() -> bool:
	return _driver != null


func get_driver() -> Node3D:
	return _driver


func speed_kmh() -> float:
	return linear_velocity.length() * 3.6


## AI input: throttle/steer -1..1, brake/handbrake 0..1. Steer +1 is left.
func set_controls(throttle: float, steer: float, brake_amount: float, hand: float) -> void:
	ai_controls = Vector4(throttle, steer, brake_amount, hand)


func apply_damage(amount: float, _info: Dictionary = {}) -> void:
	health = VehicleDamage.health_after(health, amount)


func enter(driver: Node3D) -> void:
	_driver = driver
	_camera.current = true


## Releases the driver and returns a safe world position to step out at.
func exit() -> Vector3:
	_driver = null
	_camera.current = false
	return _exit_point.global_position


func _ready() -> void:
	health = max_health
	add_to_group("vehicles")
	add_to_group("damageable")


func _physics_process(delta: float) -> void:
	_track_impacts()
	if _driver == null:
		engine_force = 0.0
		brake = max_brake * 0.05
		steering = move_toward(steering, 0.0, steer_speed * delta)
		return

	var throttle := Input.get_axis("move_back", "move_forward")
	var steer_input := Input.get_axis("move_right", "move_left")
	var speed := linear_velocity.length()
	var force := VehicleMotion.engine_force(throttle, max_engine_force, speed, top_speed)
	engine_force = force * VehicleDamage.engine_multiplier(health, max_health, limp_floor)
	var target := VehicleMotion.steer_target(steer_input, speed, max_steer, steer_falloff_speed)
	steering = move_toward(steering, target, steer_speed * delta)
	brake = max_brake if Input.is_action_pressed("jump") else 0.0


func _track_impacts() -> void:
	var velocity_change := (linear_velocity - _prev_velocity).length()
	_prev_velocity = linear_velocity
	var damage := VehicleDamage.impact_damage(
		velocity_change, impact_threshold, impact_damage_scale
	)
	if damage > 0.0:
		health = VehicleDamage.health_after(health, damage)
