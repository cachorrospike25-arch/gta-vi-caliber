class_name EnvironmentRig
extends Node3D
## STUB (owner: Environment). Sun, sky and fog driven by Clock and Weather.

var sun: DirectionalLight3D
var world_environment: WorldEnvironment


func _ready() -> void:
	Game.environment_rig = self
	sun = DirectionalLight3D.new()
	sun.shadow_enabled = true
	add_child(sun)
	world_environment = WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_SKY
	environment.sky = Sky.new()
	environment.sky.sky_material = ProceduralSkyMaterial.new()
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	world_environment.environment = environment
	add_child(world_environment)


func _process(_delta: float) -> void:
	var angle := (Clock.hour() - 6.0) / 24.0 * TAU
	sun.rotation = Vector3(-angle, deg_to_rad(30.0), 0.0)
	sun.light_energy = maxf(sin(angle), 0.0) * 1.2
