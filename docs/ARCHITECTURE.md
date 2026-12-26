# Arquitetura

Como o código de **Maré de Ferro** está organizado e por quê. Os nomes e
assinaturas que um módulo pode usar do outro estão em
[CONTRACTS.md](CONTRACTS.md); o detalhe de cada módulo está em
[modules/](modules/).

## Camadas

```
game/     projeto Godot 4.6 em GDScript tipado: tudo que o jogador vê e usa
tools/    geradores (modelos, texturas, sons, ícones), verificação e exportação
engine/   módulos C++ opcionais (GDExtension); o jogo não precisa de nenhum
docs/     este diretório
```

O motor é o Godot oficial, sem modificações. Um sistema só vira C++ se já
existir em GDScript, se um perfil medido mostrar que ele estoura o orçamento e
se a fronteira for pequena e estável.

## Módulos

Cada pasta de `game/` é um módulo com um responsável. Ninguém edita a pasta do
outro; o que falta se pede pelo contrato.

| Pasta | O que faz | Porta de entrada |
| --- | --- | --- |
| `systems/` | sinais globais, relógio, estado, salvamento, configurações, sessão | `Events` `Clock` `Game` `SaveSystem` `Settings` `Main` |
| `world/` | mapa-mestre, terreno, ruas, prédios, interiores, streaming | `MapLayout` `RoadGraph` `PoiCatalog` `WorldStreamer` |
| `environment/` | céu, sol, clima, água, efeitos | `Weather` `EnvironmentRig` `Effects` `WaterSurface` |
| `characters/` | corpos, roupas, animação, jogador, câmera | `CharacterFactory` `CharacterRig` `Player` |
| `npcs/` | rotinas, reações, população | `Npc` `PopulationManager` |
| `vehicles/` | modelos, física, dano, tráfego | `VehicleCatalog` `VehicleFactory` `TrafficManager` |
| `weapons/` | equipamentos fictícios e combate | `Hitscan` `NpcCombat` |
| `inventory/` | itens, atalhos, coleta | `Inventory` `ItemDb` |
| `missions/` | campanha, secundárias, eventos, diálogos | `Missions` |
| `police/` | nível de procurado, patrulhas, buscas | `Police` `PoliceDirector` |
| `economy/` | dinheiro, lojas, imóveis, garagem | `Economy` `Garage` |
| `interface/` | menus, HUD, mapa, celular, lojas | `InterfaceRoot` |
| `audio/` | sons, música, rádio, ambiência | `Sound` `AudioRig` |
| `dev/` | ferramentas de desenvolvimento, fora da versão exportada | `capture` `probe` |
| `tests/` | testes automáticos, fora da versão exportada | `run_tests.gd` |

## Como os módulos conversam

- **`Events`** leva avisos ("um crime foi visto", "o jogador entrou no carro").
  Quem emite não sabe quem ouve.
- **`Game`** guarda referências da sessão (jogador, mundo, ambiente) e fatos da
  história (`Game.flag`). Fora de uma sessão elas são nulas.
- **Chamadas diretas** só para a API pública do contrato.
- **Grupos** para achar coisas no mundo: `player`, `damageable`, `poi_slots`...
- Nunca caminhos de nó entre módulos: o mundo é carregado e descartado o tempo
  todo, então o nó pode não existir.

## Inicialização

Os autoloads sobem nesta ordem: `Events`, `Settings`, `SaveSystem`, `Clock`,
`Game`, `Weather`, `Sound`, `Inventory`, `Economy`, `Garage`, `Police`,
`Missions`. Depois `Main` mostra o menu. Ao iniciar ou continuar, `Main` cria a
sessão nesta ordem: mundo, ambiente, jogador, carga do salvamento, espera do
chão pronto, população, tráfego, polícia, áudio e regiões. Voltar ao menu
descarta a sessão inteira.

## Mundo

`MapLayout` é a única fonte da verdade sobre a ilha: altura do terreno, costa,
regiões, água. `RoadGraph` descreve as ruas e `PoiCatalog` os lugares. Terreno,
tráfego, pedestres, polícia, missões, mapa e minimapa leem dali, por isso
concordam entre si sem se conhecerem.

O mapa tem 8192 × 8192 m, dividido em blocos de 128 m gerados por sementes
fixas: o mesmo bloco nasce igual em toda partida. Só os blocos próximos
existem de verdade; os distantes viram silhuetas baratas.

## Salvamento

Cada módulo registra uma chave em `SaveSystem` com `save_data()` e
`load_data()`. O arquivo é gravado em um temporário e renomeado, leva um
SHA-256 e mantém a cópia anterior: um salvamento cortado no meio não perde o
progresso.

## Física

As camadas têm nome no projeto e constantes em `Layers`. Todo alvo de dano está
no grupo `damageable` e tem `apply_damage(amount, info)`. A física é a Jolt.

## Testes

| Arquivo | O que prova |
| --- | --- |
| `tests/unit/test_*.gd` | regras puras: mapa, economia, inventário, salvamento... |
| `tests/compile_test.gd` | todo script, cena e shader compila, mesmo o que ninguém usa ainda |
| `tests/smoke_test.gd` | as cenas principais abrem |
| `tests/session_test.gd` | novo jogo, ficar de pé, salvar, sair, continuar |
| `tests/gameplay_playtest.gd` | joga com entrada simulada: andar, nadar, dirigir, itens, combate, cair e voltar |
| `tools/export.sh` | o jogo exportado também chega a uma sessão |
| `dev/probe.tscn` | custo por quadro viajando rápido por seis regiões |

`tools/check.sh` roda formato, lint, importação e os cinco primeiros, em paralelo. Um erro
de script no log reprova o teste mesmo que o resultado final esteja certo.

## Orçamento de desempenho (1080p, placa intermediária)

| Item | Limite |
| --- | --- |
| Quadro inteiro | 16,6 ms (60 quadros/s) |
| Renderização | 10 ms |
| Física, tráfego e população | 3 ms |
| Scripts | 1,5 ms |
| Streaming na thread principal | 1 ms em média |

Os números de renderização só podem ser confirmados em uma placa de vídeo real.
