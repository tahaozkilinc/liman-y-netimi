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
	if absf(miktar) >= 1.0 and not sim.uzakta:
		_paralar.append({"m": ("+" if miktar > 0.0 else "") + Tema.para(miktar), "y": yer, "t": 0.0, "kotu": miktar < 0.0})


## Kantar cikisinda satilan malin tutari; altinda ton x fiyat.
func satis_ekle(s: Dictionary, ek: String) -> void:
	_paralar.append({"m": "+" + Tema.para(s["tutar"]), "y": s["yer"], "t": 0.0, "kotu": false, "ek": ek, "sure": 2.8})


func guncelle(dt: float) -> void:
	_t += dt
	for q in _bitenler:
		q["t"] += dt
	_bitenler = _bitenler.filter(func(q: Dictionary) -> bool: return q["t"] < BITIS_SN)
	for i in range(_paralar.size() - 1, -1, -1):
		_paralar[i]["t"] += dt
		if _paralar[i]["t"] > _paralar[i].get("sure", 1.9):
			_paralar.remove_at(i)
	queue_redraw()


## 0 sakin, 1 sabirsiz, 2 sinirli.
static func ruh_hali(g: Gemi) -> int:
	var e: Array = Veri.denge["sabir"]["uyari"]
	var s := g.sabir_orani()
	return 2 if s <= float(e[1]) else (1 if s <= float(e[0]) else 0)


func _stil(renk: Color, cizgi: Color) -> StyleBoxFlat:
	var k := [renk, cizgi]
	if not _kutu.has(k):
		_kutu[k] = Tema.kutu(renk, 10, cizgi)
	return _kutu[k]


## Cip cizer; satirlar: [[metin, boy, renk, kalin], ...]. Alt orta nokta p.
## Acil is etiketleri dokunulabilir: [Rect2, tank no ya da -1]
var acil := []
const BITIS_SN := 5.5
var _bitenler: Array = []


## Biten gelistirmenin yerinde, neyin degistigini yazar.
func is_bitti(g: Dictionary, metin: Array) -> void:
	_bitenler.append({"g": g, "m": metin, "sv": sim.gl.seviye[g["id"]], "t": 0.0})

var _son := Rect2()


func acil_bul(ekran: Vector2) -> int:
	var p := get_global_transform().affine_inverse() * ekran
	for a in acil:
		if a[0].grow(14.0).has_point(p):
			return a[1]
	return -2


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
	_son = r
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


## Suren isin ustunde sallanan anahtar ve dolan halka.
func _calisma_ciz(p: Vector2, oran: float) -> void:
	draw_circle(p, 46.0, Color(0.03, 0.08, 0.13, 0.92))
	draw_arc(p, 40.0, 0.0, TAU, 40, Color(1, 1, 1, 0.16), 7.0, true)
	draw_arc(p, 40.0, -PI / 2, -PI / 2 + TAU * clampf(oran, 0.0, 1.0), 40, Tema.UYARI, 7.0, true)
	draw_set_transform(p, 0.5 * sin(_t * 7.0), Vector2.ONE)
	draw_texture_rect(Tema.simge_doku("anahtar"), Rect2(-25, -25, 50, 50), false, Color.WHITE)
	draw_set_transform(Vector2.ZERO)


func _ekran(y: Vector3) -> Variant:
	var k := dunya.kamera
	if k.is_position_behind(y):
		return null
	var p := k.unproject_position(y)
	if not Rect2(Vector2(0, 0), size + Vector2(0, 60)).has_point(p):
		return null
	return p


