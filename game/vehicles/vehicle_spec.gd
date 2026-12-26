class_name VehicleSpec
extends RefCounted
## Data for one vehicle model. All brands and names are fictional.

var id: StringName
var brand: String
var model_name: String
## &"compact", &"sedan", &"suv", &"pickup", &"sport", &"super", &"luxury",
## &"classic", &"moto_sport", &"moto_urban", &"truck", &"van", &"bus",
## &"taxi", &"police", &"ambulance", &"service", &"boat"
var category: StringName
var price: int = 10000
## m/s
var top_speed: float = 40.0
## m/s^2 from standstill
var acceleration: float = 5.0
var braking: float = 9.0
var grip: float = 1.0
var mass: float = 1300.0
var max_steer: float = 0.6
## &"rear", &"front", &"all"
var drive: StringName = &"front"
var seats: int = 4
var size: Vector3 = Vector3(1.8, 1.45, 4.3)
## Relative chance in ambient traffic; 0 = never.
var traffic_weight: float = 1.0
## Regions' wealth range where traffic uses it.
var wealth_range: Vector2 = Vector2(0.0, 1.0)
var colors: Array[Color] = [Color.WHITE]
## Module-private build parameters (scene path, wheel positions, sounds).
var build: Dictionary = {}


func full_name() -> String:
	return "%s %s" % [brand, model_name]
