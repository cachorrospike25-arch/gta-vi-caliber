class_name Layers
extends RefCounted
## Physics layer bit values. Every module uses these constants.

const WORLD: int = 1
const PLAYER: int = 2
const NPC: int = 4
const VEHICLE: int = 8
const INTERACTABLE: int = 16
const WATER: int = 32
const PROJECTILE: int = 64
const PROP: int = 128

const SOLID: int = WORLD | VEHICLE | PROP
const HITTABLE: int = WORLD | PLAYER | NPC | VEHICLE | PROP
