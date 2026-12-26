class_name EquipmentController
extends Node3D
## The player's hands: which item is out, swapping, aiming, using quick
## items, and everything the HUD and the camera want to know about it. The
## actual behaviour of each kind of item is a HandBehaviour.

signal crosshair_changed(kind: StringName, spread: float)
## kind: &"hit", &"critical", &"down", &"vehicle"
signal hit_marker(kind: StringName)
## The wheel or a key points at this item; it comes out a moment later.
signal selection_changed(id: StringName)

const LOWER_SECONDS: float = 0.14
const RAISE_SECONDS: float = 0.26
const CYCLE_SETTLE: float = 0.2
const STOWED_STATES: Array[StringName] = [&"swim", &"vehicle", &"ladder", &"glide", &"downed"]
const TARGET_RANGE: float = 120.0

var player: Player
var current: StringName = &""
var crosshair: StringName = &"none"
var spread: float = 0.0
## The hands are needed elsewhere (water, seat, ladder); the item is away.
var stowed: bool = false
## Living thing or vehicle under the middle of the screen.
var target: Node3D = null
var clip: int:
	get:
		return Inventory.clip_of(current)
var reserve: int:
	get:
		return Inventory.reserve_of(current)
var assist: AimAssist
var flashlight: Flashlight
## The same item as seen in first person.
var view: ViewModel

var _behaviour: HandBehaviour
var _melee: MeleeBehaviour
var _ranged: RangedBehaviour
var _throw: ThrowBehaviour
var _lens: LensBehaviour
var _shove: MeleeBehaviour
var _holder: HeldItem = null
var _next: StringName = &""
var _swap_left: float = 0.0
var _selected: StringName = &""
var _select_left: float = 0.0
var _using: ItemDef = null
var _use_left: float = 0.0
var _use_total: float = 1.0
var _scan: int = 0


func setup(owner_player: Player) -> void:
	player = owner_player
	_melee = MeleeBehaviour.new(self)
	_ranged = RangedBehaviour.new(self)
	_throw = ThrowBehaviour.new(self)
	_lens = LensBehaviour.new(self)
	_shove = MeleeBehaviour.new(self)
	_shove.data = MeleeBehaviour.BUTT
	assist = AimAssist.new(player)
	flashlight = Flashlight.new()
	flashlight.setup(player)
	add_child(flashlight)
	view = ViewModel.new()
	view.setup(player)
	_behaviour = _melee
	_melee.take(null)
	Events.equipped_changed.connect(_on_equipped_changed)
	Events.inventory_changed.connect(_on_inventory_changed)
	_on_inventory_changed()
	if Inventory.equipped != &"":
		_on_equipped_changed(Inventory.equipped)


func tick(delta: float) -> void:
	var allowed := _is_allowed()
	_set_stowed(player.state_id() in STOWED_STATES)
	_tick_swap(delta)
	_tick_selection(delta, allowed)
	_tick_use(delta)
	assist.tick(delta)
	if allowed and _swap_left <= 0.0 and _using == null:
		if player.input.melee_pressed and _behaviour != _melee and not _shove.is_busy():
			_behaviour.interrupt()
			_shove.data = MeleeBehaviour.BUTT
			_shove.strike(&"light")
		if not _shove.is_busy():
			_behaviour.tick(delta)
	_shove.advance(delta)
	_pose()
	_describe()


func _is_allowed() -> bool:
	return player.state.allows_equipment() and player.is_control_enabled()


# --- swapping ----------------------------------------------------------------


func _on_equipped_changed(id: StringName) -> void:
	_selected = id
	if id == current and _swap_left <= 0.0:
		return
	_behaviour.put_away()
	_next = id
	_swap_left = LOWER_SECONDS + RAISE_SECONDS
	if _holder == null:
		_swap_left = RAISE_SECONDS
		_change_model()


func _tick_swap(delta: float) -> void:
	if _swap_left <= 0.0:
		return
	var before := _swap_left
	_swap_left -= delta
	if before > RAISE_SECONDS and _swap_left <= RAISE_SECONDS:
		_change_model()
	if is_instance_valid(_holder):
		var ready := (_swap_left - RAISE_SECONDS) / LOWER_SECONDS
		if _swap_left <= RAISE_SECONDS:
			ready = 1.0 - maxf(_swap_left, 0.0) / RAISE_SECONDS
		_holder.pose(ready)
		view.pose(ready)


