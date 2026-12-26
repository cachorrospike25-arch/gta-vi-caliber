class_name CharacterProfile
extends RefCounted
## Everything that makes one person look like themselves. Plain data: safe to
## save (to_dict/from_dict) and to generate from a seed.

## &"male" or &"female"
var body: StringName = &"male"
## Factor on the average height of the body (about 0.9 to 1.12).
var height: float = 1.0
## 0 thin, 0.5 average, 1 heavy.
var weight: float = 0.5
var muscle: float = 0.5
## 0 = young adult, 1 = elderly. Never a minor.
var age: float = 0.3
var face_seed: int = 0
## Fixed face features (name -> weight, see FaceMaker). Empty: from the seed.
var face: Dictionary = {}
var skin_tone: Color = Color(0.72, 0.53, 0.4)
var eye_color: Color = Color(0.2, 0.11, 0.05)
var hair_style: StringName = &"short"
var hair_color: Color = Color(0.12, 0.08, 0.06)
var facial_hair: StringName = &"none"
## Slot -> {"id": StringName, "color": Color}. Slots: top, bottom, shoes,
## outer, hat, glasses, bag. Missing slot means nothing worn there. Optional
## keys: "color_b" trim, "color_c" print or soles, "pattern" 0..9, "print".
var outfit: Dictionary = {}
## &"civilian", &"business", &"worker", &"beach", &"rural", &"police",
## &"medic", &"tactical", &"shopkeeper"
var role: StringName = &"civilian"


func to_dict() -> Dictionary:
	return {
		"body": body,
		"height": height,
		"weight": weight,
		"muscle": muscle,
		"age": age,
		"face_seed": face_seed,
		"face": face.duplicate(true),
		"skin_tone": skin_tone,
		"eye_color": eye_color,
		"hair_style": hair_style,
		"hair_color": hair_color,
		"facial_hair": facial_hair,
		"outfit": outfit.duplicate(true),
		"role": role,
	}


static func from_dict(data: Dictionary) -> CharacterProfile:
	var profile := CharacterProfile.new()
	for key: String in data:
		profile.set(key, data[key])
	return profile


## A copy that can be changed without touching the original.
func copy() -> CharacterProfile:
	return CharacterProfile.from_dict(to_dict())
