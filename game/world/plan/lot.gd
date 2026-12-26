class_name Lot
extends RefCounted
## A piece of land with one building on it. The frame `xf` stands in the
## middle of the street front at pavement height: x to the right as seen from
## the street, y up, z toward the street. The lot reaches from z = 0 to
## z = -depth.

var xf: Transform3D
var width: float = 10.0
var depth: float = 20.0
var style: StringName = &"midtown"
var archetype: StringName = &""
## Look number; neighbours always get different ones.
var look: int = 0
var random_seed: int = 0
## Streets beside the lot (right and left as seen from the front street).
var street_right: bool = false
var street_left: bool = false
var street_back: bool = false
## Neighbouring walls touch this lot's sides (no windows there).
var party_right: bool = false
var party_left: bool = false
## Catalog entry when this lot belongs to a point of interest.
var poi: Dictionary = {}


## World rectangle covered by the lot (grid-aligned lots only).
func rect() -> Rect2:
	var a := xf * Vector3(-width * 0.5, 0.0, 0.0)
	var b := xf * Vector3(width * 0.5, 0.0, -depth)
	return Rect2(Vector2(a.x, a.z), Vector2.ZERO).expand(Vector2(b.x, b.z))


## Random stream for this lot; `channel` keeps independent decisions apart.
func rng(channel: int = 0) -> RandomNumberGenerator:
	var result := RandomNumberGenerator.new()
	result.seed = random_seed * 7919 + channel * 104729
	return result


func facing() -> Vector3:
	return xf.basis.z
