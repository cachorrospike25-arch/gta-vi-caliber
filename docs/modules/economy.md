# Módulo Economia

Dono de `game/economy/`. Esta primeira parte é o contrato para os outros
módulos: **nomes e assinaturas abaixo são estáveis**.

## Dinheiro: `Economy` (autoload)

```gdscript
Economy.earn(amount, reason)            # dinheiro vivo
Economy.spend(amount, reason) -> bool   # vivo primeiro, depois cartão; tudo ou nada
Economy.charge(amount, reason) -> int   # cobrança forçada: tira o que houver, devolve quanto tirou
Economy.can_afford(amount) -> bool      Economy.balance() -> int    # vivo + banco
Economy.owns(property_id) -> bool       Economy.properties
```

`reason` é o texto que aparece no extrato e no HUD. Nenhuma operação deixa
saldo negativo.

## Cobranças de serviço: `Services` (classe estática)

```gdscript
Services.fine_amount(level) -> int      # multa por nível de procurado
Services.pay_fine(level) -> int         # cobra (parcial se faltar) e devolve quanto
Services.hospital_fee() -> int          # proporcional ao que o jogador tem, com teto
Services.taxi_fare(meters) -> int       Services.tow_fee(spec, damaged) -> int
```

## Garagem: `Garage` (autoload)

```gdscript
Garage.add_vehicle(spec_id, custom, garage_id) -> int   # uid; entrega um veículo ao jogador
Garage.vehicles                 # uid, spec, custom, health, garage, state...
Garage.uid_of(vehicle) -> int   # 0 quando não é do jogador
Garage.capacity(garage_id) -> int
```

`state`: `&"stored"`, `&"out"` (na rua), `&"destroyed"`, `&"impounded"`.
O nó do veículo do jogador tem `player_owned = true` e o metadado `garage_uid`.

## Lojas

Emitir `Events.shop_requested(poi_id)` abre a loja certa para qualquer POI
(roupa, oficina, concessionária...). `Events.bank_requested`,
`property_requested`, `garage_requested` e `wardrobe_requested` abrem as telas
próprias. Se um atendente não existir perto do balcão, a economia põe um ponto
de atendimento próprio.

## Reputação (opcional)

Se existir uma classe `Reputation` com `static func price_factor(shop_id:
StringName) -> float`, as lojas a usam (1.0 = neutro).
