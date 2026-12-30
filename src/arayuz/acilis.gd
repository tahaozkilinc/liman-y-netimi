class_name Acilis
extends ColorRect
## Acilis ekrani: yalniz oyunun simgesi. Telefonun kendi acilis ekraniyla ayni durur, liman hazir olunca solar.
## Kapaliyken gecen sure hesaplanirken de gorunur; uzarsa altinda ilerleme cizgisi belirir.

signal bitti

const EN_AZ := 0.7
const KAPANIS := 0.35

var oran := 1.0             ## hazirlik, 0..1
var _t := 0.0
var _k := 0.0
var _simge: Texture2D = load("res://assets/ikonlar/acilis_3x.png")


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	color = Color(0.063, 0.106, 0.157)


func _process(dt: float) -> void:
	dt = minf(dt, 0.05)
	_t += dt
	if _t > EN_AZ and oran >= 1.0:
		_k += dt
		modulate.a = 1.0 - smoothstep(0.0, KAPANIS, _k)
		if _k >= KAPANIS:
			bitti.emit()
			queue_free()
			return
	queue_redraw()


func _draw() -> void:
	# telefonun acilis resmi 240 nokta genisliktedir; ayni buyuklukte cizilir
	var a := size.x * clampf(240.0 * DisplayServer.screen_get_scale() / DisplayServer.window_get_size().x, 0.3, 0.62)
	draw_texture_rect(_simge, Rect2((size - Vector2(a, a)) * 0.5, Vector2(a, a)), false)
	if _t > 0.6 and oran < 1.0:
		var y := size.y * 0.5 + a * 0.72
		var c := Rect2(size.x * 0.5 - a * 0.4, y, a * 0.8, 8.0)
		draw_rect(c, Color(1, 1, 1, 0.14))
		c.size.x *= oran
		draw_rect(c, Color(0.96, 0.68, 0.26))
