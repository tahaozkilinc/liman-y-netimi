class_name Radar
extends Control
## Yuvarlak mini harita: gemiler, kamyonlar, vinc ve kamera alani. Dokununca oraya gider.

signal git(yer: Vector3)

var sim: LimanSim
var dunya: Dunya
var _alan: Array
var _t := 0.0
var _doku: Texture2D = load(Veri.kaynak("res://assets/dokular/mini.png"))
var _yon := deg_to_rad(Veri.harita["kamera"]["yon"])
var _dolu := {}
var _daire: PackedVector2Array = []
var _uv: PackedVector2Array = []


func kur(s: LimanSim, d: Dunya) -> void:
	sim = s
	dunya = d
	_alan = Veri.uretim["mini"]
	custom_minimum_size = Vector2(290, 290)
	size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	resized.connect(_kur_daire)


## Kurulan bolgeleri mini haritaya isler.
func harita_yenile() -> void:
	var yeni := {}
	for b in Veri.harita["bolgeler"]:
		if not b["acik"] and sim.bolge_acik(b["id"]):
			yeni[b["id"]] = b["alan"].map(func(r: Array) -> Array: return Veri.yer_alan(r, Veri.BOLGE_BLOK[b["id"]]))
	if yeni.keys() == _dolu.keys():
		return
	_dolu = yeni
	var a: Image = load(Veri.kaynak("res://assets/dokular/mini.png")).get_image()
	var b: Image = load(Veri.kaynak("res://assets/dokular/mini_dolu.png")).get_image()
	a.clear_mipmaps()
	b.clear_mipmaps()
	b.convert(a.get_format())
	var k := a.get_width() / float(_alan[2])
	for id in _dolu:
		for r in _dolu[id]:
			var q := Rect2i(int((r[0] - _alan[0]) * k), int((r[1] - _alan[1]) * k), int((r[2] - r[0]) * k), int((r[3] - r[1]) * k))
			a.blit_rect(b, q, q.position)
	a.generate_mipmaps()
	_doku = ImageTexture.create_from_image(a)


func _kur_daire() -> void:
	_daire.clear()
	_uv.clear()
	for i in 56:
		var a := TAU * i / 56.0
		var q := Vector2(cos(a), sin(a))
		_daire.append(size * 0.5 + q * size.x * 0.5)
		# harita kameraya gore dondurulur (_yon)
		_uv.append(Vector2(0.5, 0.5) + q.rotated(-_yon) * 0.5)


func guncelle(dt: float) -> void:
	_t += dt
	queue_redraw()


func _nokta(y: Vector3) -> Vector2:
	var u := Vector2((y.x - _alan[0]) / _alan[2] - 0.5, (y.z - _alan[1]) / _alan[2] - 0.5)
	return size * 0.5 + u.rotated(_yon) * size.x


func _icinde(p: Vector2) -> bool:
	return p.distance_to(size * 0.5) < size.x * 0.5 - 8.0


