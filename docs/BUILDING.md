# Rodar, testar e exportar

## Rodar

Você precisa do **Godot 4.6.3** (a versão padrão, não a .NET) e do **git-lfs**.
Não há nada para compilar.

- Windows e macOS: <https://godotengine.org/download> e <https://git-lfs.com>
- Linux: o Godot do site acima e o `git-lfs` da sua distribuição

```bash
git lfs install
git clone -b claude/charming-mendel-byga1i https://github.com/cachorrospike25-arch/gta-vi-caliber.git
cd gta-vi-caliber
godot -e --path game     # abre o editor; a primeira importação demora
godot --path game        # joga
```

No editor, **F5** inicia o jogo.

## Controles

| Ação | Teclado e mouse | Controle |
| --- | --- | --- |
| Andar / olhar | WASD / mouse | analógicos |
| Correr, pular, agachar | Shift, Espaço, Ctrl ou C | clique do analógico esquerdo, A, B |
| Interagir / entrar em veículo | E / F | X / Y |
| Mirar / atirar | botão direito / esquerdo do mouse | LT / RT |
| Recarregar / golpe | R / Q | |
| Trocar equipamento | roda do mouse ou 1 a 8 | LB / RB |
| Item rápido, inventário, mapa, celular | X, I ou Tab, M, P | direcional para baixo, sem botão, Back, direcional para cima |
| Acelerar / frear | W / S | RT / LT |
| Freio de mão, buzina, faróis | Espaço, H, L | RB, clique do analógico esquerdo, direcional para a esquerda |
| Câmera do veículo / estação de rádio | V / . | sem botão / direcional para a direita |
| Olhar para trás | B | clique do analógico direito |
| Salvamento rápido / pausa | F5 / Esc | sem botão / Start |

Tudo pode ser trocado em Configurações > Controles.

## Verificar

```bash
pipx install "gdtoolkit==4.*"   # gdformat e gdlint, uma vez
tools/check.sh                  # formato, lint, importação e testes
tools/check.sh --fix            # formata antes
```

## Ferramentas

```bash
tools/export.sh all                                   # builds em build/linux e build/windows
tools/shot.sh --pos=1100,2,1625 --look=1100,2,1700 --ground --out=/tmp/foto.png
godot --headless --path game res://dev/probe.tscn     # custo por quadro por região
```

- `tools/export.sh` pede os modelos de exportação da mesma versão do Godot
  (Editor > Gerenciar Modelos de Exportação) e testa o build do Linux.
- `tools/shot.sh` renderiza sem placa de vídeo (Xvfb e lavapipe). Serve para
  conferir a imagem, não a velocidade.

## Geradores de conteúdo

Modelos, texturas, sons e ícones são gerados por scripts em `tools/<módulo>/` e
os resultados já estão no repositório: só é preciso rodá-los para mudar o
conteúdo. O que cada um exige está em `docs/modules/<módulo>.md`.

## Problemas comuns

- **Modelos ou texturas ausentes depois do clone**: faltou o LFS. Rode
  `git lfs install && git lfs pull`.
- **Dependências quebradas na primeira abertura**: espere a importação acabar
  e use Projeto > Recarregar Projeto Atual.
- **Tela preta ou lentidão extrema**: o jogo usa Vulkan (Forward+). Atualize o
  driver de vídeo e baixe a qualidade em Configurações > Gráficos.
