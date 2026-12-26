#!/usr/bin/env python3
"""Draws the lettering atlas for shop, building and street signs.

Usage: python3 tools/world/make_signs.py
Writes game/world/assets/textures/signs.png (R text, G trim) and the lookup
table game/world/materials/sign_table.gd. All names are invented.
Fonts (rendered only, not shipped): Inter Display and Carlito (OFL),
Caladea (Apache 2.0), Bitstream Charter and DejaVu (free licences).
"""

from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "game/world/assets/textures/signs.png"
TABLE = ROOT / "game/world/materials/sign_table.gd"
WIDTH, HEIGHT, ROW, SCALE = 2048, 2048, 46, 4

INTER = "/usr/share/fonts/opentype/inter/InterDisplay-%s.otf"
FONTS = {
    "black": INTER % "Black",
    "bold": INTER % "ExtraBold",
    "light": INTER % "Medium",
    "serif": "/usr/share/fonts/truetype/crosextra/Caladea-Bold.ttf",
    "slant": "/usr/share/fonts/truetype/crosextra/Caladea-BoldItalic.ttf",
    "human": "/usr/share/fonts/truetype/crosextra/Carlito-Bold.ttf",
    "slab": "/usr/share/fonts/truetype/dejavu/DejaVuSerif-Bold.ttf",
}

SHOPS = """Padaria Flor do Sal|Farmácia Boa Maré|Sapataria Canoa|Livraria Página Azul
Ótica Horizonte|Açougue do Bento|Lanches Ponto Zero|Papelaria Girassol
Relojoaria Meridiano|Tecidos Aurora|Casa das Linhas|Móveis Jatobá
Bazar Três Irmãos|Chaveiro Rápido|Pastelaria Vento Leste|Sorveteria Brisa Fria
Floricultura Manacá|Armarinho Dona Zilá|Ferragens Bigorna|Eletro Faísca
Casa de Sucos Umbu|Tabacaria Fumaça Azul|Peixaria Rede Cheia|Brechó Outra Vez
Lavanderia Espuma|Pet Shop Caramelo|Discos Vinil & Sal|Quitanda do Tião
Joalheria Pérola Negra|Bicicletaria Pedal|Doceria Cocada Preta|Empório do Queijo
Gráfica Tinta Fresca|Casa das Redes|Mercearia Santa Rita|Aviamentos Carretel
Estúdio Luz e Sombra|Loja do Pescador|Colchões Sossego|Tapioca da Lena
Café Torra Forte|Pizzaria Lenha Boa|Cantina Nonna Alba|Sushi Maré Alta
Boteco do Russo|Temperos da Ilha|Calçados Passo Firme|Moda Ventania
Perfumaria Jasmim|Utilidades do Lar|Brinquedos Pipa|Som & Cia Ondas""".replace("\n", "|").split("|")

BUILDINGS = """Hotel Maresia|Hotel Sol Poente|Hotel Gaivota Real|Pousada do Coral|Hotel Âmbar
Ed. Atlântida|Ed. Jacarandá|Ed. Bela Vista|Ed. Marambaia|Ed. Aroeira|Ed. São Telmo
Ed. Rainha do Mar|Ed. Pérola|Ed. Monte Azul|Residencial Iara|Residencial Tucano
Edifício Meridiano|Torre Bússola|Centro Empresarial Ilhavera|Grupo Vantagem Seguros
Construtora Pilar|Navegação Costa Brava|Estaleiros Quilha|Armazém 1|Armazém 2|Armazém 3
Armazém 4|Armazém 5|Armazém 6|Frigorífico Iglu|Transportes Farol|Cimento Rochedo
Metalúrgica Forja Alta|Tintas Arara|Fundição Cadinho|Madeireira Cedro|Gelo Polar
Oficina Dois Pistões|Borracharia do Zé|Auto Peças Biela|Serralheria União
Salgados & Cia|Igreja da Boa Viagem|Escola Municipal Aroeira|Creche Pingo de Mel""".replace("\n", "|").split("|")