func _draw() -> void:
	acil.clear()
	if dunya == null:
		return
	var uz := dunya.kamera.uzaklik
	# arsalar ve suren insaatlar
	var go := smoothstep(330.0, 480.0, uz)
	for b in Veri.harita["bolgeler"]:
		if b["acik"] or not b.has("gelistirme") or sim.bolge_acik(b["id"]) or sim.gl.insaat.has(b["gelistirme"]):
			continue
		if go < 0.02:
			break
		var p = _ekran(Veri.yer(Vector3(b["x"], b["y"], b["z"])))
		if p == null:
			continue
		var d := sim.gelistirme_durumu(b["gelistirme"])
		var alt: String
		var cizgi := Tema.CIZGI
		match d:
			"seviye":
				alt = "%s %d" % [tr("SEVIYE"), int(sim.gl.sonraki(b["gelistirme"])["sv"])]
			_:
				alt = Tema.para(sim.gl.sonraki(b["gelistirme"])["maliyet"])
				cizgi = Tema.IYI if d == "" else Tema.CIZGI
		_cip(p, [[tr(b["ad"]), 24, Color(Tema.YAZI, go), true], [alt, 21, Color(Tema.IYI if d == "" else Tema.SOLUK, go), false]],
			Color(Tema.ZEMIN, 0.72 * go), Color(cizgi, 0.8 * go), "gelistir" if d == "" or d == "para" else "kilit", Color(Tema.IYI if d == "" else Tema.UYARI, go))
	for id in sim.gl.insaat:
		var y: Array = sim.gl.tanim[id]["yer"]
		var i: Dictionary = sim.gl.insaat[id]
		var p = _ekran(Veri.yer(Vector3(y[0], y[1] + 10.0, y[2])))
		if p != null:
			_cip(p, [[tr(sim.gl.tanim[id]["ad"]), 24, Tema.YAZI, true], ["%s  %s" % [tr("INSAAT"), Tema.sure(i["sure"] - i["t"])], 22, Tema.UYARI, false]],
				Tema.ZEMIN, Tema.UYARI, "gelistir", Tema.UYARI, sim.gl.ilerleme(id), Tema.UYARI)
			_calisma_ciz(Vector2(p.x, _son.position.y - 62.0), sim.gl.ilerleme(id))
	# yeni biten isler: ne degisti
	for q in _bitenler:
		var y: Array = q["g"]["yer"]
		var p = _ekran(Veri.yer(Vector3(y[0], y[1] + 10.0, y[2])))
		if p != null:
			var u: float = q["t"] / BITIS_SN
			var a := smoothstep(0.0, 0.06, u) * smoothstep(1.0, 0.88, u)
			var s := [["%s  %s %d" % [tr(q["g"]["ad"]), tr("SV"), q["sv"]], 27, Color(Tema.YAZI, a), true]]
			for m: String in q["m"]:
				s.append([m, 32, Color(Tema.IYI, a), true])
			_cip(p - Vector2(0, 40.0 * (1.0 - pow(1.0 - minf(u * 3.0, 1.0), 3.0))), s, Color(Tema.ZEMIN, 0.92 * a), Color(Tema.IYI, a), "tamam", Color(Tema.IYI, a))
	# tirlar: yolda kalan, kantarda takilan ve kapidaki sira
	for h in sim.hatlar:
		for k in h.kamyonlar:
			if k.ariza > 0.0 or (k.ek > 0.0 and uz < 330.0):
				var y2 := h.yol.konum(k.s)
				var p = _ekran(Veri.yer(Vector3(y2.x, 6.5, y2.y)))
				if p != null:
					var kal: float = sim.olaylar.aktif["sure"] - sim.olaylar.aktif["t"] if k.ariza > 0.0 and k.ariza < 999.0 and not sim.olaylar.aktif.is_empty() else (0.0 if k.ariza > 0.0 else k.ek + float(Veri.ekipman["kamyon"]["tarti_sn"]) - k.t)
					var renk := Tema.KOTU if k.ariza > 0.0 else Tema.UYARI
					_cip(p, [[tr("KAMYON_ARIZA") if k.ariza > 0.0 else tr(k.ek_neden), 24, Tema.YAZI, true]] + ([[Tema.sure(kal), 22, renk, true]] if kal > 0.0 else []), Tema.ZEMIN, renk, "uyari", renk)
		var sira := h.sira()
		if sira.size() > 1 and uz < 420.0 and sira[0].ek <= 0.0 and h.arizali() == null:
			var y3 := h.yol.konum(sira[0].s)
			var p = _ekran(Veri.yer(Vector3(y3.x, 7.0, y3.y)))
			if p != null:
				var uzun: bool = sira[0].bekle > 40.0
				_cip(p, [[tr("TIR_SIRA").format([sira.size()]), 24, Tema.YAZI, true], [Tema.sure(sira[0].bekle), 22, Tema.UYARI if uzun else Tema.SOLUK, false]], Tema.ZEMIN, Tema.UYARI if uzun else Tema.CIZGI, "kamyon", Tema.UYARI if uzun else Tema.VURGU)
	# gemiler
	for gv in dunya.gemiler.values():
		var g: Gemi = gv.gemi
		var p = _ekran(gv.position + Vector3(0, 32 if g.dev() else 24, 0))
		if p == null:
			continue
		var y: Dictionary = Veri.yukler[g.yuk]
		var ust := [("%s: %s" % [tr("OZEL_GEMI"), g.ad]) if g.ozel else (("%s: %s" % [tr("IHRACAT_GEMISI"), g.ad]) if g.yukle else g.ad), 26, Tema.UYARI if g.ozel else Tema.YAZI, true]
		var kon := g.konteyner()
		if g.durum == Gemi.Durum.DEMIR:
			var v := 0.5 + 0.5 * sin(_t * 5.0)
			var s := g.sabir_orani()
			var ruh := ruh_hali(g)
			var rr: Color = [Tema.IYI, Tema.UYARI, Tema.KOTU][ruh]
			var alt: String = tr("DEMIR_ETIKET") if g.rihtim < 0 else tr("SIRA_ETIKET").format([g.rihtim + 1])
			if ruh > 0:
				alt = "%s  %s" % [tr("RUH_%d" % ruh), Tema.sure(g.sabir)]
			_cip(p, [ust, [alt, 23, rr if ruh > 0 else (Tema.UYARI if g.rihtim < 0 else Tema.SOLUK), ruh > 0]], Tema.ZEMIN,
				(rr if ruh > 0 else Tema.UYARI).lerp(Tema.CIZGI, v) if g.rihtim < 0 or ruh > 0 else Tema.CIZGI, "uyari" if ruh > 0 else "gemi", rr if ruh > 0 else Tema.UYARI, s, rr)
		elif g.kacti:
			_cip(p, [ust, [tr("KACTI_ETIKET"), 23, Tema.KOTU, true]], Tema.ZEMIN, Tema.KOTU, "uyari", Tema.KOTU)
		elif g.kizgin and g.durum == Gemi.Durum.KAPAMA:
			_cip(p, [ust, [tr("ROMORKOR_BEKLIYOR"), 23, Tema.KOTU, true]], Tema.ZEMIN, Tema.KOTU.lerp(Tema.UYARI, 0.5 + 0.5 * sin(_t * 6.0)), "uyari", Tema.KOTU, 1.0 - g.ilerleme(), Tema.KOTU)
		elif g.durum == Gemi.Durum.CALISMA:
			if uz > 170.0:
				_cip(p, [ust, ["%s  %s / %s %s" % [tr(y["ad"]), Tema.sayi(g.toplam() - g.kalan()), Tema.sayi(g.toplam()), tr("KUTU_KISA") if kon else "t"], 23, Tema.SOLUK, false]],
					Tema.ZEMIN, Tema.KOTU if g.gecen > g.serbest else Tema.CIZGI, "gemi", y["renk_c"], g.oran(), y["renk_c"])
		elif uz > 170.0:
			_cip(p, [ust, ["%s  %s %s" % [tr(y["ad"]), Tema.sayi(g.toplam()), tr("KUTU_KISA") if kon else "t"], 23, Tema.SOLUK, false]], Tema.ZEMIN, Tema.CIZGI, "gemi", y["renk_c"])
	if sim.sivi.acik and dunya.sivi:
		_sivi_ciz(uz)
	if sim.demiryolu.acik and uz < 620.0:
		for id in ["sivi", "kutu"]:
			var t: Dictionary = sim.demiryolu.katar[id]
			if t["durum"] != 2:
				continue
			var p = _ekran(Veri.yer(Vector3(t["x"] - sim.demiryolu.boy(t) * 0.5, 9, float(Veri.harita["demiryolu"]["ray_z"][id]))))
			if p != null:
				var kap := sim.demiryolu.kapasite(t)
				var y := sim.demiryolu.yuklu(t)
				var renk: Color = Veri.yukler[t["yuk"] if t["yuk"] != "" else "konteyner"]["renk_c"]
				_cip(p, [[tr("TREN_SIVI" if id == "sivi" else "TREN_KUTU"), 24, Tema.YAZI, true], ["%s / %s %s" % [Tema.sayi(y), Tema.sayi(kap), "t" if id == "sivi" else tr("KUTU_KISA")], 22, Tema.SOLUK, false]],
					Tema.ZEMIN, Tema.CIZGI, "tren", renk, y / kap, renk)
	# duran rihtimlar
	var ol := sim.olaylar
	if not ol.aktif.is_empty() and ol.aktif["rihtim"] >= 0 and ol.durma.has(ol.aktif["rihtim"]):
		var p = _ekran(dunya.vinc_yeri(ol.aktif["rihtim"]) + Vector3(0, 20, 0))
		if p != null:
			_cip(p, [[tr("OLAY_" + ol.aktif["tur"].to_upper()), 25, Tema.YAZI, true], [tr("OLAY_DURDU"), 22, Tema.KOTU, true]], Tema.ZEMIN,
				Tema.KOTU.lerp(Tema.UYARI, 0.5 + 0.5 * sin(_t * 6.0)), "uyari", Tema.KOTU)
	elif not ol.aktif.is_empty() and ol.aktif.has("bozuk"):
		var p = _ekran(dunya.bozuk_yeri(ol.aktif["bozuk"]) + Vector3(0, 9, 0))
		if p != null:
			_cip(p, [[tr("OLAY_" + ol.aktif["tur"].to_upper()), 25, Tema.YAZI, true], [tr("OLAY_DURDU"), 22, Tema.KOTU, true]], Tema.ZEMIN,
				Tema.KOTU.lerp(Tema.UYARI, 0.5 + 0.5 * sin(_t * 6.0)), "uyari", Tema.KOTU)
	# yanlis istiflenen sogutmali kutular
	if sim.konteyner.acik:
		var ko := sim.konteyner
		for q in ko.yanlislar():
			var p = _ekran(ko.yer_konum(q[0], q[1] + 1))
			if p != null:
				var v := 0.5 + 0.5 * sin(_t * 6.0)
				var kal := float(ko._d["bozulma_sn"]) - float(ko.yigin[q[0]][q[1]]["isi"])
				_cip(p, [[tr("ETIKET_ISINIYOR"), 24, Tema.YAZI, true], [Tema.sure(kal), 23, Tema.KOTU, true]], Tema.ZEMIN, Tema.KOTU.lerp(Tema.UYARI, v),
					"kar", Tema.KOTU, kal / float(ko._d["bozulma_sn"]), Tema.KOTU)
	for n in Veri.harita["rihtimlar"].size():
		if dunya.rihtim_acik(n):
			var p = _ekran(dunya.rihtim_yeri(n) + Vector3(0, 3, 0))
			if p != null:
				_cip(p + Vector2(0, sin(_t * 5.0) * 7.0), [[tr("RIHTIM_ETIKET").format([n + 1]), 30, Tema.YAZI, true]], Color(0.07, 0.36, 0.62, 0.95), Color(0.5, 0.85, 1.0))
	# kazanc yazilari
	for q in _paralar:
		var p = _ekran(Veri.yer(q["y"]))
		if p == null:
			continue
		var u: float = q["t"] / float(q.get("sure", 1.9))
		var a := smoothstep(0.0, 0.1, u) * smoothstep(1.0, 0.6, u)
		var b := 40
		var w := _k.get_string_size(q["m"], HORIZONTAL_ALIGNMENT_LEFT, -1, b).x
		var yer: Vector2 = p + Vector2(-w * 0.5, -30.0 - 110.0 * (1.0 - pow(1.0 - u, 2.0)))
		draw_string_outline(_k, yer, q["m"], HORIZONTAL_ALIGNMENT_LEFT, -1, b, 10, Color(0.02, 0.08, 0.05, a * 0.85))
		draw_string(_k, yer, q["m"], HORIZONTAL_ALIGNMENT_LEFT, -1, b, Color(1.0, 0.52, 0.42, a) if q["kotu"] else Color(0.55, 0.98, 0.60, a))
		if q.has("ek"):
			w = _k.get_string_size(q["ek"], HORIZONTAL_ALIGNMENT_LEFT, -1, 27).x
			yer = Vector2(p.x - w * 0.5, yer.y + 32.0)
			draw_string_outline(_k, yer, q["ek"], HORIZONTAL_ALIGNMENT_LEFT, -1, 27, 9, Color(0.02, 0.06, 0.10, a * 0.9))
			draw_string(_k, yer, q["ek"], HORIZONTAL_ALIGNMENT_LEFT, -1, 27, Color(1, 1, 1, a))
	_isaret_ciz()


