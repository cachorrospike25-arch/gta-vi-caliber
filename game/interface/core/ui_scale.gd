class_name UiScale
extends RefCounted
## How large the interface is drawn. The layout unit is one pixel at 1080p.
## Small windows get a bonus so that text stays readable, and the canvas
## never shrinks under MIN_CANVAS, the size every screen is laid out for.

const MIN_CANVAS := Vector2(1600.0, 900.0)
const SMALL_BONUS: float = 1.2


## Factor for a window, before the player's own preference.
static func automatic(window: Vector2) -> float:
	return remap(clampf(window.y, 720.0, 1080.0), 720.0, 1080.0, SMALL_BONUS, 1.0)


## preference: 0.8 .. 1.3 from the settings.
static func factor(window: Vector2, preference: float) -> float:
	var base := Vector2(1920.0, 1080.0)
	var plain := window / minf(window.x / base.x, window.y / base.y)
	var limit := minf(plain.x / MIN_CANVAS.x, plain.y / MIN_CANVAS.y)
	return clampf(automatic(window) * preference, 0.75, maxf(limit, 1.0))


static func apply(window: Window) -> void:
	var wanted := factor(Vector2(window.size), float(UiPrefs.read(&"ui_scale")))
	if not is_equal_approx(window.content_scale_factor, wanted):
		window.content_scale_factor = wanted
	var pixels := window.get_screen_transform().get_scale().x
	# The HUD may be drawn larger than the rest: rasterise letters for it.
	var hud := maxf(float(Settings.value(&"hud_scale")), 1.0)
	window.oversampling_override = pixels * hud if hud > 1.01 else 0.0
	UiTheme.set_pixel_size(1.0 / maxf(pixels, 0.01))
