# Módulo Interface

Dono de `game/interface/`. Esta primeira parte é o contrato para os outros
módulos: **nomes e assinaturas abaixo são estáveis**. A interface observa
`Events` e nunca é necessária: `InterfaceRoot.current()` devolve `null` em
testes e cenas sem interface.

## Acesso: `InterfaceRoot.current()`

```gdscript
var ui := InterfaceRoot.current()
if ui != null:
	await ui.fade_out(0.4)                     # tela preta; fade_in(0.4) volta
	ui.set_cinematic(true)                     # barras de cinema, esconde o HUD
	ui.show_banner("Missão concluída", "Sal na ferida", &"success")
	var index: int = await ui.choose("O que dizer?", ["A verdade", "Nada"])
```

| Método | Efeito |
| --- | --- |
| `fade_out(seconds)`, `fade_in(seconds)` | escurece e clareia; aceitam `await` |
| `set_cinematic(on)` | barras de cinema e HUD oculto, legenda continua |
| `show_banner(title, subtitle, kind)` | faixa grande; `kind`: `&"success"`, `&"fail"`, `&"info"` |
| `say(speaker, text, seconds)` | legenda com nome (o mesmo que `Events.subtitle`) |
| `choose(prompt, options, timeout := 0.0) -> int` | `await`; -1 se o tempo acabar |
| `phone_message(contact, text)` | mensagem no telefone, com aviso; fica salva |
| `phone_call(contact, lines) -> bool` | `await`; toca, o jogador atende (`true`) ou recusa |
| `open(id, params := {})` | abre tela: `&"map"`, `&"inventory"`, `&"missions"`, `&"phone"`, `&"shop"`... |
| `is_busy()` | `true` com menu, loja, telefone ou diálogo aberto |
| `set_waypoint(position)`, `clear_waypoint()` | destino do GPS; emite `Events.waypoint_changed` |

`options` aceita textos ou dicionários `{"text", "detail", "enabled"}`.
Contatos: ids do elenco (`&"taina"`) ou qualquer texto.

## Eventos que a interface escuta

`notify`, `subtitle`, `marker_added/removed`, `waypoint_changed`, `mission_*`,
`wanted_*`, `money_changed`, `transaction`, `player_*`, `ammo_changed`,
`equipped_changed`, `weather_changed`, `game_saved`, `poi_discovered`,
`shop_requested`, `garage_requested`, `property_requested`, `bank_requested`,
`wardrobe_requested`.

Ícone do marcador: o id define a forma. Prefixos: `mission` (bandeira cheia),
`side` (bandeira vazada), `event` (exclamação), `person`, `vehicle`; o resto
vira um ponto na cor pedida.

## O que a interface lê dos outros, se existir

| Módulo | Nome | Uso |
| --- | --- | --- |
| Gameplay | `player.interaction_prompt`, `player.equipment`, `player.vitals` | HUD |
| Veículos | `fuel`, `gear`, `rpm`, `headlights_on` em `Vehicle` | painel |
| Polícia | `Police.search_area() -> {"center", "radius"}`, `Police.escape_progress()` | mapa e estrelas |
| Missões | `Missions.journal() -> Array[Dictionary]` com `id`, `title`, `giver`, `summary`, `state`, `objectives`, `reward` | registro de missões |
| Missões | `Missions.news() -> Array[Dictionary]` com `day`, `title`, `text` | jornal |
| Áudio | `Sound.radio_station_name()`, sinal `radio_changed` | rádio |
| Clima | `Weather.forecast()` | telefone |

## Opções extras em `Settings`

A interface grava estas chaves junto das de `Settings.DEFAULTS`. Leia com
`Settings.value(&"camera_shake")`; sem interface o valor é `null`, então use
um padrão.

| Chave | Tipo | Padrão |
| --- | --- | --- |
| `toggle_aim`, `toggle_sprint` | bool | falso (segurar) |
| `toggle_crouch` | bool | verdadeiro |
| `camera_shake` | 0..1 | 1 |
| `stick_sensitivity` | 0,2..3 | 1 |
| `invert_x`, `vibration`, `flash_effects` | bool | falso, verdadeiro, verdadeiro |
| `subtitle_size`, `hud_safe_area` | número | 1, 0,02 |
| `colorblind_markers` | bool | falso |
