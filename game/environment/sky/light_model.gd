class_name LightModel
extends RefCounted
## Turns hour + weather into every light value of the frame (pure math, no
## nodes). Hues come from the simulated atmosphere (AtmosphereTable); levels
## are art directed so that exposure stays close to 1 all day and lamps, neon
## and headlights authored by other modules keep one brightness.

## Sun elevation (degrees) -> mean radiance of the clear sky.
const SKY_LEVEL: Array[Vector2] = [
	Vector2(-18.0, 0.0),
	Vector2(-13.0, 0.0012),
	Vector2(-10.0, 0.0045),
	Vector2(-8.0, 0.0095),
	Vector2(-6.0, 0.019),
	Vector2(-4.0, 0.036),
	Vector2(-2.0, 0.062),
	Vector2(0.0, 0.092),
	Vector2(3.0, 0.125),
	Vector2(6.0, 0.15),
	Vector2(12.0, 0.185),
	Vector2(25.0, 0.225),
	Vector2(45.0, 0.255),
	Vector2(90.0, 0.27),
]
## Sun elevation -> light energy on a surface that faces the sun.
const SUN_LEVEL: Array[Vector2] = [
	Vector2(-0.9, 0.0),
	Vector2(0.0, 0.14),
	Vector2(1.0, 0.42),
	Vector2(3.0, 0.9),
	Vector2(6.0, 1.3),
	Vector2(10.0, 1.6),
	Vector2(20.0, 1.9),
	Vector2(35.0, 2.1),
	Vector2(90.0, 2.2),
]
## Sun elevation -> light energy at cloud height (lit from below at dusk).
const CLOUD_LEVEL: Array[Vector2] = [
	Vector2(-4.5, 0.0),
	Vector2(-3.0, 0.1),
	Vector2(-2.0, 0.3),
	Vector2(-1.0, 0.62),
	Vector2(0.0, 0.9),
	Vector2(3.0, 1.3),
	Vector2(10.0, 1.8),
	Vector2(25.0, 2.1),
	Vector2(90.0, 2.25),
]
const MOON_LEVEL: float = 0.17
const MOON_SKY_LEVEL: float = 0.0125
## Linear light. Moonlight is grey; the blue is how night vision feels.
const MOON_TINT := Vector3(0.52, 0.76, 1.35)
const NIGHT_GLOW := Vector3(0.0021, 0.0034, 0.0066)
const LUMA := Vector3(0.2126, 0.7152, 0.0722)

var sun_direction := Vector3.UP
var sun_elevation: float = 90.0
## Linear colour multiplied by energy; zero when below the horizon.
var sun_light := Vector3.ONE
var moon_direction := Vector3.UP
var moon_phase: float = 1.0
var moon_light := Vector3.ZERO
## The stronger of both at cloud height.
var cloud_light := Vector3.ONE
var cloud_light_direction := Vector3.UP
var sky_level: float = 0.25
var moon_sky_level: float = 0.0
## Mean colour of the clear sky and of the haze at the horizon (radiance).
var sky_color := Vector3.ONE
var horizon_color := Vector3.ONE
## 0 day .. 1 night, for windows and lamps.
var night: float = 0.0
## 0 .. 1 how golden the light is.
var golden: float = 0.0
var exposure: float = 1.0
var saturation: float = 1.0
var contrast: float = 1.0
var fog_density: float = 0.0001
var volumetric_density: float = 0.0
## Share of direct light that gets through the clouds.
var direct_share: float = 1.0
## Atmosphere atlas: tile a, tile b, blend.
var sun_slice := Vector3.ZERO
var moon_slice := Vector3.ZERO


## `gap` 0..1: cloud currently in front of the sun (slow noise from the rig).
func update(hour: float, day: int, clouds: float, rain: float, fog: float, gap: float) -> void:
	sun_direction = SunPath.sun_direction(hour)
	sun_elevation = SunPath.elevation(sun_direction)
	moon_direction = SunPath.moon_direction(hour, day)
	moon_phase = SunPath.moon_phase(hour, day)
	var moon_elevation := SunPath.elevation(moon_direction)
	sun_slice = slice_at(sun_elevation)
	moon_slice = slice_at(moon_elevation)
	night = night_at(hour)
	golden = smoothstep(-3.0, 2.0, sun_elevation) * (1.0 - smoothstep(7.0, 24.0, sun_elevation))
	_update_direct(clouds, fog, gap, moon_elevation)
	_update_sky(clouds)
	_update_grade(clouds, rain, fog)


