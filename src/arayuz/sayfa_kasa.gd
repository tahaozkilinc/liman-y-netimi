class_name SayfaKasa
extends Sayfa
## Kasa defteri (bugun, son gunler) ve sirada acilacak yenilikler.

const KALEM := ["satis", "ihracat", "konteyner", "sivi", "demiryolu", "derin", "yolcu", "prim", "sozlesme", "odul", "cevrimdisi", "destek", "demuraj", "kira", "isletme", "olay", "ceza", "yatirim"]

var _bugun := {}
var _net: Label
var _grafik: GunGrafigi
var _sirada: VBoxContainer
var _sv: Label
var _xp: ProgressBar
var _xp_l: Label
var _son_sv := 0
var _itibar: ProgressBar
var _itibar_l: Label
var _itibar_n: Label


func _kur() -> void:
	var p := satir_kutusu()
	icerik.add_child(p)
	var v := Tema.kutu_sutun(8)
	p.add_child(v)
	var h := Tema.kutu_satir(12)
	v.add_child(h)
	h.add_child(Tema.simge("yildiz", 40, Tema.UYARI))
	_sv = Tema.yazi("", 34, Tema.YAZI, true)
	h.add_child(_sv)
	h.add_child(Tema.bosluk())
	_xp_l = Tema.yazi("", 26, Tema.SOLUK)
	h.add_child(_xp_l)
	_xp = Tema.cubuk(Tema.UYARI, 16)
	v.add_child(_xp)
	_sirada = Tema.kutu_sutun(4)
	v.add_child(_sirada)
	var pi := satir_kutusu()
	icerik.add_child(pi)
	var vi := Tema.kutu_sutun(6)
	pi.add_child(vi)
	var hi := Tema.kutu_satir(12)
	vi.add_child(hi)
	hi.add_child(Tema.simge("mudur", 40, Tema.VURGU))
	hi.add_child(Tema.yazi(tr("ITIBAR"), 34, Tema.YAZI, true))
	hi.add_child(Tema.bosluk())
	_itibar_l = Tema.yazi("", 30, Tema.YAZI, true)
	hi.add_child(_itibar_l)
	_itibar = Tema.cubuk(Tema.VURGU, 16)
	vi.add_child(_itibar)
	_itibar_n = Tema.yazi("", 26, Tema.SOLUK)
	_itibar_n.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vi.add_child(_itibar_n)
	var p2 := satir_kutusu()
	icerik.add_child(p2)
	var v2 := Tema.kutu_sutun(4)
	p2.add_child(v2)
	var h2 := Tema.kutu_satir(12)
	v2.add_child(h2)
	h2.add_child(Tema.yazi(tr("BUGUN"), 34, Tema.YAZI, true))
	h2.add_child(Tema.bosluk())
	_net = Tema.yazi("", 34, Tema.IYI, true)
	h2.add_child(_net)
	for k in KALEM:
		var q := Tema.kutu_satir(8)
		var a := Tema.yazi(tr("KASA_" + k.to_upper()), 28, Tema.SOLUK)
		a.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		q.add_child(a)
		var b := Tema.yazi("", 29, Tema.YAZI, true)
		q.add_child(b)
		v2.add_child(q)
		_bugun[k] = [q, b]
	var p3 := satir_kutusu()
	icerik.add_child(p3)
	var v3 := Tema.kutu_sutun(8)
	p3.add_child(v3)
	v3.add_child(Tema.yazi(tr("SON_GUNLER"), 34, Tema.YAZI, true))
	_grafik = GunGrafigi.new()
	_grafik.custom_minimum_size = Vector2(0, 210)
	v3.add_child(_grafik)


static func isletme_neti(d: Dictionary) -> float:
	var t := 0.0
	for k in d:
		if k != "yatirim":
			t += d[k]
	return t


