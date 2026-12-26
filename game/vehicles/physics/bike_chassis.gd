class_name BikeChassis
extends Chassis
## Two wheels in line. Tyre and spring forces never tip the bike over; Bike
## holds the lean on its own.


func _link_axles() -> void:
	pass


func _push(wheel: WheelPoint, force: Vector3, arm: Vector3, up: Vector3) -> void:
	var ahead := -body.global_basis.z
	var base := body.global_basis * body.center_of_mass
	var lever := ahead * arm.dot(ahead)
	var drive := ahead * force.dot(ahead)
	body.apply_force(force - drive, base + lever)
	body.apply_force(drive, base + lever + up * arm.dot(up) * PITCH_SHARE)
	body.apply_force(wheel.normal * wheel.load, base + lever)