func _change_model() -> void:
	current = _next
	var item := ItemDb.get_item(current)
	_behaviour = _behaviour_for(item)
	_behaviour.take(item)
	if is_instance_valid(_holder):
		player.visual.hold(null)
		_holder.queue_free()
	_holder = null
	view.show_item(item)
	if item == null:
		return
	_holder = HeldItem.new(item)
	_holder.pose(0.0)
	view.pose(0.0)
	if not stowed:
		player.visual.hold(_holder)
	player.visual.play(&"equip")
	Sound.play_at(&"equip", player.global_position, -6.0)


func _behaviour_for(item: ItemDef) -> HandBehaviour:
	if item == null:
		return _melee
	if item.category == &"tool":
		return _lens
	match item.data.get("class", &"melee"):
		&"melee":
			return _melee
		&"throw":
			return _throw
	return _ranged


## Water, seats and ladders need both hands: the item goes away and comes
## back by itself afterwards.
func _set_stowed(wanted: bool) -> void:
	if wanted == stowed:
		return
	stowed = wanted
	player.input.release_latches()
	if _holder == null:
		return
	_behaviour.interrupt()
	player.visual.hold(null if wanted else _holder)


## Drops whatever the hands were doing.
func interrupt() -> void:
	if _behaviour == null:
		return
	_behaviour.interrupt()
	_shove.interrupt()
	_cancel_use()


func holster() -> void:
	interrupt()
	_set_stowed(true)


# --- selection ---------------------------------------------------------------


func _tick_selection(delta: float, allowed: bool) -> void:
	var input := player.input
	if input.slot >= 0:
		_use_slot(Inventory.quick_slots[input.slot], allowed)
	if input.quick_item_pressed:
		start_use(Inventory.current_quick_item())
	if input.cycle != 0 and allowed and not _behaviour.uses_lens():
		var order := InventoryRules.cycle_order(Inventory.quick_slots, Inventory.items)
		_selected = InventoryRules.step_cycle(order, _selected, input.cycle)
		_select_left = CYCLE_SETTLE
		selection_changed.emit(_selected)
		Sound.play(&"ui_move", -12.0)
	if _select_left > 0.0:
		_select_left -= delta
		if _select_left <= 0.0 and _selected != Inventory.equipped:
			Inventory.equip(_selected)


func _use_slot(id: StringName, allowed: bool) -> void:
	var item := ItemDb.get_item(id)
	if item == null or not Inventory.has(id):
		return
	if InventoryRules.is_hand_item(item):
		if allowed:
			var again := Inventory.equipped == id
			Inventory.equip(&"" if again else id)
			selection_changed.emit(&"" if again else id)
	elif item.category == &"consumable":
		start_use(id)
	else:
		Inventory.use(id)


# --- quick use ---------------------------------------------------------------


## Eating, bandaging and putting on a vest take a moment.
func start_use(id: StringName) -> void:
	var item := ItemDb.get_item(id)
	if item == null or _using != null or player.is_down():
		return
	var refusal := ItemUse.why_not(item, player)
	if refusal != "":
		Events.notify.emit(refusal, &"info")
		return
	_behaviour.interrupt()
	_using = item
	_use_total = _seconds_to_use(item)
	_use_left = _use_total
	player.visual.play(item.data.get("action", &"interact"))


static func _seconds_to_use(item: ItemDef) -> float:
	if item.data.has("armor"):
		return 1.8
	if float(item.data.get("heal", 0.0)) >= 100.0:
		return 2.2
	return 1.0


func _tick_use(delta: float) -> void:
	if _using == null:
		return
	_use_left -= delta
	player.action_progress = clampf(1.0 - _use_left / _use_total, 0.0, 1.0)
	if _use_left > 0.0:
		return
	var item := _using
	_cancel_use()
	if Inventory.has(item.id):
		ItemUse.consume(item, player)


func _cancel_use() -> void:
	if _using != null:
		_using = null
		player.action_progress = 0.0


func toggle_flashlight() -> void:
	flashlight.toggle()


# --- aiming and hits ---------------------------------------------------------


## Shots leave from the shoulder: inside the body, so a wall right at the
## muzzle cannot be shot through.
func shot_origin() -> Vector3:
	var side := player.camera.view_basis().x * 0.18 * player.camera.shoulder
	return player.eye_position() + Vector3.DOWN * 0.14 + side


