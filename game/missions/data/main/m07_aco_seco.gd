extends RefCounted
## Act III, mission 1. Into the steelworks at night, out with the manifest.

const DATA: Dictionary = {
	"id": &"m07",
	"title": "Aço seco",
	"kind": &"main",
	"act": 3,
	"summary": "O romaneio prova que o mesmo aço afundou nove vezes. Ele está na siderúrgica.",
	"requires": "done:m06",
	"start": {"at": "bar_port:0,3", "who": &"livia"},
	"actors":
	[
		{"id": &"livia", "cast": &"livia", "at": "bar_port:1.5,3", "face": "bar_port:0,9"},
	],
	"steps":
	[
		{
			"type": &"talk",
			"with": &"livia",
			"scene": "livia",
			"auto": true,
			"then": [{"give": &"radio_livia"}]
		},
		{
			"type": &"go_to",
			"to": "steelworks:road",
			"text": "Vá até a Siderúrgica Brandt",
			"radius": 14.0,
			"checkpoint": true,
			"then": [{"hour": 22.0}]
		},
		{
			"type": &"infiltrate",
			"to": "steelworks:9,4",
			"prompt": "Pegar o romaneio",
			"prop": &"papers",
			"text": "Entre sem ser visto e pegue o romaneio",
			"alarm": &"fight",
			"reach": 15.0,
			"checkpoint": true,
			"guards":
			[
				{
					"id": &"ronda_a",
					"cast": &"seguranca",
					"role": &"security",
					"path": ["steelworks:-10,7", "steelworks:3,7"]
				},
				{
					"id": &"ronda_b",
					"role": &"security",
					"path": ["steelworks:20,6", "steelworks:20,14"]
				},
			],
			"then": [{"give": &"romaneio"}]
		},
		{
			"type": &"escape",
			"level": 3,
			"text": "Prado mandou a Guarda atrás de você. Suma",
			"to": "bar_port:road",
			"label": "Bar Âncora Torta",
			"after": "Encontre a Lívia no bar",
			"radius": 9.0,
			"checkpoint": true
		},
		{"type": &"talk", "with": &"livia", "scene": "conta", "text": "Mostre o romaneio à Lívia"},
	],
	"reward": {"cash": 1400, "rep": {"port": 10}},
}
const SCENES := """
# livia
livia: Senta. Não olha para a minha insígnia, ela está de folga.
ravi: A inspetora que me multou na segunda?
livia: Você mereceu. Isto é outra coisa.
livia: Li o depoimento do Hélio. É bonito e não serve. Ele diz, Brandt desdiz. Papel de carga ninguém desdiz.
ravi: Onde fica?
livia: Guarita da siderúrgica, à esquerda do portão. Eu não posso entrar sem o Prado saber. Você pode
  entrar sem o Prado saber por uns dez minutos.
livia: Leva este rádio. Só pega um canal. Do outro lado só tem eu.

# conta
livia: Lote quarenta e quatro. Lote quarenta e quatro. Lote quarenta e quatro. Nove embarques, o mesmo lote.
ravi: E o navio paga cada viagem.
livia sad: Minha assinatura está em três destes boletins. Eu carimbei sem ler.
ravi: Agora leu.
livia: Agora li. Ravi, quem abriu as válvulas não foi um estranho. A tripulação sabia. Por isso eles não
  telefonam. Têm medo de que quem atenda seja o Prado.
ravi: Então sabem se esconder. E a Joana só se esconderia onde ninguém paga para entrar.
livia: A Mata do Silêncio.
"""
