# Módulo Ambiente e áudio

Dono de `game/environment/` e `game/audio/`. Este arquivo é o contrato para os
outros módulos: **os ids e as assinaturas abaixo são estáveis**. Um id que não
existe só gera um aviso em debug; nunca quebra quem chamou.

## Som: `Sound` (autoload)

```gdscript
Sound.play(id, volume_db := 0.0)                      # interface, sem posição
Sound.play_at(id, position, volume_db := 0.0)         # efeito no mundo
Sound.attach_loop(id, parent, volume_db := 0.0)       # -> AudioStreamPlayer3D ou null
Sound.attach_engine(family, parent)                   # -> EngineSound (rpm + acelerador)
Sound.footstep(surface, position, loudness := 1.0)    # escolhe a variação do passo
Sound.surface_at(position, collider := null)          # -> &"asphalt", &"sand"...
Sound.voice(mood, feminine, position)                 # &"scared", &"angry", &"hello", &"pain"
Sound.has_sound(id)                                   # -> bool
Sound.set_music(state)                                # &"menu" &"explore" &"mission" &"chase" &"none"
Sound.radio_next(); Sound.radio_station_name(); Sound.radio_track_name()
signal Sound.radio_changed(station: String, track: String)
```

- Cada id pode ter várias gravações; o módulo sorteia a variação e a afinação.
- `attach_loop` devolve o player para você mexer em `pitch_scale` e
  `volume_db`. Para parar: `player.queue_free()` (ou solte o nó pai).
- `surface_at` lê `collider.get_meta("surface")` se existir; senão deduz pelo
  mapa. Se o seu chão tem outro material, ponha o metadado `surface` no corpo.
- Volumes: canais Master, Music, SFX, Ambience e Voice seguem `Settings`.

### Ids de um toque só (`play` / `play_at`)

| Grupo | Ids |
| --- | --- |
| Interface | `ui_move` `ui_accept` `ui_back` `ui_error` `ui_open` `ui_close` `notify` `phone_ring` `phone_key` `camera_shutter` `cash` `purchase` `mission_start` `mission_done` `mission_fail` `objective` `wanted_up` `wanted_clear` `save_done` `radio_tune` |
| Passos | `step_asphalt` `step_concrete` `step_sand` `step_grass` `step_dirt` `step_wood` `step_metal` `step_tile` `step_water` |
| Corpo | `jump` `land` `land_hard` `swim` `dive` `cloth` `climb` `body_fall` |
| Equipamento | `fire_light` `fire_heavy` `fire_scatter` `fire_long` `fire_pulse` `reload` `empty` `equip` `swing` `punch` `throw` `explosion` `smoke_pop` `flash_pop` `ricochet` `pickup` `armor` `heal` |
| Impactos | `impact_metal` `impact_stone` `impact_wood` `impact_glass` `impact_dirt` `impact_water` `impact_body` |
| Veículo | `engine_start` `engine_fail` `door_open` `door_close` `trunk` `crash_small` `crash_big` `glass_break` `metal_scrape` `gear_shift` `handbrake` `backfire` `tyre_pop` `lock_beep` `splash_small` `splash_big` `honk_compact` `honk_sedan` `honk_truck` `honk_moto` |
| Mundo | `door_shop` `door_wood` `door_slide` `gate` `dog_bark` `gull` `thunder` `thunder_far` `ship_horn` `clank` `wrench` `spray` |
| Vozes | `voice_scared_m` `voice_scared_f` `voice_angry_m` `voice_angry_f` `voice_hello_m` `voice_hello_f` `voice_pain_m` `voice_pain_f` |

### Ids contínuos (`attach_loop`)

| Grupo | Ids |
| --- | --- |
| Motor | `engine_compact` `engine_sedan` `engine_sport` `engine_super` `engine_diesel` `engine_motorcycle` `engine_electric` `engine_boat` `engine_rotor` |
| Rodagem | `skid` `skid_dirt` `wind_loop` `road_loop` `scrape_loop` |
| Buzina segurada | `horn_compact` `horn_sedan` `horn_truck` `horn_moto` |
| Sirene e alarme | `siren_police` `siren_ambulance` `siren_fire` `car_alarm` `alarm` `reverse_beep` |
| Mundo | `fire_loop` `fuel_pump` `fountain_loop` |

Motor: a gravação está em 3000 rpm, então `pitch_scale = rpm / 3000.0` (0,3 a
2,6 soa bem). `Sound.attach_engine(&"sport", carro)` faz melhor: mistura três
camadas e reage ao acelerador com `motor.set_state(rpm, throttle)`.

## Efeitos visuais: `Effects` (classe estática)

```gdscript
Effects.spawn(id, position, normal := Vector3.UP, strength := 1.0)
Effects.attach(id, parent, offset := Vector3.ZERO)        # -> GPUParticles3D ou null; ligue/desligue `emitting`
Effects.decal(kind, position, normal, size := 0.25)       # &"bullet" &"dent" &"crack" &"scorch" &"oil"
Effects.impact(surface, position, normal)                 # partículas + marca + som certos para a superfície
Effects.skid(trail_id, position, normal, width, strength) # a cada tick físico, por roda que derrapa
```

`spawn`: `sparks` `sparks_big` `dust` `dust_big` `smoke` `smoke_big`
`tyre_smoke` `splash` `splash_big` `muzzle_flash` `explosion` `glass` `debris`
`splinters` `leaves` `steam` `pulse`.

`attach`: `tyre_smoke` `engine_smoke` `engine_fire` `exhaust` `dust_trail`
`wake` `fire` `steam`.

Sem sessão aberta (menu, testes) as chamadas não fazem nada. Nenhum efeito tem
sangue.

## Água: `WaterSurface` (classe estática)

```gdscript
WaterSurface.height_at(x, z, time := agora)  # altura da onda (m); -INF onde não há água
WaterSurface.normal_at(x, z, time := agora)
WaterSurface.depth_at(x, z)                  # lâmina d'água até o fundo (m)
WaterSurface.is_water(x, z)
```

## Clima: `Weather` (autoload)

Valores vivos, só leitura: `rain`, `wetness`, `cloudiness`, `fog` (0..1) e
`wind` (m/s). Ids: `clear` `cloudy` `fog` `rain` `storm`.

```gdscript
Weather.set_weather(id, instant := false)
Weather.hold(id, hours)            # missão fixa o clima por N horas de jogo
Weather.display_name(id := atual)  # "Céu limpo", "Tempestade"...
Weather.forecast()                 # [{"id", "name", "hour"}] próximas mudanças
signal Weather.lightning(position: Vector3)
```

## Parâmetros globais de shader

| Nome | Tipo | Valor |
| --- | --- | --- |
| `world_wetness` | `float` | 0 seco .. 1 encharcado (poças) |
| `world_rain` | `float` | 0 .. 1 chuva caindo agora |
| `world_night` | `float` | 0 dia .. 1 noite fechada (janelas, postes) |
| `world_wind` | `vec3` | vento em m/s (x leste, z sul) |

Uso: `global uniform float world_wetness;`. Eles são criados em tempo de
execução pelo autoload `Weather`. Um shader que usa um deles **não pode ser
carregado por `preload` em um script citado por outro autoload** (compilaria
antes de o parâmetro existir). Use `load()` dentro de uma função.

Chão, calçada e lataria molhados: `#include
"res://environment/shaders/wetness.gdshaderinc"` e chame `apply_wetness(...)`
no fim do `fragment()`.
