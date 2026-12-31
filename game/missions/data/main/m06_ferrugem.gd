extends RefCounted
## Act II, mission 3. The smuggler: ally or rival. Changes later missions.

const DATA: Dictionary = {
	"id": &"m06",
	"title": "Ferrugem",
	"kind": &"main",
	"act": 2,
	"summary":
	"Caetano Ferrugem comprou aço que estava no fundo do mar. Ele pode ajudar ou atrapalhar.",
	"requires": "done:m05",
	"start": {"at": "smugglers_cove:0,8", "who": &"caetano"},
	"actors":
	[
		{
			"id": &"caetano",
			"cast": &"caetano",
			"at": "smugglers_cove:1.5,8",
			"face": "smugglers_cove:0,16"
		},
		{
			"id": &"carga",
			"car": &"pickup",
			"at": "smugglers_cove:7,13",
			"color": "#E6CFA3",
			"tough": 3.0
		},
	],
	"steps":
	[
		{"type": &"talk", "with": &"caetano", "scene": "proposta", "auto": true},
		{
			"type": &"defeat",
			"if": "caetano=rival",
			"text": "Os homens do Ferrugem não gostaram da resposta",
			"checkpoint": true,
			"foes":
			[
				{"id": &"capanga_a", "role": &"worker", "at": "smugglers_cove:-5,12", "tough": 0.8},
				{"id": &"capanga_b", "role": &"worker", "at": "smugglers_cove:5,13", "tough": 0.8},
				{"id": &"capanga_c", "role": &"worker", "at": "smugglers_cove:0,17", "tough": 0.8},
			]
		},
		{
			"type": &"talk",
			"if": "caetano=rival",
			"with": &"caetano",
			"scene": "vencido",
			"text": "Fale com o Ferrugem"
		},
		{
			"type": &"deliver",
			"if": "caetano=aliado",
			"vehicle": &"carga",
			"to": "home_cardume:road",
			"text": "Leve a carga do Ferrugem até a Vila Cardume",
			"board": "Entre na picape do Ferrugem",
			"cargo": "Caixas",
			"fragile": 0.7,
			"limit": 420.0,
			"late": "O comprador cansou de esperar.",
			"checkpoint": true
		},
		{"type": &"talk", "if": "caetano=aliado", "scene": "entregue", "mode": &"phone"},
		{"type": &"do", "do": [{"give": &"recibos"}], "wait": 0.3},
	],
	"reward": {"cash": 1100, "rep": {"vila_cardume": 5}},
}
const SCENES := """
# proposta
caetano: O mergulhador. Soube que você anda desenterrando navio. Navio enterrado me rende, sabia?
ravi: Você comprou o aço do Estrela de Ferro.
caetano: Eu compro o que aparece. Aço que aparece duas vezes eu compro mais barato.
caetano: Tenho os recibos. Datas, placas, assinatura. Te dou. Em troca, você leva umas caixas para mim hoje.
- Uma viagem. Só uma. {caetano=aliado} -> sim
- Não carrego nada seu. Quero os recibos. {caetano=rival} -> nao
= sim
caetano happy: Gosto de gente que sabe contar até um. A picape está ali do lado. Não abre as caixas.
ravi: O que tem dentro?
caetano: Queijo. É sempre queijo.
-> fim
= nao
caetano angry: Olha em volta, Monteiro. Conta quantos somos.
ravi: Eu cresci no porto, Ferrugem. A gente conta depois.

# vencido
caetano pain: Tá, tá. Contou direito.
ravi: Os recibos.
caetano: Leva. Mas guarda bem esta cara, porque ela vai lembrar da tua.

# entregue
caetano happy: Chegou, e chegou inteiro. O envelope está no porta-luvas da picape. Eu disse que era sério.
ravi: E as caixas?
caetano: Queijo mesmo. Da serra. Você não faz ideia do imposto.
"""
