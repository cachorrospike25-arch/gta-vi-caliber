extends Node
## Wanted state of the player (autoload `Police`). Crimes heard through
## Events add heat; heat gives stars. While officers see Ravi it is a
## pursuit; out of sight it is a search that ends after a while.
## PoliceDirector puts the officers on the street.

const MAX_LEVEL: int = 5
## Heat needed for each level.
const HEAT: Array[float] = [0.0, 2.0, 6.0, 13.0, 24.0, 40.0]
## By level: radius of the search and seconds out of sight to be forgotten.
const SEARCH_RADIUS: Array[float] = [0.0, 90.0, 140.0, 200.0, 270.0, 350.0]
const ESCAPE_SECONDS: Array[float] = [1.0, 14.0, 22.0, 32.0, 45.0, 60.0]
## Without a report for this long the pursuit turns into a search.
const LOST_SECONDS: float = 3.0
const WITNESS_RADIUS: float = 50.0
const JAIL_HOURS: float = 5.0

## 0..5 stars.
var level: int = 0
## &"none", &"pursuit", &"search"
var state: StringName = &"none"
## Missions can switch the police off.
var enabled: bool = true:
	set(value):
		enabled = value
		if not value:
			clear()
## Last place an officer saw the player.
var last_seen: Vector3 = Vector3.ZERO
var hidden_seconds: float = 0.0
var heat: float = 0.0
## True while the arrest scene runs.
var is_arresting: bool = false

var _since_seen: float = 0.0


func _ready() -> void:
	SaveSystem.register("police", self)
	Events.crime_committed.connect(_on_crime)
	Events.npc_downed.connect(_on_npc_downed)
	Events.player_respawned.connect(clear)


func _process(delta: float) -> void:
	if level > 0 and Game.is_playing():
		tick(delta)


## Lets the search run out. Hiding inside the circle takes twice as long.
func tick(delta: float) -> void:
	_since_seen += delta
	if _since_seen < LOST_SECONDS:
		hidden_seconds = 0.0
		return
	_set_state(&"search")
	var here := Game.player.global_position if Game.player != null else last_seen
	var is_outside := here.distance_to(last_seen) > SEARCH_RADIUS[level]
	hidden_seconds += delta * (1.0 if is_outside else 0.5)
	if hidden_seconds >= ESCAPE_SECONDS[level]:
		Events.notify.emit("A Guarda Civil perdeu você de vista.", &"success")
		clear()


## An officer sees the player.
func spotted(at: Vector3) -> void:
	last_seen = at
	_since_seen = 0.0
	hidden_seconds = 0.0
	if level > 0:
		_set_state(&"pursuit")


func set_level(new_level: int) -> void:
	var clamped := clampi(new_level, 0, MAX_LEVEL)
	heat = maxf(heat, HEAT[clamped]) if clamped > level else HEAT[clamped]
	if clamped == level:
		return
	level = clamped
	if level > 0 and Game.player != null:
		last_seen = Game.player.global_position
	_since_seen = 0.0
	hidden_seconds = 0.0
	Events.wanted_level_changed.emit(level)
	_set_state(&"none" if level == 0 else &"pursuit")


func add_heat(amount: float) -> void:
	heat = minf(heat + amount, HEAT[MAX_LEVEL])
	var reached := 0
	for i in HEAT.size():
		if heat >= HEAT[i]:
			reached = i
	if reached > level:
		set_level(reached)


func clear() -> void:
	set_level(0)
	heat = 0.0


## Where the Guard looks: {"center", "radius"}.
func search_area() -> Dictionary:
	return {"center": last_seen, "radius": SEARCH_RADIUS[level]}


## 0..1 while the player stays hidden.
func escape_progress() -> float:
	return clampf(hidden_seconds / ESCAPE_SECONDS[level], 0.0, 1.0) if level > 0 else 0.0


func _set_state(new_state: StringName) -> void:
	if state == new_state:
		return
	state = new_state
	Events.wanted_state_changed.emit(state)


func _on_crime(kind: StringName, at: Vector3, severity: int, offender: Node3D) -> void:
	if not enabled or not _is_player(offender) or is_arresting:
		return
	var is_known := (
		level > 0 or severity >= 4 or CombatNoise.has_witness(offender, at, WITNESS_RADIUS)
	)
	if not is_known:
		return
	Game.add_stat(&"crimes")
	# Bumping people and petty theft only add up; violence counts in full.
	var weight := 0.7 if kind in [&"collision", &"vandalism", &"theft"] else 1.0
	add_heat(severity * weight)
	if level > 0:
		spotted(at)


func _on_npc_downed(npc: Node3D, by: Node3D) -> void:
	if not enabled or not _is_player(by):
		return
	var person := npc as Npc
	var is_officer := person != null and person.profile.role == &"police"
	_on_crime(&"assault", npc.global_position, 6 if is_officer else 4, by)


func _is_player(offender: Node3D) -> bool:
	if offender == null or Game.player == null:
		return false
	return offender == Game.player or offender == Game.player.vehicle


## Fine, tow, a few hours lost, and out of the nearest station's door.
func arrest() -> void:
	if is_arresting or Game.player == null:
		return
	is_arresting = true
	var player := Game.player
	var caught_at := level
	player.set_control_enabled(false)
	var ui := InterfaceRoot.current()
	if ui != null:
		ui.show_banner("Detido", "A Guarda Civil levou Ravi para o posto", &"fail")
		await get_tree().create_timer(1.8, false).timeout
		await ui.fade_out(0.6)
	if not is_instance_valid(player) or Game.player != player:
		is_arresting = false
		return
	if player.vehicle != null:
		var car := player.vehicle
		player.leave_vehicle()
		Garage.impound(car)
	player.equipment.holster()
	clear()
	var station := PoiCatalog.nearest(&"police", player.global_position)
	var facing: Vector3 = station["facing"]
	player.held = true
	player.teleport(station["pos"] + facing * 2.4, PlayerMotion.yaw_of(facing))
	if Game.world != null:
		await Game.world.prepare_area(player.global_position)
	if not is_instance_valid(player):
		is_arresting = false
		return
	player.held = false
	player.snap_to_ground()
	var paid := Services.pay_fine(caught_at)
	Clock.advance(JAIL_HOURS * 60.0)
	Game.add_stat(&"arrests")
	player.set_control_enabled(true)
	is_arresting = false
	Events.notify.emit("Liberado: %s. Multa: $ %d." % [station["name"], paid], &"warning")
	if ui != null:
		await ui.fade_in(0.6)


func reset_state() -> void:
	is_arresting = false
	enabled = true
	clear()


## Heat is not kept between sessions.
func save_data() -> Dictionary:
	return {}


func load_data(_data: Dictionary) -> void:
	clear()
