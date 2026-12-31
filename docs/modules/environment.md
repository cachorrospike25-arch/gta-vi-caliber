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

Os ids são os nomes dos arquivos em `game/audio/sfx/`, sem o número da
variação (`crash_big_2.wav` é `&"crash_big"`). Apelidos ficam em
`sound_bank.gd`. O teste `test_audio.gd` confere os que o jogo usa.

Motor: a gravação está em 3000 rpm, então `pitch_scale = rpm / 3000.0` (0,3 a
2,6 soa bem). `Sound.attach_engine(&"sport", carro)` faz melhor: mistura três
camadas e reage ao acelerador com `motor.set_state(rpm, throttle)`.

## Efeitos visuais

Partículas e marcas ficam com quem as usa: `CombatFx` e `FxPool`
(`game/weapons/fx/`) e `VehicleFx` (`game/vehicles/parts/`). Nenhum efeito tem
sangue.

## Água: `WaterSurface` (classe estática)

```gdscript
WaterSurface.height_at(x, z, time := agora)  # altura da onda (m); -INF onde não há água
WaterSurface.normal_at(x, z, time := agora)
WaterSurface.depth_at(x, z)                  # lâmina d'água até o fundo (m)
WaterSurface.is_water(x, z)
```

`Ocean` desenha o mar em volta da câmera e o lago com as mesmas ondas; a altura
segue `Weather.sea`. `RainCurtain` desenha a chuva, que para sob telhados e
debaixo d'água.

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