## Sivi terminalinin acil isleri ve yikanan tanklar.
func _sivi_ciz(uz: float) -> void:
	var s := sim.sivi
	var h: Dictionary = Veri.harita["sivi"]
	var v := 0.5 + 0.5 * sin(_t * 6.0)
	for i in s.tanklar.size():
		var q: Dictionary = s.tanklar[i]
		var yanlis: bool = s.vana.get("tank", -1) == i
		if not yanlis and (q["yik"] <= 0.0 or uz > 480.0):
			continue
		var p = _ekran(Veri.yer(Vector3(h["tank"][i][0], float(h["boy"]) + 3.0, h["tank"][i][1])))
		if p == null:
			continue
		if yanlis:
			_cip(p, [[tr("ETIKET_VANA"), 25, Tema.YAZI, true], [tr("ETIKET_DOKUN"), 22, Tema.KOTU, true]], Tema.ZEMIN, Tema.KOTU.lerp(Tema.UYARI, v), "uyari", Tema.KOTU)
			acil.append([_son, i])
		else:
			_cip(p, [[tr("ETIKET_YIKAMA"), 23, Tema.YAZI, true], [Tema.sure(q["yik"]), 22, Tema.VURGU, false]], Tema.ZEMIN, Tema.CIZGI, "temizlik", Tema.VURGU, 1.0 - q["yik"] / maxf(s.temizlik_sn, 1.0), Tema.VURGU)
	if not s.sizinti.is_empty():
		var y: Array = h["sizinti"][s.sizinti["yer"]]
		var p = _ekran(Veri.yer(Vector3(y[0], 7.0, y[2])))
		if p != null:
			if s.onarim > 0.0:
				_cip(p, [[tr("ETIKET_ONARIM"), 24, Tema.YAZI, true], [Tema.sure(s.onarim), 22, Tema.UYARI, false]], Tema.ZEMIN, Tema.UYARI, "gelistir", Tema.UYARI, 1.0 - s.onarim / maxf(s.onarim_sn, 1.0), Tema.UYARI)
			else:
				var kal := maxf(0.0, float(s._d["sizinti"]["cevre_sn"]) - float(s.sizinti["t"]))
				_cip(p, [[tr("ETIKET_SIZINTI"), 25, Tema.YAZI, true], ["%s  %s" % [tr("ETIKET_DOKUN"), Tema.sure(kal)], 22, Tema.KOTU, true]], Tema.ZEMIN, Tema.KOTU.lerp(Tema.UYARI, v), "uyari", Tema.KOTU, kal / float(s._d["sizinti"]["cevre_sn"]), Tema.KOTU)
				acil.append([_son, -1])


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