func _draw() -> void:
	if _daire.is_empty() or dunya == null:
		return
	draw_colored_polygon(_daire, Color.WHITE, _uv, _doku)
	var m := size * 0.5
	var r := size.x * 0.5
	for i in [0.36, 0.70]:
		draw_arc(m, r * i, 0, TAU, 48, Color(0.4, 0.85, 1.0, 0.16), 2.0)
	# tarama isini
	var a := fmod(_t * 1.1, TAU)
	for i in 14:
		var b := a - i * 0.045
		draw_colored_polygon([m, m + Vector2(cos(b), sin(b)) * r, m + Vector2(cos(b - 0.047), sin(b - 0.047)) * r], Color(0.35, 0.9, 1.0, 0.16 * (1.0 - i / 14.0)))
	# kamera gorus alani
	var g := get_viewport_rect().size
	var kose: PackedVector2Array = []
	for q in [Vector2(0, 0), Vector2(g.x, 0), g, Vector2(0, g.y)]:
		var p := _nokta(dunya.kamera.zemin_noktasi(q))
		var f := p - m
		if f.length() > r - 3.0:
			p = m + f.normalized() * (r - 3.0)
		kose.append(p)
	kose.append(kose[0])
	draw_polyline(kose, Color(1, 1, 1, 0.8), 2.5)
	for h in sim.hatlar:
		for k in h.kamyonlar:
			var y := h.yol.konum(k.s)
			var p := _nokta(Veri.yer(Vector3(y.x, 0, y.y)))
			if _icinde(p):
				draw_circle(p, 3.6, Color(1.0, 0.85, 0.35))
	if sim.konteyner.acik:
		var ko := sim.konteyner
		for q in [[ko.tir_yol, ko.tirlar, Color(1.0, 0.85, 0.35)], [ko.halka, ko.cekiciler, Color(1.0, 0.62, 0.25)]]:
			for k in q[1]:
				var y: Vector2 = q[0].konum(k["s"])
				var p := _nokta(Veri.yer(Vector3(y.x, 0, y.y)))
				if _icinde(p):
					draw_circle(p, 3.6, q[2])
		for w in ko.vincler:
			var v := _nokta(Vector3(w["x"], 0, 8))
			if _icinde(v):
				draw_rect(Rect2(v - Vector2(5, 5), Vector2(10, 10)), Color(0.45, 0.80, 1.0))
	if sim.demiryolu.acik:
		for t in sim.demiryolu.katar:
			var k: Dictionary = sim.demiryolu.katar[t]
			if k["durum"] == 0:
				continue
			for i in k["n"]:
				var p := _nokta(Vector3(sim.demiryolu.vagon_x(k, i), 0, float(Veri.harita["demiryolu"]["ray_z"][t])))
				if _icinde(p):
					draw_circle(p, 3.6, Color(0.75, 0.90, 1.0))
	if dunya.derin:
		for w in dunya.derin.vincler():
			var v := _nokta(Veri.blok_t("derin") * (w.position + Vector3(8, 0, 0)))
			if _icinde(v):
				draw_rect(Rect2(v - Vector2(5, 5), Vector2(10, 10)), Color(0.45, 0.80, 1.0))
	if sim.sivi.acik:
		var s := sim.sivi
		if not s.vana.is_empty() or not s.sizinti.is_empty():
			var p := _nokta(Veri.yer(Vector3(-120, 0, -90)))
			var u := fmod(_t, 0.9) / 0.9
			draw_circle(p, 6.0, Tema.KOTU)
			draw_arc(p, 6.0 + 20.0 * u, 0, TAU, 24, Color(Tema.KOTU, 1.0 - u), 3.0)
	for isk in sim.iskeleler:
		if isk.acik:
			var v := _nokta(dunya.vinc_yeri(isk.no))
			draw_rect(Rect2(v - Vector2(5, 5), Vector2(10, 10)), Color(0.45, 0.80, 1.0))
	for gv in dunya.gemiler.values():
		var renk := Tema.UYARI if gv.gemi.durum == Gemi.Durum.DEMIR else Tema.IYI
		var p := _nokta(gv.position)
		if not _icinde(p):
			continue
		var on := (_nokta(gv.to_global(Vector3(0, 0, 45))) - p).normalized()
		var yan := on.orthogonal()
		draw_colored_polygon([p + on * 15.0, p + yan * 6.0 - on * 11.0, p - yan * 6.0 - on * 11.0], renk)
		if gv.gemi.durum == Gemi.Durum.DEMIR:
			var u := fmod(_t, 1.2) / 1.2
			draw_arc(p, 10.0 + 22.0 * u, 0, TAU, 24, Color(renk, 1.0 - u), 3.0)
	if dunya.yolcu and dunya.yolcu.gemi.visible:
		var gy: Node3D = dunya.yolcu.gemi
		var p := _nokta(gy.global_position)
		if _icinde(p):
			var on := (_nokta(gy.to_global(Vector3(0, 0, 45))) - p).normalized()
			var yan := on.orthogonal()
			draw_colored_polygon([p + on * 17.0, p + yan * 6.0 - on * 13.0, p - yan * 6.0 - on * 13.0], Color(0.95, 0.97, 1.0))
	draw_arc(m, r - 2.0, 0, TAU, 72, Tema.CIZGI, 5.0, true)


func _gui_input(o: InputEvent) -> void:
	if (o is InputEventMouseButton and o.button_index == MOUSE_BUTTON_LEFT and o.pressed) or (o is InputEventMouseMotion and o.button_mask & MOUSE_BUTTON_MASK_LEFT):
		var u: Vector2 = ((o.position - size * 0.5) / size.x).rotated(-_yon) + Vector2(0.5, 0.5)
		git.emit(Vector3(_alan[0] + u.x * _alan[2], 0, _alan[1] + u.y * _alan[2]))
		accept_event()
