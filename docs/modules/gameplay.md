# Módulo Gameplay e combate

Dono de `game/characters/player/`, `game/characters/camera/`,
`game/inventory/` e `game/weapons/`. A primeira parte é o contrato para os
outros módulos: **nomes e assinaturas abaixo são estáveis**.

## Protagonista: `Game.player` (`Player`)

```gdscript
# leitura
health, max_health, armor, vehicle, profile, facing        # facing: yaw do corpo
interaction_prompt: String      # "" quando não há nada por perto
interaction_action: StringName  # &"interact" ou &"enter_vehicle" (qual tecla mostrar)
vitals.stamina_ratio()  vitals.breath_ratio()  vitals.low_health_strength()   # 0..1
state_id()                      # &"ground" &"air" &"swim" &"vehicle" &"downed"...
is_crouching()  is_swimming()  is_in_vehicle()  is_down()
noise_radius()                  # metros em que um NPC ouviria o jogador agora

# ordens
apply_damage(amount, info)  heal(amount)  teleport(pos, yaw)  snap_to_ground()
set_control_enabled(on)         # corta a entrada; o corpo continua obedecendo à física
enter_vehicle(car, seat := 0)  leave_vehicle()    # imediato, sem animação de porta
knock_down(velocity)            # tombo completo (explosão, empurrão forte)
set_profile(profile)  set_outfit(outfit)           # guarda-roupa; salva e emite outfit_changed
visual.play(action)             # animação avulsa do corpo (missões)
camera.shake(strength)          # 0..1; camera.shake_at(position, strength) cai com a distância

# sinais (HUD)
interaction_prompt_changed(text)
damaged(amount, angle)          # angle: 0 = de frente, +PI/2 = da direita, relativo à câmera
low_health_changed(strength)    # 0..1
breath_changed(ratio)           # < 1 só depois de mergulhar
photo_taken(photo)              # ver "Fotografia"
respawning(place, fee)          # nome do hospital e valor cobrado
state_changed(state)
```

Os eventos globais (`player_health_changed`, `player_armor_changed`,
`player_stamina_changed`, `player_downed`, `player_respawned`,
`player_entered_vehicle`...) saem em `Events` como sempre.

## Equipamento na mão: `Game.player.equipment` (`EquipmentController`)

```gdscript
current: StringName             # id do item na mão, &"" = mãos livres
crosshair: StringName           # &"none" &"dot" &"cross" &"circle" &"scope" &"throw" &"lens"
spread: float                   # meio-ângulo do cone em graus
spread_pixels() -> float        # raio do retículo em pixels na tela atual
target: Node3D                  # quem está sob o retículo (ou null)
clip, reserve, is_reloading(), reload_ratio()
signal crosshair_changed(kind, spread)
signal hit_marker(kind)         # &"hit" &"critical" &"down" &"vehicle"
signal selection_changed(id)    # item escolhido com roda/atalho
```

## Inventário: `Inventory` (autoload) e `ItemDb`

```gdscript
Inventory.add(id, n) -> int     # quantos couberam (pilha e peso)
Inventory.remove(id, n) -> bool   count(id)  has(id)
Inventory.equip(id)  use(id) -> bool  drop(id, n) -> int
Inventory.quick_slots           # 8 ids; assign_slot(i, id)
Inventory.weight()  capacity()
Inventory.of_category(category) -> Array[ItemDef]     # só o que o jogador tem
ItemDb.get_item(id)  ItemDb.all()  ItemDb.of_category(category)
ItemDb.register(item: ItemDef)  # missão pode criar item próprio em tempo de execução
```

`ItemDef.icon` é um PNG de 128 px; `ItemDef.data` traz os números da categoria.

## Tiro e combate de NPC

```gdscript
Hitscan.fire(shooter, origin, direction, reach, damage, options := {}) -> Dictionary
```

Resolve o tiro, aplica dano com queda por distância, desenha traçante,
impacto e marca. `options`: `weapon` (id, puxa queda/cor/som da tabela),
`muzzle` (ponto de onde sai o traçante), `silent` (sem efeitos), `kind`.

```gdscript
var gun := NpcCombat.attach(npc, &"maresia", 0.5)   # skill 0..1
gun.engage(target)      # mira, dispara em rajadas, recarrega, erra como gente
gun.disengage()
gun.can_see_target()  gun.wants_cover()  gun.find_cover(radius)  # Vector3.INF se não houver
signal gun.fired(hit)   signal gun.reloading
```

`NpcCombat` cuida só de mirar e atirar; andar continua com o dono do NPC
(`gun.find_cover()` devolve para onde ir). Ele vira o corpo para o alvo, usa
`rig.set_aim/hold/play_action` e respeita fumaça e obstáculos.

## O que este módulo usa dos outros, se existir

| Módulo | Método opcional | Sem ele |
| --- | --- | --- |
| Veículos | `door_position(seat) -> Vector3` (global) | entra direto |
| Veículos | `seat_transform(seat) -> Transform3D` (global) | esconde o corpo |
| Veículos | `locked: bool`, `unlock()` | tudo destrancado |
| Veículos | `eject_driver() -> Node3D` | usa `exit()` |
| Veículos | `stall(seconds)` | aplica freio e corta comando |
| Veículos | `repair(amount)` | soma em `health` |
| Personagens | `Npc.stun(seconds)`, `Npc.immobilize(seconds)` | `set_scripted(true)` pelo tempo |
| Personagens | ações extras `vault`, `climb_up`, `roll`, `block` | usa `jump`/`stumble` |
| Ambiente | `Effects`, `WaterSurface` | efeitos próprios, nível calmo |
