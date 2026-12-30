class_name Acilis
extends Control
## Acilis animasyonu: amblem parca parca kurulur (deniz, vinc, yuk, inen konteyner), adi belirir, sonra oyuna acilir.
## Katmanlar araclar/logo.py ile uretilir. Telefonun acilis ekraninda yalniz pruva gorunur; animasyon oradan surer.

signal bitti

const SURE := 3.1              ## kurulma, sn
const KAPANIS := 0.5
const UFUK := 842.0 / 1024.0   ## amblemde su cizgisi
const GOK := [Color("0a1b2e"), Color("1d6288")]
const SU := [Color("0d3553"), Color("06121f")]

var _t := -0.12
var _k := -1.0                 ## kapanis suresi
var _kat := {}
var _isilti: GradientTexture2D
var _ad: String
var _alt: String
var _yazi: Font


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	for ad in ["vinc", "asili", "yuk", "pruva", "isik"]:
		_kat[ad] = load("res://assets/ikonlar/amblem_%s.png" % ad)
	var g := Gradient.new()
	g.set_color(0, Color(1.0, 0.78, 0.48, 0.55))
	g.set_color(1, Color(0.95, 0.65, 0.35, 0.0))
	_isilti = GradientTexture2D.new()
	_isilti.gradient = g
	_isilti.fill = GradientTexture2D.FILL_RADIAL
	_isilti.fill_from = Vector2(0.5, 0.5)
	_isilti.fill_to = Vector2(1.0, 0.5)
	_isilti.width = 256
	_isilti.height = 256
	_yazi = load("res://assets/fontlar/RobotoCondensed-Bold.ttf")


func _ready() -> void:
	_ad = tr("OYUN_ADI")
	_alt = tr("MENU_ALT")


func _gui_input(o: InputEvent) -> void:
	if (o is InputEventScreenTouch or o is InputEventMouseButton) and o.pressed and _k < 0.0 and _t > 0.3:
		_k = 0.0
	accept_event()


func _process(dt: float) -> void:
	_t += minf(dt, 0.05)
	if _k < 0.0 and _t > SURE:
		_k = 0.0
	if _k >= 0.0:
		_k += minf(dt, 0.05)
		modulate.a = 1.0 - smoothstep(0.0, KAPANIS, _k)
		if _k >= KAPANIS:
			bitti.emit()
			queue_free()
			return
	queue_redraw()


## [a, b] araliginda yumusak 0..1; sonda yavaslar.
func _u(a: float, b: float) -> float:
	return 1.0 - pow(1.0 - clampf((_t - a) / (b - a), 0.0, 1.0), 3.0)


func _draw() -> void:
	var en := size.x
	var boy := size.y
	var a := minf(en * 0.86, boy * 0.46)
	# yavas yaklasma
	var o := 1.0 + 0.035 * clampf(_t / (SURE + KAPANIS), 0.0, 1.0)
	var kose := Vector2((en - a * o) * 0.5, boy * 0.30 - a * 0.5 * o + a * 0.12)
	var ufuk := kose.y + a * o * UFUK
	var sahne := _u(0.0, 0.9)
	var gece := Color(0.063, 0.106, 0.157)
	_gecis(0.0, ufuk, gece.lerp(GOK[0], sahne), gece.lerp(GOK[1], sahne))
	var r := a * 0.95
	draw_texture_rect(_isilti, Rect2(en * 0.5 - r, ufuk - r * 1.15, 2.0 * r, 2.0 * r), false, Color(1, 1, 1, _u(0.2, 1.4)))
	var v := _u(0.35, 1.05)
	var y := _u(0.75, 1.3)
	var s := 1.0 - pow(1.0 - clampf((_t - 1.15) / 0.8, 0.0, 1.0), 2.0)
	_katman("asili", kose, a * o, Vector2(0, -0.075 * (1.0 - s)), y)
	_katman("vinc", kose, a * o, Vector2(0, -0.10 * (1.0 - v)), v)
	_katman("yuk", kose, a * o, Vector2(0, 0.13 * (1.0 - y)), minf(y * 3.0, 1.0))
	_katman("pruva", kose, a * o, Vector2(0, sin(maxf(_t, 0.0) * 1.7) * 0.003), 1.0)
	_gecis(ufuk, boy, gece.lerp(SU[0], sahne), gece.lerp(SU[1], sahne))
	var c := en * 0.5 * _u(0.05, 0.9)
	draw_rect(Rect2(en * 0.5 - c, ufuk - 2.0, 2.0 * c, 3.0), Color(0.61, 0.81, 0.90, 0.8))
	_katman("isik", kose, a * o, Vector2.ZERO, _u(0.4, 1.2) * (0.86 + 0.14 * sin(_t * 3.1)))
	# ad: harfler araliklarini acarak belirir
	var g := _u(1.45, 2.25)
	if g > 0.0:
		var by := int(minf(en * 0.125, 150.0))
		var ara := by * lerpf(0.02, 0.10, g)
		var top := -ara
		for h in _ad:
			top += _yazi.get_string_size(h, HORIZONTAL_ALIGNMENT_LEFT, -1, by).x + ara
		if top > en * 0.9:
			by = int(by * en * 0.9 / top)
			ara *= en * 0.9 / top
			top = en * 0.9
		var x := (en - top) * 0.5
		var ty := ufuk + a * 0.18 + by * 1.25
		for h in _ad:
			draw_string(_yazi, Vector2(x, ty), h, HORIZONTAL_ALIGNMENT_LEFT, -1, by, Color(0.96, 0.98, 1.0, g))
			x += _yazi.get_string_size(h, HORIZONTAL_ALIGNMENT_LEFT, -1, by).x + ara
		var l := en * 0.13 * _u(1.75, 2.4)
		draw_rect(Rect2(en * 0.5 - l, ty + by * 0.42, 2.0 * l, 5.0), Color(0.96, 0.68, 0.26))
		var f := _u(1.95, 2.6)
		var ab := int(by * 0.27)
		draw_string(_yazi, Vector2(0, ty + by * 0.42 + ab * 2.1), _alt, HORIZONTAL_ALIGNMENT_CENTER, en, ab, Color(0.68, 0.80, 0.89, f))


func _katman(ad: String, kose: Vector2, boy: float, kay: Vector2, sef: float) -> void:
	if sef > 0.0:
		draw_texture_rect(_kat[ad], Rect2(kose + kay * boy, Vector2(boy, boy)), false, Color(1, 1, 1, sef))


func _gecis(y0: float, y1: float, ust: Color, alt: Color) -> void:
	draw_polygon(PackedVector2Array([Vector2(0, y0), Vector2(size.x, y0), Vector2(size.x, y1), Vector2(0, y1)]), PackedColorArray([ust, ust, alt, alt]))
