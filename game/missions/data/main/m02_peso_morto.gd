extends RefCounted
## Act I, mission 2. A fragile load across the city, and Dona Celeste.

const DATA: Dictionary = {
	"id": &"m02",
	"title": "Peso morto",
	"kind": &"main",
	"act": 1,
	"summary": "Um motor de barco para entregar no morro, e a primeira pessoa que conhece a lista.",
	"requires": "done:m01",
	"start": {"at": "custom_port:0,3", "who": &"taina"},
	"actors":
	[
		{"id": &"taina", "cast": &"taina", "at": "custom_port:-1.5,3", "face": "custom_port:0,9"},
		{
			"id": &"jabuti",
			"car": &"pickup",
			"at": "custom_port:road",
			"color": "#B5532A",
			"tough": 4.0
		},
		{
			"id": &"celeste",
			"cast": &"celeste",
			"at": "rest_seafood:1.5,3",
			"face": "rest_seafood:0,9"
		},
	],
	"steps":
	[
		{"type": &"talk", "with": &"taina", "scene": "entrega", "auto": true},
		{
			"type": &"collect",
			"text": "Leve as peças do motor para a picape",
			"prompt": "Pegar peça",
			"items":
			[
				{"at": "custom_port:3.5,3.5", "prop": &"engine_part", "name": "Cabeçote"},
				{"at": "custom_port:4.6,4.4", "prop": &"engine_part", "name": "Virabrequim"},
				{"at": "custom_port:-4.2,3.8", "prop": &"crate", "name": "Caixa de juntas"},
			]
		},
		{
			"type": &"deliver",
			"vehicle": &"jabuti",
			"to": "rest_seafood:road",
			"text": "Entregue o motor no restaurante da Dona Celeste",
			"board": "Entre na picape",
			"cargo": "Motor",
			"fragile": 0.8,
			"checkpoint": true,
			"say": "caminho"
		},
		{
			"type": &"talk",
			"with": &"celeste",
			"scene": "celeste",
			"text": "Fale com a Dona Celeste",
			"checkpoint": true
		},
		{
			"type": &"defeat",
			"text": "Ponha os cobradores para correr",
			"foes":
			[
				{"id": &"cobrador_a", "role": &"worker", "at": "rest_seafood:-4,8", "tough": 0.6},
				{"id": &"cobrador_b", "role": &"civilian", "at": "rest_seafood:4,9", "tough": 0.5},
			]
		},
		{
			"type": &"talk",
			"with": &"celeste",
			"scene": "depois",
			"text": "Volte até a Dona Celeste"
		},
	],
	"reward": {"cash": 450, "per_cargo": true, "rep": {"hill": 10}, "items": {&"bandage": 1}},
}
const SCENES := """
# entrega
taina: Dormiu?
ravi: Contei doze carneiros. Todos com nome.
taina: Então trabalha. Motor de popa do sobrinho da Dona Celeste, no pé do morro. Chega inteiro ou chega caro.
ravi: E por que eu?
taina happy: Porque ela conhece todo mundo que já embarcou nesta ilha. E porque eu não carrego peso com
  testemunha.

# caminho
taina: Devagar na lombada. Eu escuto daqui.
ravi: Isso é um rádio, Tainá, não é um estetoscópio.
taina: Pra quem sabe ouvir dá no mesmo.

# celeste
celeste: Monteiro. Você tem a testa do teu pai e a pressa da tua irmã.
ravi: Dona Celeste. Ela deixou uma lista. O Benedito está nela.
celeste sad: Benedito cozinhou dez anos aqui antes de cozinhar naquele navio. A mulher dele ainda põe
  dois pratos.
ravi: A senhora acha que ele morreu?
celeste: Acho que o mar devolve o que não quer. E não devolveu nem um sapato.
celeste angry: Agora faz cara de freguês. Aqueles dois ali vieram cobrar uma dívida que eu não fiz.

# depois
celeste happy: Teu pai batia de esquerda também.
ravi: Quem mandou?
celeste: Papel timbrado do Grupo Brandt. Querem o morro vazio até o fim do ano.
celeste: Procura o Zeca Timão, na Vila Cardume. Ele estava no mar naquela noite. Diz que fui eu, senão
  ele fala só de tainha.
"""
