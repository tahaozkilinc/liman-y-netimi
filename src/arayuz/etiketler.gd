class_name Etiketler
extends Control
## 3D noktalara bagli 2D etiketler, para yazilari ve ogretici isareti.

var sim: LimanSim
var dunya: Dunya
var isaret: Callable = Callable()       ## ogretici hedefi: Vector3 dondurur ya da null
var alan := Rect2()                     ## etiketlerin rahatca durabilecegi ekran bolumu
var _paralar: Array[Dictionary] = []
var _t := 0.0
var _k: Font
var _n: Font
var _kutu := {}


func kur(s: LimanSim, d: Dunya) -> void:
	sim = s
	dunya = d
	_k = Tema.kalin()
	_n = Tema.ince()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func para_ekle(miktar: float, yer: Vector3) -> void:
	_paralar.append({"m": "+" + Tema.para(miktar), "y": yer, "t": 0.0})


func guncelle(dt: float) -> void:
	_t += dt
	for i in range(_paralar.size() - 1, -1, -1):
		_paralar[i]["t"] += dt
		if _paralar[i]["t"] > 1.9:
			_paralar.remove_at(i)
	queue_redraw()


func _stil(renk: Color, cizgi: Color) -> StyleBoxFlat:
	var k := [renk, cizgi]
	if not _kutu.has(k):
		_kutu[k] = Tema.kutu(renk, 10, cizgi)
	return _kutu[k]


## Cip cizer; satirlar: [[metin, boy, renk, kalin], ...]. Alt orta nokta p.
func _cip(p: Vector2, satirlar: Array, zemin: Color, cizgi: Color, simge := "", simge_renk := Color.WHITE, oran := -1.0, renk := Tema.VURGU) -> void:
	var en := 0.0
	var boy := 0.0
	for s in satirlar:
		en = maxf(en, (_k if s[3] else _n).get_string_size(s[0], HORIZONTAL_ALIGNMENT_LEFT, -1, s[1]).x)
		boy += s[1] * 1.18
	var sb := 34.0 if simge != "" else 0.0
	var r := Rect2(0, 0, en + 24.0 + (sb + 8.0 if sb > 0.0 else 0.0), boy + 12.0 + (12.0 if oran >= 0.0 else 0.0))
	r.position = Vector2(clampf(p.x - r.size.x * 0.5, 8.0, maxf(8.0, size.x - r.size.x - 8.0)), p.y - r.size.y - 12.0).round()
	p.x = clampf(p.x, r.position.x + 22.0, r.end.x - 22.0)
	draw_style_box(_stil(zemin, cizgi), r)
	draw_colored_polygon([Vector2(p.x - 9, r.end.y - 1), Vector2(p.x + 9, r.end.y - 1), Vector2(p.x, r.end.y + 10)], cizgi)
	var x := r.position.x + 12.0
	if sb > 0.0:
		draw_texture_rect(Tema.simge_doku(simge), Rect2(x, r.position.y + (r.size.y - sb) * 0.5, sb, sb), false, simge_renk)
		x += sb + 8.0
	var y := r.position.y + 6.0
	for s in satirlar:
		draw_string(_k if s[3] else _n, Vector2(x, y + s[1] * 0.93), s[0], HORIZONTAL_ALIGNMENT_LEFT, -1, s[1], s[2])
		y += s[1] * 1.18
	if oran >= 0.0:
		var c := Rect2(r.position.x + 12, r.end.y - 15, r.size.x - 24, 7)
		draw_rect(c, Color(0, 0, 0, 0.55))
		c.size.x *= clampf(oran, 0.0, 1.0)
		draw_rect(c, renk)


func _ekran(y: Vector3) -> Variant:
	var k := dunya.kamera
	if k.is_position_behind(y):
		return null
	var p := k.unproject_position(y)
	if not Rect2(Vector2(0, 0), size + Vector2(0, 60)).has_point(p):
		return null
	return p


