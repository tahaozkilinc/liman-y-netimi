class_name SayfaHedef
extends Sayfa
## Gunluk gorevler, haftanin gemisi, basarimlar ve limani devretme.

signal devret_iste
signal bolum_oku(i: int)

var _gunluk: VBoxContainer
var _gun_l: Label
var _hafta_l: Label
var _hafta_b: Button
var _hafta_k: PanelContainer
var _devir_k: PanelContainer
var _devir_l: Label
var _devir_b: Button
var _bas := {}
var _hk: Array = []               ## hikaye karti
var _hk_n := -1
var _gs: Array = []


func _kart(simge: String, baslik: String, renk := Tema.VURGU) -> Array:
	var p := satir_kutusu(Color(renk, 0.06), Color(renk, 0.4))
	icerik.add_child(p)
	var v := Tema.kutu_sutun(10)
	p.add_child(v)
	var h := Tema.kutu_satir(12)
	v.add_child(h)
	h.add_child(Tema.simge(simge, 44, renk))
	h.add_child(Tema.yazi(tr(baslik), 33, Tema.YAZI, true))
	var sag := Tema.yazi("", 27, Tema.IYI, true)
	sag.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sag.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	h.add_child(sag)
	return [p, v, sag]


func _metin(v: Control, boy := 26) -> Label:
	var l := Tema.yazi("", boy, Tema.SOLUK)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(l)
	return l


func _kur() -> void:
	var g := _kart("saat", "GUNLUK_BASLIK")
	_gun_l = g[2]
	_gunluk = g[1]
	for i in 3:
		_gs.append(_satir(_gunluk))
	var h := _kart("gemi", "HAFTA_BASLIK", Tema.UYARI)
	_hafta_k = h[0]
	_hafta_l = _metin(h[1])
	_hafta_b = Tema.dugme("", true)
	_hafta_b.mouse_filter = Control.MOUSE_FILTER_PASS
	_hafta_b.pressed.connect(func() -> void:
		sim.hedef.hafta_cagir(sim)
		_tazele())
	h[1].add_child(_hafta_b)
	_hk = _kart("sozlesme", "HK_BASLIK")
	_hk.append(_metin(_hk[1]))
	_hk.append(Tema.kutu_sutun(8))
	_hk[1].add_child(_hk[4])
	var d := _kart("liman", "DEVIR_BASLIK", Tema.IYI)
	_devir_k = d[0]
	_devir_l = _metin(d[1])
	_devir_b = Tema.dugme(tr("DEVIR_DUGME"))
	_devir_b.mouse_filter = Control.MOUSE_FILTER_PASS
	_devir_b.pressed.connect(func() -> void: devret_iste.emit())
	d[1].add_child(_devir_b)
	icerik.add_child(Tema.yazi(tr("BASARIM_BASLIK"), 33, Tema.YAZI, true))
	for b in sim.hedef.basarimlar():
		var p := satir_kutusu()
		icerik.add_child(p)
		var hs := Tema.kutu_satir(14)
		p.add_child(hs)
		var s := Tema.simge(b["simge"], 52, Tema.SOLUK)
		hs.add_child(s)
		var q := _satir(hs)
		var al := dugme("", 200)
		al.pressed.connect(func() -> void:
			sim.hedef.basarim_al(b, sim)
			_tazele())
		hs.add_child(al)
		_bas[b["id"]] = [b, s, q, al, p]


## Ad, sayi ve cubuk.
func _satir(kok: Control) -> Dictionary:
	var v := Tema.kutu_sutun(4)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	kok.add_child(v)
	var h := Tema.kutu_satir(10)
	v.add_child(h)
	var ad := Tema.yazi("", 28)
	ad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ad.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	h.add_child(ad)
	var say := Tema.yazi("", 25, Tema.SOLUK, true)
	h.add_child(say)
	var c := Tema.cubuk(Tema.VURGU, 10)
	v.add_child(c)
	return {"kok": v, "ad": ad, "say": say, "cubuk": c}


static func gunluk_yazi(q: Dictionary, sim: LimanSim) -> String:
	return TranslationServer.translate(sim.hedef.tanim(q["id"])["ad"]).format([SayfaKasa.GunGrafigi.kisa(q["hedef"]).trim_prefix("$") if q["hedef"] >= 1.0e6 else Tema.sayi(q["hedef"])])