WORDS = """ABERTO|ALUGA-SE|VENDE-SE|24 HORAS|HOTEL|DROGARIA|PÃO QUENTE|CAFÉ|BAR|LANCHES
SUCOS|OFERTAS|PROIBIDO ESTACIONAR|ENTRADA|SAÍDA|EMERGÊNCIA|ESTACIONAMENTO|CARGA E DESCARGA
PERIGO|ÁREA RESTRITA|PRAIA|CENTRO|PORTO|AEROPORTO|SERRA|ÔNIBUS|TÁXI|BANCA CENTRAL|JORNAIS E REVISTAS
CAIXA|PARE|CUIDADO|SALVA-VIDAS|ÁGUA DE COCO|SORVETES|EXTINTOR|SILÊNCIO|RECEPÇÃO|PROVADORES|VESTIÁRIO""".replace("\n", "|").split("|")

POIS = """Oficina Monteiro|Casa do Mirante|Edifício Boa Vista|Residencial Orla 900|Mansão Miramar
Chalé dos Pescadores|Garagem do Cais|Garagem Central|Garagem Coleção Miramar|Boa Roda Seminovos
Vértice Motores|Tainá Custom|Pista Livre Performance|Posto Maré Cheia|Posto Litoral|Posto Santa Brisa
Mercadão do Sal|Conveniência Sol a Pino|Mercearia do Nonato|Empório Ipê|Armazém Santa Brisa
Venda da Pedra|Trama Popular|Casa Ferraz Alfaiataria|Almirante Equipamentos|Bússola Outdoor
Barbearia Navalha de Ouro|Circuito Eletrônicos|Restaurante Dona Celeste|Cristal Bistrô
Lanchonete Pé na Areia|Peixaria do Zeca|Café Aroeira|Clube Fosforescente|Bar Âncora Torta
Banco Ilhavera|Imobiliária Horizonte|Central da Guarda Civil|Guarda Civil|Hospital Santa Aurélia
Clínica Rural|Torre Brandt|Brandt|Diário da Ilha|Siderúrgica Brandt|Capitania dos Portos
Arena Garça Real|Galeria Sete Faróis|Universidade de Ilhavera|Academia Casco Duro|Farol Velho
Terminal Albatroz|Observatório Serra Quieta|Pedreira|Cais da Represa|Fazenda Bonança
Serraria do Vento|Rádio Maresia|Estrela de Ferro|Vila Cardume|Santa Brisa|Pedra Alta""".replace("\n", "|").split("|")

STREETS = """Av. das Marés|Av. Atlântida|Rua do Trapiche|Av. Barão do Sal|Rua da Fundição|Rua dos Cordoeiros
Rua do Sereno|Av. do Comércio|Rua dos Ourives|Rua da Alfândega|Av. Independência|Av. Beira-Mar
Rua Jacarandá|Rua Mestre Valença|Rua das Acácias|Av. dos Estaleiros|Rua Bem-te-vi|Rua Dona Celeste
Rua Aroeira|Av. Sete Faróis|Av. Rainha do Mar|Av. dos Ipês|Rua das Conchas|Rua do Cais
Rua dos Pescadores|Alameda Albatroz|Rodovia Costeira RC-1|Rodovia do Campo RC-2
Rodovia da Serra RS-3|Via Leste RL-4|Estrada da Mata|Estrada da Represa|Estrada dos Tropeiros
Estrada do Litoral Oeste|Acesso ao Aeroporto|Ladeira do Farol|Trilha do Observatório
Trilha da Pedreira|Trilha do Cabo""".replace("\n", "|").split("|")

# font, upper case, horizontal squeeze, letter spacing, trim style
LOOKS = [
    ("black", True, 0.86, 2, 0),
    ("serif", False, 1.0, 0, 1),
    ("human", True, 0.92, 1, 2),
    ("slant", False, 1.0, 0, 0),
    ("bold", False, 0.94, 0, 3),
    ("slab", True, 0.8, 1, 1),
    ("light", True, 1.0, 5, 0),
    ("serif", True, 0.88, 3, 2),
]


