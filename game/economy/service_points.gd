class_name ServicePoints
extends Node3D
## A counter at the door of every shop, home and bank near the player: the
## prompt, the opening hours and the lit mat on the pavement.

const REACH: float = 110.0
const CHECK_SECONDS: float = 1.0
const VERBS: Dictionary = {
	&"safehouse": "Entrar",
	&"garage": "Garagem",
	&"bank": "Banco",
	&"hospital": "Pronto-socorro",
	&"police": "Pátio da Guarda",
	&"fuel": "Abastecer",
	&"custom_shop": "Oficina",
}

## POI id -> Interactable
var _points: Dictionary = {}
var _wait: float = 0.0


func _process(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0 or Game.player == null:
		return
	_wait = CHECK_SECONDS
	var here := Game.player.global_position
	for poi in PoiCatalog.all():
		if not Shops.has_counter(poi["kind"]):
			continue
		var id: StringName = poi["id"]
		var is_near: bool = here.distance_to(poi["pos"]) < REACH
		if is_near and not _points.has(id):
			_points[id] = _make(poi)
		elif not is_near and _points.has(id):
			(_points[id] as Node).queue_free()
			_points.erase(id)
		if _points.has(id):
			(_points[id] as Interactable).prompt = _prompt(poi)


func _prompt(poi: Dictionary) -> String:
	if not PoiCatalog.is_open(poi["id"], Clock.hour()):
		return "%s: fechado (abre às %dh)" % [poi["name"], int(poi["hours"][0])]
	return "%s: %s" % [VERBS.get(poi["kind"], "Comprar"), poi["name"]]


func _make(poi: Dictionary) -> Interactable:
	var point := Interactable.create(_prompt(poi), 1.8)
	add_child(point)
	var at: Vector3 = poi["pos"] + poi["facing"] * 1.1
	point.global_position = at + Vector3.UP * 0.9
	point.interacted.connect(_open.bind(poi))
	var mat := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 0.75
	disc.bottom_radius = 0.75
	disc.height = 0.012
	disc.radial_segments = 32
	mat.mesh = disc
	var paint := StandardMaterial3D.new()
	paint.albedo_color = Color(0.9, 0.72, 0.3, 0.42)
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	paint.emission_enabled = true
	paint.emission = Color(0.9, 0.62, 0.2)
	paint.emission_energy_multiplier = 0.8
	mat.material_override = paint
	mat.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mat.position.y = -0.9 + 0.17
	point.add_child(mat)
	return point


func _open(_by: Node3D, poi: Dictionary) -> void:
	if not PoiCatalog.is_open(poi["id"], Clock.hour()):
		Events.notify.emit(_prompt(poi) + ".", &"warning")
		return
	Events.shop_requested.emit(poi["id"])
