extends RefCounted
## Act II, mission 1. The observatory recorded the radio that night.

const DATA: Dictionary = {
	"id": &"m04",
	"title": "Canal 16",
	"kind": &"main",
	"act": 2,
	"summary": "O professor Anselmo guarda o rádio daquela noite. A Guarda também quer a fita.",
	"requires": "done:m03",
	"start": {"at": "observatory:0,4", "who": &"anselmo"},
	"actors":
	[
		{
			"id": &"anselmo",
			"cast": &"anselmo",
			"at": "observatory:1.5,4",
			"face": "observatory:0,12"
		},
		{"id": &"fuga", "car": &"suv", "at": "observatory:road", "color": "#2B3A46", "tough": 3.0},
	],
	"steps":
	[
		{"type": &"talk", "with": &"anselmo", "scene": "professor", "auto": true},
		{
			"type": &"custom",
			"hook": &"tune",
			"at": "observatory:-5,6",
			"prop": &"antenna",
			"prompt": "Girar a antena",
			"text": "Alinhe a antena com o porto",
			"target": 160.0,
			"width": 16.0
		},
		{"type": &"talk", "scene": "fita", "mode": &"radio"},
		{
			"type": &"talk",
			"with": &"anselmo",
			"scene": "aviso",
			"text": "Fale com o professor",
			"checkpoint": true,
			"do": [{"give": &"fita"}]
		},
		{
			"type": &"drive",
			"vehicle": &"fuga",
			"to": "road:-420,-1500",
			"text": "Desça a serra com a fita",
			"board": "Pegue o carro do professor",
			"stop": false,
			"radius": 20.0,
			"checkpoint": true
		},
		{
			"type": &"escape",
			"level": 2,
			"text": "Despiste a Guarda Civil",
			"to": "newspaper:road",
			"label": "Diário da Ilha",
			"after": "Leve a fita ao Diário da Ilha",
			"radius": 9.0
		},
		{"type": &"talk", "scene": "nadia", "mode": &"phone"},
	],
	"reward": {"cash": 800, "rep": {"midtown": 6}},
}
const SCENES := """
# professor
anselmo: Se veio pelo eclipse, foi terça.
ravi: Vim pelo Canal 16. Madrugada do dia nove.
anselmo surprised: Ah. Essa estrela.
anselmo: Eu escuto Júpiter, meu filho. Júpiter faz barulho de fritura. Naquela noite, no meio da
  fritura, tinha uma moça falando.
ravi: Que moça?
anselmo: Gire a antena e escute você. Eu já escutei vezes demais.

# fita
narrador: Duas horas e cinquenta e dois minutos.
joana: Aqui é a imediata Monteiro. Os doze estão nos botes. Repito, os doze nos botes. O comandante
  abriu as válvulas.
joana: Se alguém ouvir isto e trabalhar para o Brandt, faz de conta que não ouviu. Se não trabalha,
  procura meu irmão.

# aviso
ravi sad: A hora oficial do naufrágio é duas e quarenta.
anselmo: Doze minutos depois de morrer, sua irmã estava dando ordem. Achei muito saudável.
ravi: Quem mais sabe?
anselmo scared: Mandei uma carta à Guarda Civil. Hoje cedo responderam que vinham buscar a fita. E olhe
  só que pontuais.
anselmo: Leva o meu carro. Eu digo que era sobre Júpiter.

# nadia
nadia: Você é o que está estacionado torto na minha porta?
ravi: Sou o que tem uma fita.
nadia happy: Então pode ficar torto. Nádia Ferraz. Eu escrevi a nota do naufrágio. Três linhas. Cortaram duas.
nadia: O laudo saiu em nove dias. Perito bom leva nove só para achar a caneta. Me traz quem assinou.
"""
