extends RefCounted
## Dona Celeste's lunch round. Can be run again.

const DATA: Dictionary = {
	"id": &"s03",
	"title": "Quentinha",
	"kind": &"job",
	"summary": "O almoço da Dona Celeste sai às onze e não espera ninguém.",
	"requires": "done:m02",
	"repeat": true,
	"start": {"at": "rest_seafood:0,4", "who": &"celeste"},
	"actors":
	[
		{
			"id": &"celeste",
			"cast": &"celeste",
			"at": "rest_seafood:1.5,3",
			"face": "rest_seafood:0,9"
		},
		{
			"id": &"furgao",
			"car": &"suv",
			"at": "rest_seafood:road",
			"color": "#F3EDE0",
			"tough": 2.0
		},
	],
	"steps":
	[
		{"type": &"talk", "with": &"celeste", "scene": "pedido", "auto": true},
		{
			"type": &"deliver",
			"vehicle": &"furgao",
			"to": "hospital_main:road",
			"text": "Leve o almoço ao Hospital Santa Aurélia",
			"board": "Entre no carro das entregas",
			"cargo": "Almoço",
			"fragile": 1.0,
			"limit": 330.0,
			"late": "Esfriou. Dona Celeste vai saber.",
			"checkpoint": true
		},
		{"type": &"talk", "scene": "entregue", "mode": &"phone"},
	],
	"reward": {"cash": 320, "per_cargo": true, "rep": {"hill": 3}},
}
const SCENES := """
# pedido
celeste: Quarenta marmitas para o hospital. Feijão embaixo, conversa em cima. Se virar, é você que
  explica à enfermagem.

# entregue
celeste happy: Ligaram para dizer que chegou quente. Milagre ou bom motorista, eu pago igual.
"""
