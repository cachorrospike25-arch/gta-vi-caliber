class_name DentMath
extends RefCounted
## Pure rules for body damage: where a crash lands, how deep it goes and what
## it breaks. Points are in vehicle space (front = -Z), dents are xyz + depth.

const MAX_DENTS: int = 6
const MERGE_RADIUS: float = 0.55
const MAX_DEPTH: float = 0.34


## Point on the body box hit when the velocity changes by `change` (local).
static func impact_point(change: Vector3, size: Vector3) -> Vector3:
	var way := -change
	way.y *= 0.25
	if way.length() < 0.001:
		return Vector3(0.0, size.y * 0.4, -size.z * 0.5)
	way = way.normalized()
	var half := size * 0.5
	var reach := INF
	for axis in 3:
		if absf(way[axis]) > 0.001:
			reach = minf(reach, half[axis] / absf(way[axis]))
	var point := way * reach
	point.y = clampf(point.y + size.y * 0.42, size.y * 0.25, size.y * 0.8)
	return point


## Depth in metres for a velocity change in m/s.
static func depth_for(change: float) -> float:
	return clampf((change - 2.0) * 0.024, 0.015, MAX_DEPTH)


## Adds an impact: deepens a close dent, uses a free slot or replaces the
## shallowest. Returns a new list.
static func add_dent(dents: Array[Vector4], point: Vector3, depth: float) -> Array[Vector4]:
	var result := dents.duplicate()
	var weakest := 0
	for i in result.size():
		var at := Vector3(result[i].x, result[i].y, result[i].z)
		if at.distance_to(point) < MERGE_RADIUS:
			var middle := at.lerp(point, 0.35)
			var deeper := minf(result[i].w + depth * 0.7, MAX_DEPTH)
			result[i] = Vector4(middle.x, middle.y, middle.z, deeper)
			return result
		if result[i].w < result[weakest].w:
			weakest = i
	var fresh := Vector4(point.x, point.y, point.z, depth)
	if result.size() < MAX_DENTS:
		result.append(fresh)
	elif result[weakest].w < depth:
		result[weakest] = fresh
	return result


## Index into (front-left, front-right, rear-left, rear-right), -1 for none.
static func lamp_at(point: Vector3, size: Vector3) -> int:
	if absf(point.z) < size.z * 0.38:
		return -1
	var corner := 0 if point.z < 0.0 else 2
	if absf(point.x) < size.x * 0.12:
		return -1
	return corner + (1 if point.x > 0.0 else 0)


## Panel -> how much a crash of `change` m/s loosens it (0..1).
static func loosened(point: Vector3, size: Vector3, change: float) -> Dictionary:
	var result: Dictionary = {}
	var share := clampf((change - 4.0) * 0.075, 0.0, 0.8)
	if share <= 0.0:
		return result
	var ahead := -point.z / (size.z * 0.5)
	if ahead > 0.6:
		result[&"bumper_f"] = share
		result[&"bonnet"] = share * 0.8
	elif ahead < -0.6:
		result[&"bumper_r"] = share
		result[&"boot"] = share * 0.75
	if absf(ahead) < 0.55 and absf(point.x) > size.x * 0.3:
		var side := "r" if point.x > 0.0 else "l"
		result[StringName("door_%s%s" % ["f" if ahead > -0.05 else "r", side])] = share
	return result


## Health lost in a crash.
static func crash_cost(change: float, threshold: float) -> float:
	if change <= threshold:
		return 0.0
	return pow(change - threshold, 1.2) * 2.0