func _update_direct(clouds: float, fog: float, gap: float, moon_elevation: float) -> void:
	var veil := smoothstep(0.5, 0.97, clouds)
	var broken := gap * smoothstep(0.12, 0.5, clouds) * 0.75
	direct_share = (1.0 - veil) * (1.0 - broken) * (1.0 - fog * 0.8)
	# Under 1.5 degrees the simulated disc is pure red and nearly black.
	var hue_slice := slice_at(maxf(sun_elevation, 1.5))
	var sun_hue := soften(unit_luma(sample(AtmosphereTable.SUN, hue_slice)), 0.16)
	sun_light = sun_hue * curve(SUN_LEVEL, sun_elevation) * direct_share
	var dark := 1.0 - smoothstep(-7.0, -2.5, sun_elevation)
	var up := smoothstep(-1.0, 7.0, moon_elevation)
	var moon_level := MOON_LEVEL * dark * up * (0.35 + 0.65 * moon_phase)
	moon_light = unit_luma(MOON_TINT) * moon_level * direct_share
	moon_sky_level = MOON_SKY_LEVEL * dark * up * (0.3 + 0.7 * moon_phase)
	var cloud_slice := slice_at(maxf(sun_elevation, -0.5))
	var hue := soften(unit_luma(sample(AtmosphereTable.CLOUD_SUN, cloud_slice)), 0.14)
	var by_sun := hue * curve(CLOUD_LEVEL, sun_elevation)
	var by_moon := unit_luma(MOON_TINT) * moon_level * 0.85
	var sun_wins := by_sun.dot(LUMA) >= by_moon.dot(LUMA)
	cloud_light = by_sun if sun_wins else by_moon
	cloud_light_direction = sun_direction if sun_wins else moon_direction


func _update_sky(clouds: float) -> void:
	sky_level = curve(SKY_LEVEL, sun_elevation)
	var by_sun := unit_luma(sample(AtmosphereTable.SKY, sun_slice)) * sky_level
	var by_moon := unit_luma(sample(AtmosphereTable.SKY, moon_slice)) * moon_sky_level
	sky_color = by_sun + by_moon + NIGHT_GLOW
	horizon_color = sample(AtmosphereTable.HORIZON, sun_slice) * sky_level
	horizon_color += sample(AtmosphereTable.HORIZON, moon_slice) * moon_sky_level + NIGHT_GLOW
	var grey := horizon_color.dot(LUMA) * lerpf(1.0, 0.75, clouds)
	horizon_color = horizon_color.lerp(Vector3.ONE * grey, smoothstep(0.4, 1.0, clouds) * 0.8)


func _update_grade(clouds: float, rain: float, fog: float) -> void:
	var overcast := smoothstep(0.5, 1.0, clouds)
	exposure = lerpf(1.0, 1.22, night) + 0.12 * golden
	exposure *= 1.0 + overcast * (0.38 + 0.1 * rain) * (1.0 - night)
	saturation = 1.12 + 0.08 * golden - 0.16 * overcast * (1.0 - night) - 0.14 * fog
	contrast = 1.04 + 0.03 * golden - 0.05 * fog
	fog_density = 0.000105 + 0.00006 * clouds + 0.0010 * rain * rain + 0.00005 * golden
	fog_density += 0.0135 * fog * fog
	volumetric_density = 0.0014 + 0.0035 * golden + 0.0045 * night
	volumetric_density += 0.013 * rain + 0.03 * fog


## 0 day .. 1 night. Lamps come on while the sun sets, not after it is dark.
static func night_at(hour: float) -> float:
	return 1.0 - smoothstep(-6.5, 1.5, SunPath.elevation(SunPath.sun_direction(hour)))


## Atlas tiles for an elevation: index a, index b, blend 0..1.
static func slice_at(elevation: float) -> Vector3:
	var table := AtmosphereTable.ELEVATIONS
	if elevation <= table[0]:
		return Vector3(0.0, 0.0, 0.0)
	for i in range(1, table.size()):
		if elevation <= table[i]:
			var blend := (elevation - table[i - 1]) / maxf(table[i] - table[i - 1], 0.001)
			return Vector3(i - 1, i, blend)
	return Vector3(table.size() - 1, table.size() - 1, 0.0)


static func sample(table: Array[Vector3], slice: Vector3) -> Vector3:
	return table[int(slice.x)].lerp(table[int(slice.y)], slice.z)


## Piecewise linear lookup; points are sorted by x.
static func curve(points: Array[Vector2], x: float) -> float:
	if x <= points[0].x:
		return points[0].y
	for i in range(1, points.size()):
		if x <= points[i].x:
			var from := points[i - 1]
			return lerpf(from.y, points[i].y, (x - from.x) / (points[i].x - from.x))
	return points[points.size() - 1].y


## Same hue with luminance 1 (white when there is no light at all).
static func unit_luma(color: Vector3) -> Vector3:
	var level := color.dot(LUMA)
	return Vector3.ONE if level < 1e-9 else color / level


## Pulls a luminance-1 hue toward white.
static func soften(hue: Vector3, amount: float) -> Vector3:
	return hue.lerp(Vector3.ONE, amount)


## Godot light colours are sRGB with a separate energy.
static func to_light_color(light: Vector3) -> Color:
	var peak := maxf(maxf(light.x, light.y), light.z)
	if peak <= 0.0:
		return Color.WHITE
	return Color(light.x / peak, light.y / peak, light.z / peak).linear_to_srgb()


static func to_light_energy(light: Vector3) -> float:
	return maxf(maxf(light.x, light.y), light.z)
