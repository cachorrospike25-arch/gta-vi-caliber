extends RefCounted
## Iara needs a second swimmer.

const DATA: Dictionary = {
	"id": &"s02",
	"title": "Bandeira vermelha",
	"kind": &"side",
	"summary": "Iara vigia a Praia Dourada sozinha, e hoje a corrente está puxando.",
	"requires": "done:m01",
	"start": {"at": "diner_beach:0,4", "who": &"iara"},
	"actors":
	[{"id": &"iara", "cast": &"iara", "at": "diner_beach:1.5,4", "face": "diner_beach:0,12"}],
	"steps":
	[
		{"type": &"talk", "with": &"iara", "scene": "socorro", "auto": true},
		{
			"type": &"custom",
			"hook": &"rescue",
			"text": "Nade até os banhistas e traga-os de volta",
			"who": [&"banhista_a", &"banhista_b"],
			"to": "beach:-300,2200",
			"strength": 170.0,
			"checkpoint": true,
			"spawn":
			[
				{"id": &"banhista_a", "role": &"beach", "at": "sea:-290,2345"},
				{"id": &"banhista_b", "role": &"beach", "at": "sea:-325,2352"},
			]
		},
		{"type": &"talk", "with": &"iara", "scene": "obrigada", "text": "Fale com a Iara"},
	],
	"reward": {"cash": 400, "rep": {"beachfront": 12}, "items": {&"water": 2}},
}
const SCENES := """
# socorro
iara: Você nada?
ravi: Trabalho com isso.
iara: Então trabalha. Dois banhistas depois da arrebentação, e eu só tenho um par de braços.

# obrigada
iara happy: Os dois respirando e os dois reclamando. Está ótimo.
ravi: Eles não agradeceram.
iara: Nunca agradecem. Toma, água por conta da prefeitura.
"""