func _draw() -> void:
	if dunya == null:
		return
	var uz := dunya.kamera.uzaklik
	# kilitli bolgeler
	var go := smoothstep(330.0, 480.0, uz)
	if go > 0.02:
		for b in Veri.harita["bolgeler"]:
			if b["acik"]:
				continue
			var p = _ekran(Vector3(b["x"], b["y"], b["z"]))
			if p != null:
				_cip(p, [[tr(b["ad"]), 24, Color(Tema.YAZI, go), true], [tr(b["not"]), 21, Color(Tema.SOLUK, go), false]],
					Color(Tema.ZEMIN, 0.80 * go), Color(Tema.CIZGI, 0.8 * go), "kilit", Color(Tema.UYARI, go))
	# gemiler
	for gv in dunya.gemiler.values():
		var g: Gemi = gv.gemi
		var p = _ekran(gv.position + Vector3(0, 24, 0))
		if p == null:
			continue
		var y: Dictionary = Veri.yukler[g.yuk]
		var ust := [g.ad, 26, Tema.YAZI, true]
		if g.durum == Gemi.Durum.DEMIR:
			var v := 0.5 + 0.5 * sin(_t * 5.0)
			_cip(p, [ust, [tr("DEMIR_ETIKET"), 23, Tema.UYARI, false]], Tema.ZEMIN, Tema.UYARI.lerp(Tema.CIZGI, v), "gemi", Tema.UYARI)
		elif g.durum == Gemi.Durum.CALISMA:
			if uz > 170.0:
				_cip(p, [ust, ["%s  %s / %s t" % [tr(y["ad"]), Tema.sayi(g.toplam() - g.kalan()), Tema.sayi(g.toplam())], 23, Tema.SOLUK, false]],
					Tema.ZEMIN, Tema.CIZGI, "gemi", y["renk_c"], g.oran(), y["renk_c"])
		elif uz > 170.0:
			_cip(p, [ust, ["%s  %s t" % [tr(y["ad"]), Tema.sayi(g.toplam())], 23, Tema.SOLUK, false]], Tema.ZEMIN, Tema.CIZGI, "gemi", y["renk_c"])
	if dunya.rihtim_acik():
		var p = _ekran(dunya.rihtim_yeri() + Vector3(0, 3, 0))
		if p != null:
			_cip(p + Vector2(0, sin(_t * 5.0) * 7.0), [[tr("RIHTIM_ETIKET"), 30, Tema.YAZI, true]], Color(0.07, 0.36, 0.62, 0.95), Color(0.5, 0.85, 1.0))
	# kazanc yazilari
	for q in _paralar:
		var p = _ekran(q["y"])
		if p == null:
			continue
		var u: float = q["t"] / 1.9
		var a := smoothstep(0.0, 0.1, u) * smoothstep(1.0, 0.6, u)
		var b := 40
		var w := _k.get_string_size(q["m"], HORIZONTAL_ALIGNMENT_LEFT, -1, b).x
		var yer: Vector2 = p + Vector2(-w * 0.5, -30.0 - 110.0 * (1.0 - pow(1.0 - u, 2.0)))
		draw_string_outline(_k, yer, q["m"], HORIZONTAL_ALIGNMENT_LEFT, -1, b, 10, Color(0.02, 0.08, 0.05, a * 0.85))
		draw_string(_k, yer, q["m"], HORIZONTAL_ALIGNMENT_LEFT, -1, b, Color(0.55, 0.98, 0.60, a))
	_isaret_ciz()


## Ogretici oku: hedef ekrandaysa ustunde ziplar, disaridaysa kenardan yon gosterir.
func _isaret_ciz() -> void:
	if not isaret.is_valid():
		return
	var h = isaret.call()
	if h == null:
		return
	var k := dunya.kamera
	var p := k.unproject_position(h)
	var ic := alan.grow(-70.0)
	if ic.size.x <= 0.0 or ic.size.y <= 0.0:
		return
	var yon := Vector2.DOWN
	var zip := absf(sin(_t * 4.2)) * 26.0
	if ic.has_point(p):
		p += Vector2(0, -26.0 - zip)
	else:
		var m := ic.get_center()
		yon = (p - m).normalized()
		var o := INF
		if absf(yon.x) > 0.001:
			o = minf(o, ic.size.x * 0.5 / absf(yon.x))
		if absf(yon.y) > 0.001:
			o = minf(o, ic.size.y * 0.5 / absf(yon.y))
		p = m + yon * (o - zip * 0.6)
	draw_set_transform(p, yon.angle() - PI / 2, Vector2.ONE)
	draw_colored_polygon([Vector2(-44, -58), Vector2(44, -58), Vector2(0, 8)], Color(0.02, 0.06, 0.10, 0.75))
	draw_colored_polygon([Vector2(-33, -51), Vector2(33, -51), Vector2(0, -2)], Color(1.0, 0.80, 0.25))
	draw_set_transform(Vector2.ZERO)
