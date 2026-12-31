class_name MissionFoe
extends RefCounted
## Opponent for a mission fight. Nobody is badly hurt: they close in, strike
## with a pause between blows, and give up when their nerve runs out.
## style &"brawl": fists. style &"stun": keeps distance, fires shock darts.

const REACH: float = 1.7
const STRIKE_SECONDS: float = 1.5
const STRIKE_DELAY: float = 0.35
const BLOW: float = 7.0
const DART: float = 5.0
const DART_RANGE: float = 22.0
## Share of health at which a foe surrenders.
const NERVE: float = 0.35
const SIGHT: float = 55.0

var person: MissionPerson
var style: StringName = &"brawl"

var _cooldown: float = 0.8
var _strike_in: float = -1.0
var _repath: float = 0.0
var _full_health: float = 100.0


func _init(owner: MissionPerson, fight_style: StringName) -> void:
	person = owner
	style = fight_style
	if person.is_live():
		_full_health = maxf(person.npc().health, 1.0)
	_cooldown = 0.4 + float(absi(hash(person.id)) % 10) * 0.12


func tick(delta: float) -> void:
	var npc := person.npc()
	if npc.health <= _full_health * NERVE:
		person.surrender()
		person.stage.actor_downed.emit(person)
		return
	_cooldown -= delta
	var hero := MissionHero.position()
	var gap := npc.global_position.distance_to(hero)
	if gap > SIGHT or MissionHero.is_down():
		return
	if _strike_in > 0.0:
		_strike_in -= delta
		if _strike_in <= 0.0 and gap < REACH + 0.6 and not MissionHero.is_driving():
			MissionHero.hurt(BLOW, &"melee", npc)
		return
	if style == &"stun" and gap < DART_RANGE:
		_shoot(npc, hero, delta)
	elif gap > REACH:
		_approach(npc, hero, delta)
	else:
		person.look_at_point(hero)
		if _cooldown <= 0.0:
			_cooldown = STRIKE_SECONDS
			_strike_in = STRIKE_DELAY
			NpcBridge.act(npc, &"punch")


func _approach(npc: Npc, hero: Vector3, delta: float) -> void:
	_repath -= delta
	if _repath <= 0.0:
		_repath = 0.4
		npc.go_to(hero, MissionPerson.RUN_SPEED)
	NpcBridge.move_stub(npc, hero, MissionPerson.RUN_SPEED * 0.8, delta)


func _shoot(npc: Npc, hero: Vector3, delta: float) -> void:
	var gap := npc.global_position.distance_to(hero)
	if gap < 7.0:
		var back := npc.global_position + (npc.global_position - hero).normalized() * 6.0
		_approach(npc, back, delta)
	person.look_at_point(hero)
	if _cooldown > 0.0:
		return
	_cooldown = 1.6
	var muzzle := npc.global_position + Vector3.UP * 1.4
	var aim := hero + Vector3.UP * 1.0 - muzzle
	var spread := 0.05 + MissionHero.speed() * 0.012
	aim = aim.normalized() + Vector3(randfn(0, spread), randfn(0, spread * 0.5), randfn(0, spread))
	NpcBridge.act(npc, &"fire")
	Hitscan.fire(npc, muzzle, aim, DART_RANGE + 8.0, DART)