func muzzle_position() -> Vector3:
	if view.is_showing():
		return view.muzzle_position()
	if is_instance_valid(_holder) and _holder.is_inside_tree():
		var muzzle := _holder.muzzle_position()
		if muzzle.distance_to(player.eye_position()) < 2.2:
			return muzzle
	return shot_origin() - player.camera.view_basis().z * 0.6


func aimed_point(reach: float) -> Vector3:
	return player.camera.aim_point(reach)["position"]


## Called by behaviours with a Hitscan-style result.
func report_hit(hit: Dictionary) -> void:
	var body := hit.get("collider") as Node3D
	if body == null or not body.is_in_group("damageable"):
		return
	var kind := &"hit"
	if body is Vehicle:
		kind = &"vehicle"
	elif &"health" in body and float(body.get("health")) <= 0.0:
		kind = &"down"
	elif hit.get("critical", false):
		kind = &"critical"
	hit_marker.emit(kind)
	Game.add_stat(&"shots_hit")


## Guarding takes the edge off a blow before armour and health do.
func reduce_damage(amount: float, info: Dictionary) -> float:
	if _behaviour is MeleeBehaviour:
		return (_behaviour as MeleeBehaviour).guard(amount, info)
	return amount


# --- questions ---------------------------------------------------------------


func is_aiming() -> bool:
	if not _is_allowed() or not player.input.aim or _behaviour == _melee:
		return false
	return _swap_left <= 0.0 and _using == null


func is_fighting() -> bool:
	return _behaviour == _melee and _melee.fighting_left > 0.0


func is_guarding() -> bool:
	return _behaviour == _melee and _melee.is_guarding()


func wants_strafe() -> bool:
	return _is_allowed() and _using == null and _behaviour.wants_strafe()


## Progress 0..1 of the strike under way, -1 when there is none.
func swing() -> float:
	return maxf(_melee.swing(), _shove.swing())


func is_busy() -> bool:
	return _behaviour.is_busy() or _shove.is_busy() or _using != null


func is_reloading() -> bool:
	return _ranged.reload_left > 0.0


func reload_ratio() -> float:
	return _ranged.reload_ratio() if _behaviour == _ranged else 1.0


func zoom() -> float:
	return _behaviour.zoom() if is_aiming() else 1.0


func uses_lens() -> bool:
	return _behaviour.uses_lens()


func speed_scale() -> float:
	var scale := 0.55 if _using != null else 1.0
	if _behaviour == _melee:
		scale *= _melee.speed_scale()
	return scale


func spread_pixels() -> float:
	var height := float(get_viewport().get_visible_rect().size.y)
	return CameraFeel.cone_pixels(spread, player.camera.current_fov(), height)


func aim_friction() -> float:
	return assist.friction() if is_aiming() else 1.0


func aim_pull(delta: float) -> Vector2:
	return assist.pull(delta) if is_aiming() else Vector2.ZERO


# --- presentation ------------------------------------------------------------


func _pose() -> void:
	var weight := _behaviour.aim_weight() if _is_allowed() else 0.0
	player.visual.aim(weight, player.camera.pitch, _behaviour.grip())


func _describe() -> void:
	var kind := _behaviour.crosshair() if _is_allowed() and _using == null else &"none"
	var cone := _behaviour.spread() if kind != &"none" else 0.0
	if kind != crosshair or absf(cone - spread) > 0.02:
		crosshair = kind
		spread = cone
		crosshair_changed.emit(kind, cone)
	_scan += 1
	if _scan % 4 == 0:
		_find_target(kind)


func _find_target(kind: StringName) -> void:
	target = null
	if kind == &"none":
		return
	var seen: Object = player.camera.aim_point(TARGET_RANGE)["collider"]
	if seen is Node3D and (seen as Node3D).is_in_group("damageable"):
		target = seen


func _on_inventory_changed() -> void:
	var capacity := PlayerTuning.BREATH_SECONDS
	if Inventory.has(&"dive_kit"):
		capacity = ItemDb.get_item(&"dive_kit").data["breath"]
	if not is_equal_approx(capacity, player.vitals.breath_capacity):
		player.vitals.set_breath_capacity(capacity)
	if flashlight.is_on() and not Inventory.has(&"flashlight"):
		flashlight.toggle()


func _exit_tree() -> void:
	if is_instance_valid(_holder) and not _holder.is_inside_tree():
		_holder.queue_free()