def draw(text: str, look: tuple) -> tuple[Image.Image, Image.Image]:
    font_name, upper, squeeze, spacing, trim = look
    if upper:
        text = text.upper()
    high = ROW * SCALE
    font = ImageFont.truetype(FONTS[font_name], int(high * 0.56))
    pen = 0
    advances = []
    for letter in text:
        advances.append(pen)
        pen += font.getlength(letter) + spacing * SCALE
    pad = int(high * 0.34)
    wide = int(pen - spacing * SCALE) + pad * 2
    ink = Image.new("L", (wide, high), 0)
    canvas = ImageDraw.Draw(ink)
    baseline = int(high * 0.70)
    for letter, x in zip(text, advances):
        canvas.text((pad + x, baseline), letter, font=font, fill=255, anchor="ls")
    frame = Image.new("L", (wide, high), 0)
    canvas = ImageDraw.Draw(frame)
    s = SCALE
    if trim == 1:
        canvas.rounded_rectangle((4 * s, 4 * s, wide - 4 * s, high - 4 * s), 6 * s, None, 255, 2 * s)
    elif trim == 2:
        canvas.rectangle((0, 3 * s, wide, 6 * s), 255)
        canvas.rectangle((0, high - 6 * s, wide, high - 3 * s), 255)
    elif trim == 3:
        canvas.rectangle((0, high - 9 * s, wide, high), 255)
    size = (max(int(wide * squeeze / SCALE), 24), ROW)
    return ink.resize(size, Image.LANCZOS), frame.resize(size, Image.LANCZOS)


def main() -> None:
    ink = Image.new("L", (WIDTH, HEIGHT), 0)
    trim = Image.new("L", (WIDTH, HEIGHT), 0)
    entries = {}
    groups = {"SHOPS": SHOPS, "BUILDINGS": BUILDINGS, "WORDS": WORDS, "POIS": POIS, "STREETS": STREETS}
    drawn = []
    for group, names in groups.items():
        for index, name in enumerate(names):
            if group == "STREETS":
                look = ("human", False, 0.95, 0, 0)
            elif group == "WORDS":
                look = ("bold", False, 0.92, 1, 0)
            elif group == "BUILDINGS":
                look = LOOKS[(index * 3 + 1) % len(LOOKS)][:4] + (0,)
            else:
                look = LOOKS[(index * 5 + index // 8) % len(LOOKS)]
            drawn.append((name, *draw(name, look)))
    drawn.sort(key=lambda item: -item[1].width)
    rows: list[list[int]] = []
    for name, letters, frame in drawn:
        for row in rows:
            if row[0] + letters.width + 4 <= WIDTH:
                break
        else:
            rows.append([0, len(rows) * (ROW + 4)])
            row = rows[-1]
        if row[1] + ROW > HEIGHT:
            raise SystemExit("atlas is full")
        ink.paste(letters, (row[0], row[1]))
        trim.paste(frame, (row[0], row[1]))
        entries[name] = (row[0], row[1], letters.width)
        row[0] += letters.width + 4
    blank = np.zeros((HEIGHT, WIDTH), np.uint8)
    Image.fromarray(np.dstack([np.array(ink), np.array(trim), blank])).save(OUT, optimize=True)
    lines = [
        "class_name SignTable",
        "extends RefCounted",
        "## Generated by tools/world/make_signs.py: where each text sits in signs.png",
        "## as [x, y, width] in pixels. Every row is ROW pixels high.",
        "",
        f"const SIZE: float = {WIDTH}.0",
        f"const ROW: float = {ROW}.0",
        "const CELLS: Dictionary = {",
    ]
    for name in sorted(entries):
        lines.append('\t"%s": [%d, %d, %d],' % (name, *entries[name]))
    lines.append("}")
    for group in ("SHOPS", "BUILDINGS"):
        lines.append(f"const {group}: PackedStringArray = [")
        lines += ['\t"%s",' % name for name in groups[group]]
        lines.append("]")
    TABLE.write_text("\n".join(lines) + "\n", encoding="utf-8")
    print(f"{len(entries)} texts in {len(rows)} rows -> {OUT.name}")


if __name__ == "__main__":
    main()
