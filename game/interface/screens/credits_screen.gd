class_name CreditsScreen
extends UiScreen
## Who and what made the game possible.

const LINES: Array = [
	["Maré de Ferro", "Um jogo original de mundo aberto em Ilhavera."],
	["Motor", "Godot Engine, licença MIT, godotengine.org"],
	["Física", "Jolt Physics, licença MIT"],
	["Letras", "Fontes livres sob a SIL Open Font License; lista em docs/ASSETS.md"],
	["Modelos, texturas, sons e música", "Gerados por ferramentas próprias, na pasta tools."],
	["Corpos", "Partem da malha do MakeHuman, em domínio público (CC0)."],
	["Paredes", "Três texturas partem de fotos em domínio público (CC0) da ambientCG."],
	[
		"Ficção",
		"Lugares, marcas, pessoas e fatos são inventados. Qualquer semelhança é coincidência."
	],
]


func build() -> void:
	var body := make_page("Créditos", "Ficha técnica")
	for line: Array in LINES:
		body.add_child(UiKit.label(line[0], &"Subheading"))
		body.add_child(UiKit.text(line[1], &"Body"))
		body.add_child(UiKit.spacer(0.0, 12.0))


func hints() -> Array:
	return [[&"ui_cancel", "Voltar"]]
