class_name KeyItems
extends RefCounted
## Story objects Ravi carries. They have no price and no weight; the phone
## and the inventory screen list them with their notes.

const ITEMS: Dictionary = {
	&"lista":
	{
		"name": "Lista de nomes",
		"note": "Doze nomes na letra da Joana. Estava na caixa de ferramentas do pai."
	},
	&"foto_prado":
	{
		"name": "Foto do envelope",
		"note": "O perito Hélio Sampaio entrega um envelope ao Comandante Prado."
	},
	&"radio_livia":
	{"name": "Rádio da Lívia", "note": "Só pega um canal. Do outro lado, só uma pessoa."},
	&"fita":
	{
		"name": "Fita do Canal 16",
		"note": "02h52. A voz da Joana, doze minutos depois da hora oficial do naufrágio."
	},
	&"romaneio":
	{
		"name": "Romaneio de carga",
		"note": "O mesmo lote de aço embarcou em nove navios. Os nove afundaram."
	},
	&"recibos":
	{"name": "Recibos do Ferrugem", "note": "Ele comprou o aço que estava no fundo do mar."},
	&"depoimento":
	{"name": "Depoimento do perito", "note": "Onze páginas assinadas por Hélio Sampaio."},
	&"valvula":
	{"name": "Válvula OM-118", "note": "Feita para abrir sozinha, por dentro, na hora marcada."},
	&"caderno":
	{"name": "Caderno do pai", "note": "Dezenove válvulas, dezenove datas, a letra dele."},
	&"fotos_bunker":
	{"name": "Fotos do bunker", "note": "Trezentas toneladas de aço seco, com maresia nenhuma."},
	&"carta_mapa":
	{"name": "Pedaço de carta náutica", "note": "Papel antigo, traço do avô Monteiro."},
	&"retrato_tobias":
	{"name": "Retrato no farol", "note": "Um marinheiro jovem de braço dado com Celeste."},
}


static func name_of(id: StringName) -> String:
	return ITEMS[id]["name"] if ITEMS.has(id) else String(id)


static func note_of(id: StringName) -> String:
	return ITEMS[id]["note"] if ITEMS.has(id) else ""
