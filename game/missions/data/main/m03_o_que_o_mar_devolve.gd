extends RefCounted
## Act I, mission 3. Zeca saw the ship; Ravi dives to it.

const DATA: Dictionary = {
	"id": &"m03",
	"title": "O que o mar devolve",
	"kind": &"main",
	"act": 1,
	"summary": "Zeca Timão viu o Estrela de Ferro naquela noite. Ravi desce para olhar.",
	"requires": "done:m02",
	"start": {"at": "rest_cardume:0,3", "who": &"zeca"},
	"actors":
	[
		{"id": &"zeca", "cast": &"zeca", "at": "rest_cardume:1.2,3", "face": "rest_cardume:0,9"},
	],
	"steps":
	[
		{"type": &"talk", "with": &"zeca", "scene": "zeca", "auto": true},
		{
			"type": &"go_to",
			"to": "beach:-2420,2400",
			"text": "Vá até a praia em frente ao naufrágio",
			"radius": 9.0,
			"checkpoint": true
		},
		{
			"type": &"dive",
			"text": "Mergulhe e examine os destroços",
			"air": 70.0,
			"checkpoint": true,
			"points":
			[
				{
					"at": "deep:-2400,2400",
					"prop": &"scrap",
					"prompt": "Examinar a chapa do casco",
					"scene": "casco"
				},
				{
					"at": "deep:-2392,2408",
					"prop": &"lifebuoy",
					"prompt": "Examinar as boias",
					"scene": "boias"
				},
				{
					"at": "deep:-2408,2412",
					"prop": &"valve",
					"prompt": "Soltar a válvula",
					"scene": "valvula"
				},
			],
			"then": [{"give": &"valvula"}]
		},
		{
			"type": &"go_to",
			"to": "beach:-2420,2400",
			"text": "Volte para a areia",
			"radius": 9.0,
			"foot": true
		},
		{"type": &"talk", "scene": "areia", "mode": &"phone", "checkpoint": true},
	],
	"reward": {"cash": 600, "rep": {"vila_cardume": 10}},
}
const SCENES := """
# zeca
zeca: Hoje tem tainha, amanhã tem tainha, depois...
ravi: Dona Celeste mandou.
zeca: Ah. Então não tem tainha.
zeca: Eu vi teu navio, rapaz. Duas e quarenta da manhã, mar de azeite. Nem uma onda. E ele deitou,
  devagarinho, feito velho indo dormir.
ravi: Navio não deita sozinho.
zeca: Esse deitou. E antes de deitar, apagou as luzes. Uma por uma. Barco com pressa não apaga luz.
ravi: Onde?
zeca: Em frente à ponta do naufrágio. Um pedaço veio parar no raso. A Capitania pôs um aviso: perigo,
  não mergulhe.
ravi happy: E alguém obedeceu?
zeca: Todo mundo. Ninguém aqui é besta de achar coisa do Brandt.

# casco
ravi: A chapa está dobrada para fora. Quem bate em pedra dobra para dentro.

# boias
ravi: Os ganchos dos botes estão vazios. Soltos na mão, com calma. Alguém saiu deste navio andando.

# valvula
ravi: Válvula de fundo, OM-118. Aberta. Isso é a letra da oficina do meu pai.

# areia
ravi: Tainá. O navio não bateu. Abriram o fundo dele por dentro.
taina surprised: Repete isso num lugar sem sinal.
ravi: E os botes foram baixados. Os doze podem ter saído, Tainá.
taina: ...Ravi. Se saíram, por que ninguém ligou?
ravi: Porque quem abriu o fundo ainda manda na praia.
taina: Tem um professor na Serra Quieta que grava rádio a noite inteira. Diz que é por causa das
  estrelas. Vai lá.
"""
