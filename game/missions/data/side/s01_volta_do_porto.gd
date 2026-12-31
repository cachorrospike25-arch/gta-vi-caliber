extends RefCounted
## A street race around the port. Can be run again.

const DATA: Dictionary = {
	"id": &"s01",
	"title": "Volta do Porto",
	"kind": &"race",
	"summary": "Três pilotos, uma volta pelos galpões, nenhum juiz.",
	"requires": "done:m01",
	"repeat": true,
	"start": {"at": "fuel_center:0,6"},
	"actors":
	[
		{
			"id": &"bolido",
			"car": &"sport",
			"at": "fuel_center:road",
			"color": "#D9A72E",
			"tough": 2.0
		}
	],
	"steps":
	[
		{
			"type": &"drive",
			"vehicle": &"bolido",
			"to": "fuel_center:road",
			"text": "Entre no carro de corrida",
			"board": "Entre no carro de corrida",
			"radius": 30.0
		},
		{
			"type": &"race",
			"text": "Chegue entre os dois primeiros",
			"rank": 2,
			"gate_radius": 18.0,
			"gates":
			[
				"road:760,1010",
				"road:640,1280",
				"road:240,1290",
				"road:120,1010",
				"road:380,760",
				"road:630,900"
			],
			"rivals":
			[
				{"name": "Curió", "car": &"sport", "speed": 19.0, "color": "#3FA7A0"},
				{"name": "Dona Zefa", "car": &"sedan", "speed": 17.0, "color": "#B5532A"},
			]
		},
	],
	"reward": {"cash": 700},
}
const SCENES := """
# largada
locutor: Preparar.
"""
