extends RefCounted
## Act II, mission 2. Follow the insurance expert, photograph the envelope.

const DATA: Dictionary = {
	"id": &"m05",
	"title": "Nove dias",
	"kind": &"main",
	"act": 2,
	"summary": "Hélio Sampaio assinou o laudo em nove dias. Alguém pagou a caneta.",
	"requires": "done:m04",
	"start": {"at": "newspaper:0,3", "who": &"nadia"},
	"actors":
	[
		{"id": &"nadia", "cast": &"nadia", "at": "newspaper:1.5,3", "face": "newspaper:0,9"},
	],
	"steps":
	[
		{
			"type": &"talk",
			"with": &"nadia",
			"scene": "pauta",
			"auto": true,
			"then": [{"item": &"camera"}]
		},
		{
			"type": &"go_to",
			"to": "rest_financial:0,9",
			"text": "Encontre Hélio Sampaio no Cristal Bistrô",
			"radius": 16.0,
			"foot": true,
			"checkpoint": true,
			"spawn":
			[
				{"id": &"helio", "cast": &"helio", "at": "119.5,834"},
				{"id": &"prado", "cast": &"prado", "at": "192,759.5", "face": "brandt_tower:0,12"},
			]
		},
		{
			"type": &"tail",
			"target": &"helio",
			"text": "Siga Hélio sem ser notado",
			"route": ["119.5,834", "119.5,777", "119.5,759.5", "137,759.5", "189,759.5"],
			"speed": 1.9,
			"min": 5.0,
			"max": 48.0,
			"checkpoint": true
		},
		{
			"type": &"photo",
			"text": "Fotografe o Comandante Prado com o perito",
			"subjects": [{"actor": &"prado", "label": "Comandante Prado"}],
			"reach": 60.0,
			"do": [{"act": [&"helio", &"talk"]}],
			"then": [{"give": &"foto_prado"}]
		},
		{"type": &"talk", "scene": "envelope", "mode": &"phone"},
		{
			"type": &"chase",
			"target": &"helio",
			"text": "Hélio viu você. Alcance-o",
			"route": ["160,759.5", "136.5,759.5", "136.5,777", "136.5,884"],
			"speed": 3.9,
			"checkpoint": true
		},
		{
			"type": &"talk",
			"with": &"helio",
			"scene": "perito",
			"auto": true,
			"then": [{"give": &"depoimento"}]
		},
	],
	"reward": {"cash": 900, "rep": {"financial": 6}},
}
const SCENES := """
# pauta
nadia: Hélio Sampaio almoça no Cristal todo dia, uma da tarde, sozinho. Homem que come sozinho em
  restaurante caro ou é viúvo ou é culpado.
ravi: Pode ser os dois.
nadia: Pega esta câmera. Quero o rosto dele e o rosto de quem encontrar com ele. No mesmo quadro, de
  preferência sem o teu dedo.

# envelope
ravi: Nádia, o perito acabou de entregar um envelope ao Prado.
nadia surprised: Prado. O Comandante da Guarda Civil Prado.
ravi: Tem outro?
nadia: Tomara que não. Ravi, ele está olhando pra você?
ravi: Agora está.

# perito
helio scared: Eu só assinei! Vieram onze páginas prontas, eu só assinei!
ravi: Quem escreveu?
helio: Não sei. Vem da siderúrgica. O laudo, o navio, o aço... é sempre o mesmo aço.
ravi: Como assim, o mesmo?
helio sad: Ele embarca, afunda, o seguro paga. Seis meses depois está no pátio outra vez, sequinho. Nove
  navios, moço. Eu assinei os nove.
ravi angry: Então assina mais um papel. Este é meu.
"""
