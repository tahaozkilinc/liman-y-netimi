class_name SayfaSozlesme
extends Sayfa
## Sozlesme teklifleri (guvenli, dengeli, riskli) ve suren sozlesme.

signal imzalandi

const RENK := {"guvenli": Color(0.38, 0.83, 0.50), "dengeli": Color(0.30, 0.68, 0.98), "riskli": Color(0.97, 0.55, 0.25)}

var _iz := ""
var _sure_l: Label
var _ih := {}               ## ihracat kartinin tazelenen parcalari


func _tazele() -> void:
	var s := sim.sozlesme
	_sag.text = "" if s.aktif.is_empty() else "%d / %d %s" % [s.aktif["biten"], s.aktif["gemi"], tr("SEKME_GEMI")]
	if s.aktif.is_empty() and not s.teklifler.is_empty() and _sure_l and is_instance_valid(_sure_l):
		_sure_l.text = tr("TEKLIF_SURE").format([Tema.sure(float(Veri.sozlesmeler["yenileme_sn"]) - s._t)])
	if s.yeni and visible:
		s.yeni = false
	var ih := sim.ihracat
	if ih.yeni and visible:
		ih.yeni = false
	_ihracat_tazele()
	var iz := "%d|%s|%s|%s|%s|%s" % [sim.liman_seviyesi, s.aktif, s.teklifler, visible, ih.acik, "" if ih.siparis.is_empty() else ih.siparis["asama"] + ih.siparis["gemi"]]
	if iz == _iz:
		return
	_iz = iz
	_temizle(icerik)
	_sure_l = null
	_ih = {}
	_ihracat()
	if sim.liman_seviyesi < int(Veri.sozlesmeler["acilis_seviyesi"]):
		_not(tr("SZ_KILITLI").format([int(Veri.sozlesmeler["acilis_seviyesi"])]))
	elif not s.aktif.is_empty():
		_aktif(s.aktif)
	else:
		_not(tr("SZ_ACIKLAMA"))
		for i in s.teklifler.size():
			_teklif(i, s.teklifler[i])
		_sure_l = Tema.yazi("", 25, Tema.SOLUK)
		_sure_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		icerik.add_child(_sure_l)


## Ihracat siparisi: teklif, birikme ya da yukleme.
func _ihracat() -> void:
	var ih := sim.ihracat
	if not ih.acik:
		if sim.liman_seviyesi >= int(sim.gl.tanim["ihracat"]["seviyeler"][1]["sv"]) - 1:
			_not(tr("IH_KUR").format([int(sim.gl.tanim["ihracat"]["seviyeler"][1]["sv"])]))
		return
	var p := satir_kutusu(Color(Tema.VURGU, 0.08), Color(Tema.VURGU, 0.55))
	icerik.add_child(p)
	var v := Tema.kutu_sutun(8)
	p.add_child(v)
	v.add_child(Tema.yazi(tr("IH_BASLIK"), 34, Tema.VURGU, true))
	if ih.siparis.is_empty():
		v.add_child(Tema.yazi(tr("IH_YOK"), 27, Tema.SOLUK))
		return
	var q := ih.siparis
	v.add_child(Tema.yazi(tr("IH_OZET").format([Tema.sayi(q["ton"]), tr(Veri.yukler[q["yuk"]]["ad"])]), 29))
	var pf := sim.fiyat(q["yuk"])
	_izgara(v, [["IH_FIYAT", "$%s/t" % Tema.sayi(q["fiyat"], 0), Tema.IYI if q["fiyat"] > pf else Tema.KOTU], ["IH_PIYASA", "$%s/t" % Tema.sayi(pf, 0)], ["IH_TUTAR", Tema.para(q["fiyat"] * q["ton"]), Tema.IYI]])
	var l := Tema.yazi("", 27, Tema.SOLUK)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if q["asama"] == "teklif":
		l.text = tr("IH_ACIKLAMA")
		v.add_child(l)
		var s := Tema.yazi("", 26, Tema.UYARI)
		v.add_child(s)
		var h := Tema.kutu_satir(12)
		v.add_child(h)
		for i in 2:
			var b := dugme(tr("IH_KABUL" if i == 0 else "IH_REDDET"), 260)
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			if i == 0:
				Tema.dugme_stili(b, "", Color(0.10, 0.45, 0.76), Color(0.42, 0.78, 1.0))
			b.pressed.connect(func() -> void:
				if i == 0:
					sim.ihracat.kabul(sim)
					imzalandi.emit()
				else:
					sim.ihracat.reddet()
				_tazele())
			h.add_child(b)
		_ih = {"sure": s}
	else:
		var c := Tema.cubuk(Tema.VURGU, 18)
		v.add_child(c)
		v.add_child(l)
		_ih = {"cubuk": c, "yazi": l}
	_ihracat_tazele()


