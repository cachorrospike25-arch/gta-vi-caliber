class_name PlayerTuning
extends RefCounted
## Every number that defines how the player feels, in one place.
## Metres, seconds, radians. docs/modules/gameplay.md lists what the scripted
## playtest measures with these values.

# --- ground ---
const WALK_SPEED: float = 1.8
const JOG_SPEED: float = 4.4
const SPRINT_SPEED: float = 7.4
const CROUCH_SPEED: float = 2.1
const AIM_SPEED: float = 2.3
## Pushing off is strong from a standstill and fades toward full sprint.
const ACCEL_SLOW: float = 22.0
const ACCEL_FAST: float = 8.0
const DECELERATION: float = 23.0
## Turning on the spot versus leaning into a curve at full sprint (rad/s).
const TURN_SLOW: float = 12.5
const TURN_FAST: float = 4.6
## Sharper reversals than this brake first, then push off the other way.
const PIVOT_ANGLE: float = 2.35
## Analog stick deflection where walking becomes jogging.
const JOG_DEFLECTION: float = 0.62

# --- body ---
const RADIUS: float = 0.3
const STAND_HEIGHT: float = 1.8
const CROUCH_HEIGHT: float = 1.15
const STEP_HEIGHT: float = 0.42
const FLOOR_ANGLE: float = deg_to_rad(47.0)
const SNAP_LENGTH: float = 0.45

# --- air ---
const JUMP_HEIGHT: float = 1.08
const RISE_GRAVITY: float = 13.5
const FALL_GRAVITY: float = 19.0
## Extra pull while rising with the button already released.
const CUT_GRAVITY: float = 26.0
const TERMINAL_SPEED: float = 48.0
const AIR_ACCEL: float = 7.5
const COYOTE_TIME: float = 0.12
const JUMP_BUFFER: float = 0.14
const SAFE_FALL: float = 4.2
const LETHAL_FALL: float = 17.0
## Falls longer than this knock the player over on landing.
const TUMBLE_FALL: float = 7.0

# --- slopes ---
const SLIDE_ACCEL: float = 11.0
const SLIDE_MAX_SPEED: float = 13.0

# --- vault, mantle, ladder ---
const VAULT_MIN: float = 0.45
const VAULT_MAX: float = 1.3
const MANTLE_MAX: float = 2.25
const LEDGE_REACH: float = 0.85
const CLIMB_SPEED: float = 2.4

# --- water ---
## Feet to waterline when floating upright.
const FLOAT_DEPTH: float = 1.42
const SWIM_ENTER_DEPTH: float = 1.36
const SWIM_EXIT_DEPTH: float = 1.2
const SWIM_SPEED: float = 2.1
const SWIM_SPRINT: float = 3.6
const DIVE_SPEED: float = 2.4
const SWIM_ACCEL: float = 5.0
const BREATH_SECONDS: float = 40.0
const DIVE_KIT_BREATH: float = 260.0
const DROWN_DAMAGE: float = 14.0

# --- stamina (0..100) ---
const STAMINA_MAX: float = 100.0
const SPRINT_COST: float = 7.0
const JUMP_COST: float = 5.0
const DODGE_COST: float = 15.0
const HEAVY_COST: float = 12.0
const STAMINA_REGEN: float = 18.0
const STAMINA_DELAY: float = 0.9
## After running dry, sprinting needs this much back first.
const STAMINA_RECOVER: float = 22.0

# --- health ---
const REGEN_DELAY: float = 6.0
const REGEN_RATE: float = 3.0
## Health comes back on its own only up to this share of the maximum.
const REGEN_SHARE: float = 1.0 / 3.0
const ARMOR_SHARE: float = 0.65
const LOW_HEALTH: float = 0.35

# --- vehicles ---
const VEHICLE_RANGE: float = 3.8
## Leaving faster than this (m/s) ends in a tumble.
const TUMBLE_SPEED: float = 5.0
const KNOCK_SPEED: float = 3.6
const KNOCK_DAMAGE: float = 3.3

# --- downed ---
const DOWNED_SECONDS: float = 4.5
const HOSPITAL_FEE: int = 250
