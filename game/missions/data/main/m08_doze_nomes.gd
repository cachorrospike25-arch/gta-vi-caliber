extends RefCounted
## Act IV. The crew, the mast, and what Ravi does with the truth.

const DATA: Dictionary = {
	"id": &"m08",
	"title": "Doze nomes",
	"kind": &"main",
	"act": 4,
	"summary": "Doze pessoas esperam na mata. Uma antena alcança a ilha inteira.",
	"requires": "done:m07",
	"start": {"at": "forest_cabin:0,5", "who": &"tobias"},
	"actors":
	[
		{
			"id": &"tobias",
			"cast": &"tobias",
			"at": "forest_cabin:1.6,5",
			"face": "forest_cabin:0,12"
		},
		{
			"id": &"benedito",
			"cast": &"benedito",
			"at": "forest_cabin:-3,3",
			"face": "forest_cabin:0,12"
		},
		{
			"id": &"dalva",
			"cast": &"dalva",
			"at": "forest_cabin:-4.4,4",
			"face": "forest_cabin:0,12"
		},
		{"id": &"neco", "cast": &"neco", "at": "forest_cabin:4,3", "face": "forest_cabin:0,12"},
		{"id": &"joana", "cast": &"joana", "at": "forest_cabin:0,2.4", "face": "forest_cabin:0,12"},
		{
			"id": &"jabuti",
			"car": &"pickup",
			"at": "forest_cabin:8,12",
			"color": "#B5532A",
			"tough": 4.0
		},
	],
	"steps":
	[
		{"type": &"talk", "with": &"joana", "scene": "joana", "text": "Fale com a Joana"},
		{
			"type": &"drive",
			"vehicle": &"jabuti",
			"to": "radio_mast:road",
			"text": "Leve a Joana até a Torre da Rádio Maresia",
			"board": "Entre na picape com a Joana",
			"checkpoint": true,
			"do": [{"ride": [&"joana", &"jabuti"]}],
			"say": "estrada",
			"radius": 10.0
		},
		{
			"type": &"defend",
			"center": "radio_mast:0,6",
			"radius": 30.0,
			"seconds": 75.0,
			"text": "Segure a torre enquanto a Joana transmite",
			"left": "Você deixou a Joana sozinha.",
			"checkpoint": true,
			"do": [{"out": &"joana"}, {"walk": [&"joana", ["radio_mast:0,3"], 2.4]}],
			"waves":
			[
				{
					"at": 4.0,
					"foes":
					[
						{"role": &"security", "at": "radio_mast:-14,16", "tough": 0.7},
						{"role": &"security", "at": "radio_mast:12,18", "tough": 0.7}
					]
				},
				{
					"at": 30.0,
					"foes":
					[
						{"role": &"security", "at": "radio_mast:-10,20", "tough": 0.8},
						{"role": &"worker", "at": "radio_mast:8,20", "tough": 0.8}
					]
				},
				{
					"at": 52.0,
					"if": "caetano=rival",
					"foes": [{"role": &"worker", "at": "radio_mast:0,22", "tough": 0.9}]
				},
			]
		},
		{
			"type": &"talk",
			"with": &"joana",
			"scene": "escolha",
			"text": "Fale com a Joana",
			"checkpoint": true
		},
		{
			"type": &"go_to",
			"to": "brandt_tower:0,8",
			"text": "Encontre Otávio Brandt na torre dele",
			"radius": 7.0,
			"foot": true,
			"checkpoint": true,
			"spawn":
			[
				{
					"id": &"otavio",
					"cast": &"otavio",
					"at": "brandt_tower:0,2",
					"face": "brandt_tower:0,12"
				},
				{
					"id": &"livia",
					"cast": &"livia",
					"at": "brandt_tower:3,2.6",
					"face": "brandt_tower:0,4",
					"if": "final=justica"
				},
				{
					"id": &"nadia",
					"cast": &"nadia",
					"at": "brandt_tower:-3,2.6",
					"face": "brandt_tower:0,4",
					"if": "final=verdade"
				},
			]
		},
		{"type": &"talk", "with": &"otavio", "scene": "otavio", "auto": true},
		{
			"type": &"go_to",
			"to": "home_workshop:0,3",
			"text": "Volte para casa",
			"radius": 5.0,
			"foot": true,
			"checkpoint": true,
			"spawn":
			[
				{
					"id": &"joana_casa",
					"cast": &"joana",
					"at": "home_workshop:-1.4,2.6",
					"face": "home_workshop:0,9"
				},
				{
					"id": &"taina",
					"cast": &"taina",
					"at": "home_workshop:2.2,2.8",
					"face": "home_workshop:0,9"
				},
			],
			"do": [{"drop": &"joana"}]
		},
		{"type": &"talk", "with": &"joana_casa", "scene": "casa", "auto": true},
	],
	"reward": {"cash": 5000, "rep": {"hill": 20, "port": 20, "vila_cardume": 10}},
}
const SCENES := """
# joana
@shot wide
joana happy: Você demorou.
ravi: ...
joana: Oito anos e três meses, para ser exata. Mas eu estou contando só os três meses.
ravi sad: Eu li teu nome numa lista de mortos, Joana.
joana: Eu sei. Fui eu que mandei imprimir a lista certa.
joana: O comandante Salviano recebeu para afundar o navio com a gente dentro. Na hora, só conseguiu
  fazer metade.
benedito: Eu desci com uma panela. Ninguém me perguntou por quê.
tobias: Comem bem, os seus mortos.
joana: Se a gente aparecer na delegacia, o Prado some com a gente. Mas se a ilha inteira escutar os doze
  nomes ao mesmo tempo, não tem onde sumir.
ravi: A torre da rádio.
joana happy: Você dirige. Eu leio.

# estrada
joana: Este carro ainda é o Jabuti?
ravi: Trinta e um arranhões.
joana: Trinta e dois. Um é meu e a Tainá não sabe.

# escolha
narrador: Em Ilhavera, nas cozinhas, nos táxis e no pátio da siderúrgica, doze pessoas disseram o
  próprio nome.
joana: Pronto. Estamos vivos por escrito.
ravi: Falta o Brandt.
joana: Falta. Temos o romaneio, a fita, a válvula. Dá para entregar à Lívia, tudo carimbado. Vai
  demorar. Vai ter advogado.
joana: Ou dá para entregar à Nádia, e amanhã está na porta de cada casa. Sem carimbo nenhum.
- Entregar as provas à Lívia. {final=justica} -> lei
- Entregar as provas à Nádia. {final=verdade} -> jornal
= lei
joana: Devagar e direito. O pai ia gostar.
-> fim
= jornal
joana: Rápido e torto. Eu ia gostar.

# otavio
otavio: Senhor Monteiro. Eu pagaria bem por um mergulhador com a sua persistência.
ravi: O senhor pagou bem por um navio com doze pessoas.
otavio: Eu paguei por aço. Pessoas, a companhia lamenta.
[final=justica] livia: Otávio Brandt, o senhor vem comigo. O Comandante Prado já está esperando. Do lado
  de dentro.
[final=justica] otavio angry: A senhora sabe quem construiu esta cidade?
[final=justica] livia: Sei. Tenho os nove boletins.
[final=verdade] nadia: Bom dia, doutor. Primeira página, oito colunas. Quer comentar ou prefere ler?
[final=verdade] otavio angry: Isso não vale nada num tribunal.
[final=verdade] nadia happy: Não é para o tribunal. É para o pessoal que está subindo a rua.
ravi: O mar devolveu, seu Otávio. Só faltava alguém descer para buscar.

# casa
taina happy: Olha ela. Morta e com fome.
joana: Trinta e dois arranhões, Tainá.
taina surprised: Trinta e... foi VOCÊ?
ravi happy: Eu devia ter ficado no mar.
joana: Fica aqui. A porta estava aberta esse tempo todo, seu teimoso.
ravi: Eu sei. Eu tinha a chave.
"""