func _ihracat_tazele() -> void:
	var q := sim.ihracat.siparis
	if q.is_empty() or _ih.is_empty():
		return
	if _ih.has("sure") and q["asama"] == "teklif":
		_ih["sure"].text = "%s: %s" % [tr("IH_GECERLI"), Tema.sure(float(Veri.ihracat["teklif_sn"]) - q["t"])]
	elif _ih.has("cubuk") and q["asama"] != "teklif":
		var g := sim.ihracat.gemi(sim)
		var b: float = g.oran() if g else clampf(sim.stok(q["yuk"]) / float(q["ton"]), 0.0, 1.0)
		_ih["cubuk"].value = b
		var a := Tema.sayi(b * float(q["ton"]))
		match q["asama"]:
			"topla":
				_ih["yazi"].text = "%s: %s / %s t   %s: %s" % [tr("IH_BIRIKEN"), a, Tema.sayi(q["ton"]), tr("IH_KALAN_SURE"), Tema.sure(float(Veri.ihracat["topla_sn"]) - q["t"])]
			"hazir":
				_ih["yazi"].text = tr("IH_HAZIR")
			_:
				_ih["yazi"].text = tr("IH_GEMI" if g and g.durum >= Gemi.Durum.CALISMA else "IH_YOLDA").format([q["gemi"]])


func _not(m: String) -> void:
	var l := Tema.yazi(m, 28, Tema.SOLUK)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	icerik.add_child(l)


func _kart(tip: String) -> VBoxContainer:
	var p := satir_kutusu(Color(RENK[tip], 0.07), Color(RENK[tip], 0.55))
	icerik.add_child(p)
	var v := Tema.kutu_sutun(8)
	p.add_child(v)
	return v


func _izgara(v: VBoxContainer, d: Array) -> void:
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 24)
	g.add_theme_constant_override("v_separation", 2)
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(g)
	for q in d:
		var h := Tema.kutu_satir(8)
		h.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var a := Tema.yazi(tr(q[0]), 26, Tema.SOLUK)
		a.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(a)
		h.add_child(Tema.yazi(q[1], 28, q[2] if q.size() > 2 else Tema.YAZI, true))
		g.add_child(h)


func _teklif(i: int, t: Dictionary) -> void:
	var tur := sim.sozlesme.tur(t["tip"])
	var v := _kart(t["tip"])
	var h := Tema.kutu_satir(12)
	v.add_child(h)
	var a := Tema.kutu_sutun(0)
	a.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(a)
	a.add_child(Tema.yazi(tr(tur["ad"]), 34, RENK[t["tip"]], true))
	a.add_child(Tema.yazi(tr("SZ_OZET_KUTU" if t["yuk"] == "konteyner" else "SZ_OZET").format([t["gemi"], tr(Veri.yukler[t["yuk"]]["ad"]), Tema.sayi(t["ton"])]), 28))
	var b := dugme(tr("IMZALA"), 210)
	Tema.dugme_stili(b, "", Color(0.10, 0.45, 0.76), Color(0.42, 0.78, 1.0))
	b.pressed.connect(func() -> void:
		if sim.sozlesme_imzala(i):
			imzalandi.emit()
			_tazele())
	h.add_child(b)
	var deger: float = t["ton"] * sim.taban_fiyat(t["yuk"])
	var z: Dictionary = Veri.sozlesmeler
	_izgara(v, [
		["IKRAMIYE", Tema.para(t["odul"]), Tema.IYI],
		["SERBEST", Tema.sure(t["serbest"])],
		["PRIM_AZAMI", Tema.para(roundf(deger * z["prim_orani"] * tur["prim"] / 100.0) * 100.0), Tema.IYI],
		["CEZA_AZAMI", tr("YOK") if float(tur["ceza"]) <= 0.0 else "-" + Tema.para(roundf(deger * z["ceza_orani"] * tur["ceza"] * z["ceza_azami"] / 100.0) * 100.0), Tema.IYI if float(tur["ceza"]) <= 0.0 else Tema.KOTU]])
	var hak := int(tur["hak"])
	var l := Tema.yazi(tr("SZ_HAK_SINIRSIZ" if hak > 9 else ("SZ_HAK_YOK" if hak == 0 else "SZ_HAK")).format([hak]), 25, Tema.SOLUK)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(l)


func _aktif(a: Dictionary) -> void:
	var tur := sim.sozlesme.tur(a["tip"])
	var v := _kart(a["tip"])
	v.add_child(Tema.yazi(tr(tur["ad"]), 36, RENK[a["tip"]], true))
	v.add_child(Tema.yazi(tr("SZ_OZET_KUTU" if a["yuk"] == "konteyner" else "SZ_OZET").format([a["gemi"], tr(Veri.yukler[a["yuk"]]["ad"]), Tema.sayi(a["ton"])]), 29))
	var c := Tema.cubuk(RENK[a["tip"]], 18)
	c.value = float(a["biten"]) / a["gemi"]
	v.add_child(c)
	_izgara(v, [
		["SZ_BITEN", "%d / %d" % [a["biten"], a["gemi"]]],
		["SZ_GECIKEN", str(a["geciken"]), Tema.KOTU if a["geciken"] > 0 else Tema.IYI],
		["PRIM", Tema.para(a["prim"]), Tema.IYI if a["prim"] >= 0.0 else Tema.KOTU],
		["SERBEST", Tema.sure(a["serbest"])],
		["SZ_BEKLENEN", Tema.para(sim.sozlesme.beklenen_odul()), Tema.IYI]])
	_not(tr("SZ_SURUYOR"))
