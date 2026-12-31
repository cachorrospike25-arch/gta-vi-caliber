extends RefCounted
## Act I, mission 1. Teaches move, interact, phone, map and driving.

const DATA: Dictionary = {
	"id": &"m01",
	"title": "Ferrugem de casa",
	"kind": &"main",
	"act": 1,
	"mechanic": &"tutorial",
	"summary":
	"Oito anos depois, Ravi volta para a oficina da família. A irmã deixou uma lista de nomes.",
	"requires": "",
	"start": {"auto": true, "at": "home_workshop:0,2.5"},
	"police": false,
	"actors":
	[
		{"id": &"taina", "cast": &"taina", "at": "home_workshop:-2.2,4.5", "face": "home_workshop"},
		{
			"id": &"jabuti",
			"car": &"pickup",
			"at": "home_workshop:road",
			"color": "#B5532A",
			"tough": 4.0
		},
	],
	"steps":
	[
		{"type": &"do", "do": [{"hour": 8.0}, {"weather": &"clear"}], "wait": 0.4},
		{"type": &"talk", "with": &"taina", "scene": "chegada", "auto": true},
		{
			"type": &"go_to",
			"to": "home_workshop:2.6,1.8",
			"text": "Vá até a bancada ao lado da porta",
			"foot": true,
			"radius": 2.6
		},
		{
			"type": &"use",
			"at": "home_workshop:3.4,1.4",
			"prop": &"toolbox",
			"prompt": "Abrir a caixa de ferramentas",
			"text": "Abra a caixa de ferramentas do pai",
			"hold": 1.5,
			"then": [{"give": &"lista"}]
		},
		{"type": &"talk", "scene": "caixa"},
		{
			"type": &"press",
			"action": &"phone",
			"text": "Abra o celular e leia a última mensagem da Joana",
			"do": [{"phone": &"joana_ultima"}]
		},
		{
			"type": &"talk",
			"with": &"taina",
			"scene": "jabuti",
			"text": "Volte e fale com a Tainá",
			"checkpoint": true
		},
		{"type": &"press", "action": &"map", "text": "Abra o mapa e encontre o cais"},
		{
			"type": &"drive",
			"vehicle": &"jabuti",
			"to": "port_office:road",
			"text": "Dirija até a Capitania dos Portos",
			"board": "Entre na picape",
			"do": [{"ride": [&"taina", &"jabuti"]}],
			"say": "estrada"
		},
		{
			"type": &"go_to",
			"to": "1232,2092",
			"text": "Caminhe até a beira do cais",
			"foot": true,
			"radius": 5.0,
			"spawn":
			[
				{
					"id": &"vigia",
					"cast": &"seguranca",
					"role": &"business",
					"at": "1240,2098",
					"face": "1232,2060"
				}
			],
			"do": [{"out": &"taina"}, {"follow": &"taina"}]
		},
		{"type": &"talk", "with": &"vigia", "scene": "cais", "auto": true},
		{
			"type": &"drive",
			"vehicle": &"jabuti",
			"to": "custom_port:road",
			"text": "Leve a Tainá até a oficina dela",
			"board": "Volte para a picape",
			"checkpoint": true,
			"do": [{"ride": [&"taina", &"jabuti"]}]
		},
		{
			"type": &"talk",
			"with": &"taina",
			"scene": "despedida",
			"auto": true,
			"do": [{"out": &"taina"}]
		},
	],
	"reward": {"cash": 150, "rep": {"port": 4}, "vehicle": {"spec": &"pickup", "color": "#B5532A"}},
}
const SCENES := """
# chegada
@shot wide
taina happy: Oito anos. E você chega pela porta da frente, feito visita.
ravi: Perdi a chave.
taina: Perdeu nada. Tá no teu bolso, fazendo volume.
ravi sad: Achei que alguém ia abrir por dentro.
taina sad: Eu sei. Eu também passo aqui na frente e olho pra janela dela.
taina: O banco deu trinta dias. A Capitania deu os pêsames. O seguro pagou em nove dias, pro Brandt.
ravi angry: Nove dias. Tem inventário de padaria que demora mais.
taina: Vem. A Joana deixou a caixa vermelha do teu pai aí na bancada da porta. Ela nunca largava nada à toa.

# caixa
ravi: Chave inglesa. Alicate. Conta de luz de março.
ravi surprised: E doze nomes, na letra dela.
ravi: Benedito, Dalva, Neco... Nenhum telefone. Nenhum valor. Isso não é lista de devedor.
ravi: Joana, Joana. Custava escrever o assunto?

# jabuti
taina: E aí? Era testamento ou lista de compras?
ravi: Doze nomes. Conhece algum?
taina: Conheço um navio com doze a bordo.
ravi: ...
taina: Vem. Quero te mostrar o cais de onde ela saiu. Você dirige, que eu quero ver se desaprendeu.
ravi: Nisso aí?
taina angry: Respeita o Jabuti. Ele é feio, mas chega. Igual a certas pessoas.

# estrada
taina: Mão direita, Monteiro. Aqui a gente ainda respeita placa. Umas três.
ravi: Quem cuida do porto agora?
taina: Brandt. O porto, a siderúrgica, a seguradora. Se você espirrar em Ilhavera, o lenço é dele.
taina: E a Guarda Civil fecha os olhos com muita educação.

# cais
@shot wide
seguranca: Área privada, amigo.
ravi: É um cais.
seguranca: É um cais privado, amigo.
ravi: Minha irmã saiu daqui no Estrela de Ferro.
seguranca neutral: ...Meus sentimentos. O Grupo Brandt lamenta a perda da embarcação.
ravi angry: Da embarcação.
taina: Vamos, Ravi. Ele tem texto decorado, você não.
ravi: Só uma coisa. Quem fez a busca?
seguranca: Que busca?

# despedida
taina: "Que busca?" Ele nem piscou.
ravi: Ninguém desceu. Doze pessoas, e ninguém desceu pra olhar.
taina: Você desce pra viver. Eu troco embreagem. Junta as duas coisas e dá um plano ruim.
ravi happy: O Jabuti fica comigo?
taina happy: Fica. Se arranhar, eu percebo. Ele já tem trinta e um arranhões e eu conheço cada um.
taina: Passa aqui quando dormir um pouco. Tenho uma entrega que é a tua cara: pesada e malcriada.
"""
