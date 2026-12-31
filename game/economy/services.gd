class_name Services
extends RefCounted
## Prices of what the island charges for: fines, care, towing.

const FINES: Array[int] = [0, 120, 350, 900, 2200, 5000]
const HOSPITAL_SHARE: float = 0.08
const HOSPITAL_MIN: int = 60
const HOSPITAL_MAX: int = 1500


static func fine_amount(level: int) -> int:
	return FINES[clampi(level, 0, FINES.size() - 1)]


## Charges the fine, in part when money is short. Returns what was paid.
static func pay_fine(level: int) -> int:
	return Economy.charge(fine_amount(level), "Multa da Guarda Civil")


static func hospital_fee() -> int:
	var share := roundi(Economy.balance() * HOSPITAL_SHARE)
	return mini(clampi(share, HOSPITAL_MIN, HOSPITAL_MAX), Economy.balance())


static func taxi_fare(meters: float) -> int:
	return 6 + roundi(meters / 1000.0 * 9.0)


static func tow_fee(spec: VehicleSpec, damaged: bool) -> int:
	var price := spec.price if spec != null else 10000
	return clampi(roundi(price * (0.03 if damaged else 0.012)), 90, 3000)


## Work of the workshop on a vehicle with this much health (0..100).
static func repair_cost(spec: VehicleSpec, health: float) -> int:
	var price := spec.price if spec != null else 10000
	return maxi(roundi(price * 0.05 * (1.0 - clampf(health, 0.0, 100.0) / 100.0)), 25)
