class_name Cast
extends RefCounted
## Story characters: ids, names and what the island says about them. Missions,
## dialogue and phone messages refer to people only by id. The ten people of
## docs/GDD.md get their fixed face from CharacterFactory.named_profile; the
## supporting cast is described here and built from a seeded profile.

## Ids with a hand-made look in the Characters module.
const LEADS: Array[StringName] = [
	&"ravi",
	&"joana",
	&"taina",
	&"celeste",
	&"otavio",
	&"livia",
	&"zeca",
	&"anselmo",
	&"nadia",
	&"caetano",
]
const PEOPLE: Dictionary = {
	&"ravi": {"name": "Ravi", "full": "Ravi Monteiro", "about": "Mergulhador de resgate."},
	&"joana": {"name": "Joana", "full": "Joana Monteiro", "about": "Imediata do Estrela de Ferro."},
	&"taina": {"name": "Tainá", "full": "Tainá Rocha", "about": "Mecânica. Dona da Tainá Custom."},
	&"celeste": {"name": "Dona Celeste", "full": "Celeste Lobo", "about": "Voz do Morro do Farol."},
	&"otavio": {"name": "Otávio Brandt", "full": "Otávio Brandt", "about": "Dono do Grupo Brandt."},
	&"livia":
	{"name": "Lívia", "full": "Inspetora Lívia Sarmento", "about": "Guarda Civil de Ilhavera."},
	&"zeca": {"name": "Zeca Timão", "full": "José Timão", "about": "Pescador da Vila Cardume."},
	&"anselmo":
	{"name": "Anselmo", "full": "Professor Anselmo Quadros", "about": "Astrônomo da Serra Quieta."},
	&"nadia": {"name": "Nádia", "full": "Nádia Ferraz", "about": "Repórter do Diário da Ilha."},
	&"caetano": {"name": "Ferrugem", "full": "Caetano Ferrugem", "about": "Manda na enseada."},
	# --- supporting cast ---
	&"helio":
	{
		"name": "Hélio",
		"full": "Hélio Sampaio",
		"about": "Perito da Atlântida Seguros.",
		"body": &"male",
		"age": 0.55,
		"role": &"business"
	},
	&"prado":
	{
		"name": "Comandante Prado",
		"full": "Comandante Aurélio Prado",
		"about": "Chefe da Guarda Civil.",
		"body": &"male",
		"age": 0.7,
		"role": &"police"
	},
	&"salviano":
	{
		"name": "Salviano",
		"full": "Comandante Salviano Reis",
		"about": "Capitão do Estrela de Ferro.",
		"body": &"male",
		"age": 0.75,
		"role": &"worker"
	},
	&"tobias":
	{
		"name": "Tobias",
		"full": "Tobias Lobo",
		"about": "O eremita da Mata do Silêncio.",
		"body": &"male",
		"age": 0.9,
		"role": &"rural"
	},
	&"abelardo":
	{
		"name": "Seu Abelardo",
		"full": "Abelardo Monteiro",
		"about": "Pai de Ravi e Joana.",
		"body": &"male",
		"age": 0.85,
		"role": &"worker"
	},
	&"benedito":
	{
		"name": "Benedito",
		"full": "Benedito Amaro",
		"about": "Cozinheiro do Estrela de Ferro.",
		"body": &"male",
		"age": 0.6,
		"role": &"worker"
	},
	&"dalva":
	{
		"name": "Dalva",
		"full": "Dalva Pires",
		"about": "Maquinista do Estrela de Ferro.",
		"body": &"female",
		"age": 0.5,
		"role": &"worker"
	},
	&"neco":
	{
		"name": "Neco",
		"full": "Manoel Andrade",
		"about": "Moço de convés do Estrela de Ferro.",
		"body": &"male",
		"age": 0.15,
		"role": &"civilian"
	},
	&"iara":
	{
		"name": "Iara",
		"full": "Iara Coutinho",
		"about": "Salva-vidas da Praia Dourada.",
		"body": &"female",
		"age": 0.25,
		"role": &"beach"
	},
	&"marlene":
	{
		"name": "Doutora Marlene",
		"full": "Marlene Bastos",
		"about": "Veterinária de Santa Brisa.",
		"body": &"female",
		"age": 0.6,
		"role": &"rural"
	},
	&"marlucio":
	{
		"name": "Marlúcio",
		"full": "Marlúcio Dantas",
		"about": "Estivador e presidente do sindicato.",
		"body": &"male",
		"age": 0.45,
		"role": &"worker"
	},
	&"zulmira":
	{
		"name": "Zulmira",
		"full": "Zulmira Paz",
		"about": "Dona da Venda da Pedra.",
		"body": &"female",
		"age": 0.8,
		"role": &"rural"
	},
	&"rute":
	{
		"name": "Rute",
		"full": "Rute Valadares",
		"about": "Achados e perdidos do aeroporto.",
		"body": &"female",
		"age": 0.4,
		"role": &"business"
	},
	&"lindalva":
	{
		"name": "Lindalva",
		"full": "Lindalva Couto",
		"about": "Guarda-parque da Mata do Silêncio.",
		"body": &"female",
		"age": 0.45,
		"role": &"rural"
	},
	&"caique":
	{
		"name": "Caíque",
		"full": "Caíque Moura",
		"about": "Doutorando em oceanografia.",
		"body": &"male",
		"age": 0.2,
		"role": &"civilian"
	},
	&"odete":
	{
		"name": "Odete",
		"full": "Odete Vilanova",
		"about": "Viúva de armador, Alto Miramar.",
		"body": &"female",
		"age": 0.85,
		"role": &"business"
	},
	&"valdir":
	{
		"name": "Valdir",
		"full": "Valdir Peçanha",
		"about": "Técnico do Garça Real F. C.",
		"body": &"male",
		"age": 0.6,
		"role": &"civilian"
	},
	# --- voices ---
	&"central": {"name": "Central", "full": "Central da Guarda Civil", "about": "Rádio."},
	&"locutor": {"name": "Rádio Maresia", "full": "Rádio Maresia", "about": "Locutor da manhã."},
	&"capitania": {"name": "Capitania", "full": "Capitania dos Portos", "about": "Rádio."},
	&"guarda": {"name": "Guarda", "full": "Guarda Civil", "about": "Patrulha."},
	&"seguranca": {"name": "Segurança", "full": "Segurança Brandt", "about": "Grupo Brandt."},
	&"povo": {"name": "Morador", "full": "Morador", "about": "Gente da ilha."},
	&"povo2": {"name": "Moradora", "full": "Moradora", "about": "Gente da ilha."},
	&"narrador": {"name": "", "full": "", "about": ""},
}


static func has(id: StringName) -> bool:
	return PEOPLE.has(id)


## Name shown above a subtitle; unknown ids show as written.
static func display_name(id: StringName) -> String:
	return PEOPLE[id]["name"] if PEOPLE.has(id) else String(id).capitalize()


static func full_name(id: StringName) -> String:
	return PEOPLE[id]["full"] if PEOPLE.has(id) else String(id).capitalize()


## The same id always gives the same person.
static func profile(id: StringName) -> CharacterProfile:
	if id in LEADS or not PEOPLE.has(id):
		return CharacterFactory.named_profile(id)
	var random := RandomNumberGenerator.new()
	random.seed = hash(id)
	var person: Dictionary = PEOPLE[id]
	var result := CharacterFactory.random_profile(random, person.get("role", &"civilian"), 0.5)
	result.body = person.get("body", result.body)
	result.age = person.get("age", result.age)
	return result


## Anonymous adult of a role; `variant` makes the person repeatable.
static func extra(role: StringName, variant: int, wealth: float = 0.5) -> CharacterProfile:
	var random := RandomNumberGenerator.new()
	random.seed = hash([role, variant])
	return CharacterFactory.random_profile(random, role, wealth)