func _tazele() -> void:
	_sag.text = Tema.para(sim.para)
	_itibar.value = sim.itibar / 100.0
	_itibar_l.text = "%s / 5" % Tema.sayi(sim.itibar / 20.0, 1)
	var c := sim.itibar_carpani() - 1.0
	_itibar_n.text = tr("ITIBAR_NOT").format([("+" if c >= 0.0 else "-") + Tema.yuzde(absf(c) * 100.0)]) + "\n" + tr("ITIBAR_GEMI").format([Tema.sayi(sim.biten_gemi), Tema.sayi(sim.kacan_gemi), Tema.sayi(sim.toplam_ton)])
	_sv.text = "%s %d" % [tr("LIMAN_SEVIYESI"), sim.liman_seviyesi]
	_xp.value = sim.xp_orani()
	var son := sim.sonraki_xp()
	_xp_l.text = "%s / %s XP" % [Tema.sayi(sim.xp), Tema.sayi(son)] if son < INF else "%s XP" % Tema.sayi(sim.xp)
	if _son_sv != sim.liman_seviyesi:
		_son_sv = sim.liman_seviyesi
		_temizle(_sirada)
		var ac: Array = Veri.seviyeler["acilan"]
		for sv in range(_son_sv + 1, mini(_son_sv + 4, ac.size() + 1)):
			var h := Tema.kutu_satir(10)
			h.add_child(Tema.simge(ac[sv - 1][0], 32, Tema.SOLUK))
			h.add_child(Tema.yazi("%s %d" % [tr("SEVIYE"), sv], 27, Tema.VURGU, true))
			var l := Tema.yazi(tr(ac[sv - 1][1]), 27, Tema.SOLUK)
			l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			l.clip_text = true
			h.add_child(l)
			_sirada.add_child(h)
	for k in KALEM:
		var t: float = sim.defter.get(k, 0.0)
		_bugun[k][0].visible = absf(t) >= 1.0
		_bugun[k][1].text = Tema.para(t)
		_bugun[k][1].add_theme_color_override("font_color", Tema.KOTU if t < 0.0 else Tema.IYI)
	var n := isletme_neti(sim.defter)
	_net.text = Tema.para(n)
	_net.add_theme_color_override("font_color", Tema.IYI if n >= 0.0 else Tema.KOTU)
	var d: Array = []
	for g in sim.gunler.slice(-7):
		d.append([int(g["gun"]) + 1, isletme_neti(g["kalem"])])
	d.append([sim.gecen_gun() + 1, n])
	_grafik.koy(d)


class GunGrafigi extends Control:
	var d: Array = []

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func koy(v: Array) -> void:
		d = v
		queue_redraw()

	func _draw() -> void:
		if d.is_empty():
			return
		var azami := 1.0
		for q in d:
			azami = maxf(azami, absf(q[1]))
		var n := maxi(d.size(), 5)
		var en := size.x / n
		var taban := size.y - 36.0
		var f := Tema.kalin()
		draw_line(Vector2(0, taban), Vector2(size.x, taban), Tema.CIZGI, 2.0)
		for i in d.size():
			var t: float = d[i][1]
			var b := maxf((taban - 40.0) * absf(t) / azami, 3.0)
			var r := Rect2(i * en + en * 0.2, taban - b, en * 0.6, b)
			var renk := Tema.KOTU if t < 0.0 else (Tema.VURGU if i < d.size() - 1 else Tema.IYI)
			draw_style_box(Tema.kutu(renk, 6), r)
			var m := kisa(t)
			var w := f.get_string_size(m, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x
			draw_string(f, Vector2(r.get_center().x - w * 0.5, r.position.y - 8), m, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Tema.YAZI)
			var a := "%s %d" % [tr("GUN"), d[i][0]]
			w = f.get_string_size(a, HORIZONTAL_ALIGNMENT_LEFT, -1, 23).x
			draw_string(f, Vector2(r.get_center().x - w * 0.5, size.y - 8), a, HORIZONTAL_ALIGNMENT_LEFT, -1, 23, Tema.SOLUK)

	static func kisa(x: float) -> String:
		var a := absf(x)
		var m := "$" + (Tema.sayi(a / 1.0e6, 2) + Tema.kisa_ek(true) if a >= 1.0e6 else (Tema.sayi(a / 1000.0) + Tema.kisa_ek(false) if a >= 1.0e4 else Tema.sayi(a)))
		return "-" + m if x < -0.5 else m