func _tazele() -> void:
	var h := sim.hedef
	var d: Dictionary = Veri.hedefler
	_gun_l.text = tr("GUNLUK_SERI").format([h.seri]) if h.seri > 1 else ""
	for i in 3:
		var s: Dictionary = _gs[i]
		s["kok"].visible = i < h.gunluk.size() or i == 0
		if i >= h.gunluk.size():
			s["ad"].text = tr("GUNLUK_KILITLI").format([int(d["acilis_seviyesi"])])
			s["say"].text = ""
			s["cubuk"].visible = false
			continue
		var q: Dictionary = h.gunluk[i]
		s["cubuk"].visible = true
		s["ad"].text = gunluk_yazi(q, sim)
		s["ad"].add_theme_color_override("font_color", Tema.IYI if q["bitti"] else Tema.YAZI)
		s["say"].text = tr("GUNLUK_TAMAM") if q["bitti"] else "+" + SayfaKasa.GunGrafigi.kisa(q["odul"])
		s["say"].add_theme_color_override("font_color", Tema.IYI)
		s["cubuk"].value = h.ilerleme(q, sim) / q["hedef"]
	# haftanin gemisi
	var sv := int(d["haftalik"]["sv"])
	_hafta_b.visible = h.haftalik == "hazir"
	_hafta_b.text = tr("HAFTA_CAGIR")
	if sim.liman_seviyesi < sv:
		_hafta_l.text = tr("HAFTA_KILITLI").format([sv])
	else:
		_hafta_l.text = tr("HAFTA_" + h.haftalik.to_upper()).format([Tema.para(h.hafta_odulu(sim))])
	# hikaye defteri: yeni bolum ustte
	var hk := sim.hikaye
	_hk[0].visible = not hk.gecmis.is_empty()
	_hk[2].text = "%d/%d" % [hk.gecmis.size(), hk.liste.size()]
	_hk[3].text = (tr("HK_BITTI") if hk.sira >= hk.liste.size() else tr("HK_SONRAKI").format([int(hk.liste[hk.sira]["sv"])])) + "\n" + tr("HK_NOT")
	if _hk_n != hk.gecmis.size():
		_hk_n = hk.gecmis.size()
		for c in _hk[4].get_children():
			c.queue_free()
		for i in range(_hk_n - 1, -1, -1):
			var bl := hk.bolum(hk.gecmis[i][0])
			if bl.is_empty():
				continue
			var b := Tema.dugme("  %d. %s" % [i + 1, tr(Hikaye.anahtar(bl["id"], "B"))])
			b.alignment = HORIZONTAL_ALIGNMENT_LEFT
			b.icon = load("res://assets/portreler/%s.png" % bl["kisi"])
			b.expand_icon = true
			b.add_theme_constant_override("icon_max_width", 60)
			b.mouse_filter = Control.MOUSE_FILTER_PASS
			b.pressed.connect(func() -> void: bolum_oku.emit(i))
			_hk[4].add_child(b)
	# devir
	var p := sim.devir_puani()
	_devir_k.visible = sim.liman_seviyesi >= 30 or sim.bonus.values().max() > 0
	_devir_b.visible = p > 0
	_devir_l.text = tr("DEVIR_HAZIR").format([p]) if p > 0 else tr("DEVIR_KILITLI" if sim.liman_seviyesi < int(d["devir"]["sv"]) else "DEVIR_DERIN").format([int(d["devir"]["sv"])])
	if sim.bonus.values().max() > 0:
		_devir_l.text += "\n" + tr("DEVIR_BONUS").format([_yuzde("gelir"), _yuzde("xp"), int(roundf(sim.gl.indirim * 100.0))])
	_sag.text = tr("BASARIM_YILDIZ").format([h.yildiz(), h.basarimlar().size() * 3])
	var i := 0
	for id in _bas:
		var q: Array = _bas[id]
		var b: Dictionary = q[0]
		var he := h.basarim_hedefi(b)
		var bitti := he < 0.0
		var son: float = b["kademe"][-1]
		var de := h.basarim_degeri(b, sim)
		q[2]["ad"].text = tr(b["ad"]).format([Tema.sayi(son if bitti else he) if maxf(he, son if bitti else 0.0) < 100000.0 else SayfaKasa.GunGrafigi.kisa(son if bitti else he).trim_prefix("$")])
		q[2]["cubuk"].value = 1.0 if bitti else clampf(de / he, 0.0, 1.0)
		q[2]["say"].text = "%d/3" % int(h.alinan.get(id, 0))
		var hazir := h.basarim_hazir(b, sim)
		q[3].visible = hazir
		if hazir:
			q[3].text = tr("BASARIM_AL").format([SayfaKasa.GunGrafigi.kisa(h.basarim_odulu(b, sim))])
			Tema.dugme_stili(q[3], "", Color(0.13, 0.50, 0.28), Color(0.45, 0.88, 0.55))
		q[1].self_modulate = Tema.IYI if bitti else (Tema.UYARI if int(h.alinan.get(id, 0)) > 0 or hazir else Tema.SOLUK)
		i += 1


func _yuzde(k: String) -> int:
	return int(roundf(sim.bonus[k] * float(Veri.hedefler["devir"]["secim"][k]["c"]) * 100.0))
