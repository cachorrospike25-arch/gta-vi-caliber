# Contratos entre módulos

O jogo se chama **Maré de Ferro** e se passa na ilha-estado fictícia de
**Ilhavera**. Todo texto visível ao jogador é em português do Brasil. Código,
nomes de arquivo e comentários são em inglês.

## Donos

| Pasta (`game/`) | Dono | Conteúdo |
| --- | --- | --- |
| `systems/`, `world/layout/`, `dev/`, `tests/*.gd` (raiz), `project.godot` | Direção técnica | autoloads base, mapa matemático, fluxo de sessão |
| `world/` (menos `layout/`) | Mundo | streaming, terreno, ruas, prédios, interiores, vegetação, adereços |
| `environment/`, `audio/` | Ambiente e áudio | céu, luz, clima, água, pós-processo, todo o som |
| `characters/` (menos `player/` e `camera/`), `npcs/` | Personagens | modelos, animação, população, rotinas |
| `vehicles/` | Veículos | modelos, física, tráfego, danos, personalização |
| `characters/player/`, `characters/camera/`, `inventory/`, `weapons/` | Gameplay | protagonista, câmera, inventário, equipamentos, combate |
| `police/`, `missions/` | Polícia e campanha | procurado, perseguição, missões, eventos |
| `interface/`, `economy/` | Interface e economia | menus, HUD, mapas, lojas, garagens, imóveis, finanças |

Regra de ouro: **só edite as suas pastas** (mais `tests/unit/test_<módulo>*.gd`
e a sua seção em `docs/modules/<módulo>.md`). Precisa de algo de outro módulo?
Use a API pública abaixo. Falta um sinal ou um campo? Registre no seu
relatório final; não edite o arquivo do outro.

## Convenções

- 1 unidade = 1 m. +X leste, +Z sul, nível do mar `y = 0`.
- **Frente de qualquer corpo é -Z** (personagens, veículos, câmera). Um yaw
  que olha para `dir` é `atan2(-dir.x, -dir.z)`. Fachada de prédio usa
  `poi.facing` (vetor do prédio para a rua).
- Personagem: origem nos pés. Veículo: origem no chão, no centro da base.
- Camadas de física: `Layers.*`. Nunca números soltos.
- Quem recebe dano entra no grupo `damageable` e tem
  `apply_damage(amount: float, info: Dictionary)`; `info` usa `source`,
  `kind`, `position`, `direction`.
- Tudo que se usa com a tecla de interação é um `Interactable`.
- Crime: `Events.crime_committed`. Susto: `Events.danger_raised`.
- Estado que sobrevive ao save: `SaveSystem.register(chave, objeto)`, com
  `save_data()`, `load_data()` e, em autoload, `reset_state()`.
- `Game.player`, `Game.world`, `Game.traffic`, `Game.population` podem ser
  `null` (menu, testes). Teste antes de usar.
- Nada de lógica por quadro para coisas distantes. Tudo que nasce longe do
  jogador pergunta `Game.world.is_ready_at(pos)` antes.
- Trabalho em thread só com dados; nós e recursos de cena só na principal.

## API pública

| Quem | O que usar |
| --- | --- |
| `MapLayout` | `height_at`, `region_at`, `coast_distance`, `water_level_at`, `tile_of`, `activity_at`, `roads()` |
| `RoadGraph` / `RoadEdge` | `edges_in_tile`, `edge_on_side`, `nearest_edge`, `find_path`, `find_route_points`, `signal_state`, `lane_point`, `sidewalk_point` |
| `PoiCatalog` | `all`, `get_poi`, `of_kind`, `nearest`, `is_open` |
| `WorldStreamer` | `focus`, `prepare_area`, `is_ready_at` |
| `CharacterFactory` / `CharacterRig` / `Npc` / `PopulationManager` | `create`, `named_profile`, `play_action`, `set_locomotion`, `spawn_persistent`, `set_scripted`, `go_to` |
| `VehicleCatalog` / `VehicleFactory` / `Vehicle` / `TrafficManager` | `get_spec`, `create`, `enter`, `exit`, `set_controls`, `spawn_persistent`, `drive_to` |
| `Player` | `health`, `armor`, `vehicle`, `apply_damage`, `heal`, `teleport`, `set_control_enabled` |
| `Inventory` / `ItemDb` | `add`, `remove`, `count`, `equip`, `use` |
| `Hitscan` | `fire` (jogador, NPC e polícia) |
| `Economy` / `Garage` | `earn`, `spend`, `can_afford`, `owns`, `add_vehicle` |
| `Police` | `level`, `state`, `enabled`, `clear` |
| `Missions` | `active`, `is_completed`, `objective_text` |
| `Weather` / `Clock` | `rain`, `wetness`, `wind`, `hour()`, `is_night()` |
| `Sound` | `play`, `play_at`, `attach_loop`, `set_music` |
| `Settings` | `value(&"quality")` etc. e o sinal `changed` |

As assinaturas exatas estão nos arquivos. Um dono pode **acrescentar** à sua
API; não pode renomear nem mudar o que já existe.

## Interiores

`World` constrói o interior no próprio lote (atrás da porta, sem tela de
carregamento). Dentro dele, cria nós no grupo `poi_slots` com metadados
`poi_id` e `slot`:

| `slot` | Uso |
| --- | --- |
| `counter` | balcão: Personagens põe um atendente, Economia abre a loja |
| `seat` | cadeira/banco onde NPC senta (-Z = para onde olha) |
| `customer` | ponto onde clientes ficam |
| `save` | cama/sofá: descansar e salvar (safehouse) |
| `wardrobe` | guarda-roupa ou provador |
| `vehicle` | vaga de garagem, vitrine ou elevador de oficina |
| `mission` | ponto livre para encenar missão |

Os nós aparecem e somem com o streaming. Quem os usa escuta
`SceneTree.node_added` ou consulta o grupo perto do jogador.

## Qualidade

`Settings.value(&"quality")` vai de 0 a 3. Cada módulo respeita: 0 tem de
rodar em GPU integrada; 3 usa tudo.

## Pronto significa

1. `tools/check.sh` passa inteiro.
2. A função foi vista rodando: teste automático ou captura (`tools/shot.sh`).
3. Lacunas e números medidos estão em `docs/modules/<módulo>.md`.
