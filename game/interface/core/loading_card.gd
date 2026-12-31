class_name LoadingCard
extends Control
## Covers the screen while the island streams in: progress and a tip.

const TIPS: PackedStringArray = [
	"Portas com um círculo dourado na calçada são lojas, casas e bancos.",
	"Segure o botão direito no mapa para marcar um destino; o GPS traça a rota.",
	"A Guarda Civil procura no último lugar em que viu você. Saia do círculo e espere.",
	"Carros trancados pedem uma gazua ou um motorista distraído.",
	"Um veículo roubado também pode ser guardado na garagem da oficina.",
	"À noite, parte do comércio fecha. Postos e lojas de conveniência não.",
	"Mergulhar gasta fôlego. O cinto de mergulho rende minutos.",
	"Dormir em casa recupera a saúde e salva o jogo.",
	"Pancadas fortes entortam a lataria e desalinham as rodas.",
	"O dinheiro no banco também paga as contas quando falta no bolso.",
]

var _bar: ProgressBar
var _tip: Label
var _tween: Tween


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	hide()


func _ready() -> void:
	var paper := ColorRect.new()
	paper.color = UiPalette.STEEL_900
	add_child(UiKit.full_rect(paper))
	var frame := ChartFrame.new()
	add_child(UiKit.full_rect(frame))
	_bar = ProgressBar.new()
	_bar.max_value = 1.0
	_bar.custom_minimum_size = Vector2(0, 10)
	_bar.show_percentage = false
	_tip = UiKit.text("", &"Body")
	var column := UiKit.vbox(
		18, [UiKit.spacer(), UiKit.label("Rumo a Ilhavera", &"Title"), _tip, _bar]
	)
	add_child(UiKit.full_rect(UiKit.padded(column, 120, 96)))


func begin() -> void:
	_tip.text = TIPS[randi() % TIPS.size()]
	_bar.value = 0.0
	if _tween != null:
		_tween.kill()
	modulate.a = 1.0
	show()


func advance(progress: float, hint: String) -> void:
	_bar.value = progress
	if hint != "":
		_tip.text = hint


func finish() -> void:
	_bar.value = 1.0
	_tween = create_tween()
	_tween.tween_property(self, "modulate:a", 0.0, 0.5)
	_tween.tween_callback(hide)
