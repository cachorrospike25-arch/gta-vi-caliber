extends RefCounted
## Nádia needs three pictures that nobody has to be ashamed of.

const DATA: Dictionary = {
	"id": &"s04",
	"title": "Cartão-postal",
	"kind": &"side",
	"summary": "O caderno de domingo precisa de três fotos sem polícia, sem Brandt e sem dedo.",
	"requires": "done:m05",
	"start": {"at": "newspaper:-4,3", "who": &"nadia"},
	"actors":
	[{"id": &"nadia", "cast": &"nadia", "at": "newspaper:-4.5,3", "face": "newspaper:0,9"}],
	"steps":
	[
		{"type": &"talk", "with": &"nadia", "scene": "domingo", "auto": true},
		{
			"type": &"photo",
			"text": "Fotografe o Farol Velho",
			"reach": 220.0,
			"subjects": [{"at": "lighthouse", "label": "Farol Velho", "lift": 9.0}],
			"checkpoint": true
		},
		{
			"type": &"photo",
			"text": "Fotografe a Arena Garça Real",
			"reach": 220.0,
			"subjects": [{"at": "stadium", "label": "Arena Garça Real", "lift": 8.0}],
			"checkpoint": true
		},
		{"type": &"talk", "scene": "capa", "mode": &"phone"},
	],
	"reward": {"cash": 650, "rep": {"midtown": 8}},
}
const SCENES := """
# domingo
nadia: Domingo ninguém quer ler sobre fraude. Domingo querem o farol.
ravi: Só o farol?
nadia: O farol e o estádio. Beleza e esperança. Horizonte reto, por favor.

# capa
nadia happy: O farol saiu na capa. O estádio saiu torto, mas ele é torto mesmo.
"""
