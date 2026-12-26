class_name WheelPoint
extends RefCounted
## State of one wheel between ticks. Filled by Chassis.

var rest: Vector3
var radius: float
var front: bool
var driven: bool
## Share of the static weight and the spring made for it.
var static_load: float = 3000.0
var spring: float = 30000.0
var damper_in: float = 2000.0
var damper_out: float = 3000.0

var grounded: bool = false
## Metres the spring is pressed in; `droop` at rest on level ground.
var press: float = 0.0
var load: float = 0.0
var contact: Vector3
var normal: Vector3 = Vector3.UP
var ground: StringName = &"asphalt"
var collider: Object = null
## Radians, + left.
var steer: float = 0.0
var spin: float = 0.0
var spin_speed: float = 0.0
## 0 rolling, 1 fully sliding: skid sound, smoke and marks.
var slide: float = 0.0
## Centre height above the body's ground plane, for the visual.
var height: float = 0.0
