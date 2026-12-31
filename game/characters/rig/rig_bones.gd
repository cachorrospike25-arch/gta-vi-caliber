class_name RigBones
extends RefCounted
## Bone indices and the groups of bones the animation layers work on. The two
## bodies share one skeleton layout, so this is worked out once.

const HELPERS: Array[String] = ["thumb", "index", "middle", "ring", "pinky"]

static var _shared: RigBones

var hips := 0
var spine := 0
var middle := 0
var chest := 0
var neck := 0
var head := 0
var count := 0
## [with fingers, without fingers]
var all: Array[PackedInt32Array] = [PackedInt32Array(), PackedInt32Array()]
var lower: Array[PackedInt32Array] = [PackedInt32Array(), PackedInt32Array()]
var upper: Array[PackedInt32Array] = [PackedInt32Array(), PackedInt32Array()]
var fingers: Dictionary = {&"right": PackedInt32Array(), &"left": PackedInt32Array()}


static func of(skeleton: Skeleton3D) -> RigBones:
	if _shared == null:
		_shared = RigBones.new(skeleton)
	return _shared


func _init(skeleton: Skeleton3D) -> void:
	hips = skeleton.find_bone("hips")
	spine = skeleton.find_bone("spine1")
	middle = skeleton.find_bone("spine2")
	chest = skeleton.find_bone("chest")
	neck = skeleton.find_bone("neck")
	head = skeleton.find_bone("head")
	count = skeleton.get_bone_count()
	for i in count:
		var bone := skeleton.get_bone_name(i)
		var stem := bone.get_basename().trim_suffix("1").trim_suffix("2")
		var finger := stem in HELPERS
		var group := upper
		if stem in ["hips", "thigh", "shin", "foot", "toe"]:
			group = lower
		all[0].append(i)
		group[0].append(i)
		if finger:
			var side: PackedInt32Array = fingers[&"right" if bone.ends_with("R") else &"left"]
			side.append(i)
			fingers[&"right" if bone.ends_with("R") else &"left"] = side
		else:
			all[1].append(i)
			group[1].append(i)
