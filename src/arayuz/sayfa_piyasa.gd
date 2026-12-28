class_name SayfaPiyasa
extends Sayfa
## Depo ve piyasa: silolar, mal fiyatlari, sat ya da tut karari.

signal depoya_git

var _silo: HBoxContainer
var _silolar: Array = []
var _ozet: Label
var _satir := {}
var _son: VBoxContainer
var _son_iz := -1.0
var _gunluk: Label


func _kur() -> void:
	var p := satir_kutusu()
	icerik.add_child(p)
	var v := Tema.kutu_sutun(10)
	p.add_child(v)
	_silo = Tema.kutu_satir(10)
	v.add_child(_silo)
	for i in int(Veri.harita["silo"]["sutun"]):
		var k := Tema.kutu_sutun(2)
		k.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var c := Tema.cubuk(Tema.VURGU, 12)
		c.fill_mode = ProgressBar.FILL_BOTTOM_TO_TOP
		c.custom_minimum_size = Vector2(0, 104)
		c.add_theme_stylebox_override("background", Tema.kutu(Color(0.02, 0.05, 0.08, 0.9), 10, Tema.CIZGI))
		k.add_child(c)
		var l := Tema.yazi("", 23, Tema.YAZI, true)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		k.add_child(l)
		var l2 := Tema.yazi("", 20, Tema.SOLUK)
		l2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		k.add_child(l2)
		_silo.add_child(k)
		_silolar.append([c, l, l2])
	var h := Tema.kutu_satir(12)
	v.add_child(h)
	_ozet = Tema.yazi("", 27, Tema.SOLUK)
	_ozet.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_ozet.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	h.add_child(_ozet)
	var b := dugme(tr("SILOLARI_GOR"), 220)
	b.custom_minimum_size.y = 76
	b.pressed.connect(func() -> void: depoya_git.emit())
	h.add_child(b)
	# son satislar: ne, kac ton, kactan, toplam
	var sp := satir_kutusu(Color(0.20, 0.70, 0.40, 0.09), Color(Tema.IYI, 0.35))
	icerik.add_child(sp)
	var sv := Tema.kutu_sutun(6)
	sp.add_child(sv)
	var sh := Tema.kutu_satir(10)
	sv.add_child(sh)
	sh.add_child(Tema.simge("kamyon", 38, Tema.IYI))
	sh.add_child(Tema.yazi(tr("SON_SATISLAR"), 32, Tema.YAZI, true))
	sh.add_child(Tema.bosluk())
	_gunluk = Tema.yazi("", 27, Tema.IYI, true)
	sh.add_child(_gunluk)
	_son = Tema.kutu_sutun(2)
	sv.add_child(_son)
	for id in Veri.yukler:
		if Veri.yukler[id].get("kutu", false):
			continue
		_satir[id] = _satir_yap(id)
	var n := Tema.yazi(tr("PIYASA_IPUCU"), 26, Tema.SOLUK)
	n.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	icerik.add_child(n)


func _satir_yap(id: String) -> Dictionary:
	var y: Dictionary = Veri.yukler[id]
	var p := satir_kutusu()
	icerik.add_child(p)
	var v := Tema.kutu_sutun(10)
	p.add_child(v)
	var h := Tema.kutu_satir(14)
	v.add_child(h)
	var renk := ColorRect.new()
	renk.color = y["renk_c"]
	renk.custom_minimum_size = Vector2(14, 60)
	renk.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(renk)
	var a := Tema.kutu_sutun(0)
	a.custom_minimum_size = Vector2(190, 0)
	h.add_child(a)
	a.add_child(Tema.yazi(tr(y["ad"]), 32, Tema.YAZI, true))
	var stok := Tema.yazi("", 25, Tema.SOLUK)
	a.add_child(stok)
	var e := Egri.new()
	e.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	e.custom_minimum_size = Vector2(0, 92)
	h.add_child(e)
	var f := Tema.kutu_sutun(0)
	f.custom_minimum_size = Vector2(196, 0)
	h.add_child(f)
	var fiyat := Tema.yazi("", 38, Tema.YAZI, true)
	fiyat.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	f.add_child(fiyat)
	var yon := Tema.yazi("", 24, Tema.SOLUK, true)
	yon.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	f.add_child(yon)
	var gun := Tema.yazi("", 25, Tema.SOLUK)
	gun.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(gun)
	var d := Tema.kutu_satir(12)
	v.add_child(d)
	var sat := Tema.dugme(tr("SAT"))
	var tut := Tema.dugme(tr("TUT"))
	for q in [[sat, false], [tut, true]]:
		q[0].custom_minimum_size.y = 80
		q[0].mouse_filter = Control.MOUSE_FILTER_PASS
		q[0].pressed.connect(func() -> void:
			sim.tut(id, q[1])
			_tazele())
		d.add_child(q[0])
	return {"stok": stok, "egri": e, "fiyat": fiyat, "yon": yon, "sat": sat, "tut": tut, "dugmeler": d, "secim": -1, "gun": gun}


## "Misir  28 t x $188,0  = $5.264" satirlari, en yenisi ustte.
func _satislar() -> void:
	var l := sim.satislar
	var iz: float = l[-1]["zaman"] if not l.is_empty() else 0.0
	var t := 0.0
	for id in sim.satis_gun:
		t += sim.satis_gun[id]["tutar"]
	_gunluk.text = "%s +%s" % [tr("BUGUN"), Tema.para(t)]
	if iz == _son_iz:
		return
	_son_iz = iz
	_temizle(_son)
	if l.is_empty():
		_son.add_child(Tema.yazi(tr("SATIS_YOK"), 26, Tema.SOLUK))
	for i in mini(l.size(), 5):
		var s: Dictionary = l[-1 - i]
		var y: Dictionary = Veri.yukler[s["yuk"]]
		var h := Tema.kutu_satir(10)
		var r := ColorRect.new()
		r.color = y["renk_c"]
		r.custom_minimum_size = Vector2(10, 30)
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.add_child(r)
		var ad := Tema.yazi(tr(y["ad"]), 28, Tema.YAZI, true)
		ad.custom_minimum_size.x = 140
		h.add_child(ad)
		var m := Tema.yazi("%s t x $%s/t" % [Tema.sayi(s["ton"]), Tema.sayi(s["fiyat"], 1)] + ("  -%%%s %s" % [Tema.sayi((1.0 - s["kalite"]) * 100.0), tr("KARISIK" if y.get("sivi", false) else "ISLAK")] if s["kalite"] < 0.995 else ""), 28, Tema.SOLUK)
		m.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		m.clip_text = true
		h.add_child(m)
		var f: float = s["fiyat"] / s["taban"] - 1.0
		h.add_child(Tema.yazi("%s %s%%%d" % [tr("NORMALE_GORE"), "+" if f >= 0.0 else "-", int(roundf(absf(f) * 100.0))], 24, Tema.IYI if f >= 0.0 else Tema.UYARI))
		var p := Tema.yazi("+" + Tema.para(s["tutar"]), 30, Tema.IYI, true)
		p.custom_minimum_size.x = 140
		p.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		h.add_child(p)
		_son.add_child(h)


func _tazele() -> void:
	_satislar()
	var kap := float(Veri.ekipman["silo"]["kapasite"])
	for i in _silolar.size():
		var var_mi := i < sim.silolar.size()
		_silolar[i][0].modulate.a = 1.0 if var_mi else 0.35
		if not var_mi:
			_silolar[i][0].value = 0.0
			_silolar[i][1].text = "-"
			_silolar[i][2].text = tr("KURULMADI")
			continue
		var s: Dictionary = sim.silolar[i]
		var dolu: bool = s["ton"] > 0.5
		_silolar[i][0].value = s["ton"] / kap
		(_silolar[i][0].get_theme_stylebox("fill") as StyleBoxFlat).bg_color = Veri.yukler[s["yuk"]]["renk_c"] if dolu else Tema.VURGU
		_silolar[i][1].text = Tema.sayi(s["ton"]) + " t"
		_silolar[i][2].text = tr(Veri.yukler[s["yuk"]]["ad"]) if dolu else tr("DEPO_BOS")
	var t := sim.silo_toplam()
	_sag.text = "%s / %s t" % [Tema.sayi(t), Tema.sayi(sim.silo_kapasite())]
	_ozet.text = tr("KIRA_OZET").format([Tema.para(t * float(Veri.piyasa["kira_ton_gun"]))])
	if sim.sivi.acik:
		_ozet.text += "\n" + tr("TANK_OZET").format([Tema.sayi(sim.sivi.ton()), Tema.sayi(sim.sivi.kapasite())])
	for id in _satir:
		var s: Dictionary = _satir[id]
		var sv := int(Veri.yukler[id]["sv"])
		var acik := sv <= sim.liman_seviyesi
		s["dugmeler"].visible = acik
		s["gun"].visible = acik
		if not acik:
			s["stok"].text = "%s %d" % [tr("SEVIYE"), sv]
			s["fiyat"].text = "-"
			s["yon"].text = tr("KILITLI")
			continue
		var c: float = sim.piyasa.carpan[id]
		var ton := sim.stok(id)
		s["stok"].text = "%s t" % Tema.sayi(ton) if ton < 0.5 else "%s t = %s" % [Tema.sayi(ton), Tema.para(ton * sim.fiyat(id) * sim.stok_kalite(id))]
		s["fiyat"].text = "$%s/t" % Tema.sayi(sim.fiyat(id), 1)
		var e := sim.piyasa.egilim(id)
		s["yon"].text = "%s%%%d  %s" % ["+" if c >= 1.0 else "-", int(roundf(absf(c - 1.0) * 100.0)), tr(["DUSUYOR", "YATAY", "YUKSELIYOR"][e + 1])]
		var renk: Color = [Tema.KOTU, Tema.SOLUK, Tema.IYI][e + 1]
		s["yon"].add_theme_color_override("font_color", renk)
		s["egri"].koy(sim.piyasa.gecmis[id], Tema.IYI if c >= 1.0 else Tema.UYARI)
		var sec := 1 if sim.piyasa.tut[id] else 0
		var q: Dictionary = sim.satis_gun.get(id, {})
		var durum := tr("TUT_DURUM") if sec == 1 else (tr("SAT_DURUM") if ton > 0.5 else tr("SAT_BOS"))
		if not q.is_empty():
			durum += "  " + tr("BUGUN_SATILAN").format([Tema.sayi(q["ton"]), Tema.sayi(q["tutar"] / maxf(q["ton"], 0.1), 1), Tema.para(q["tutar"])])
		s["gun"].text = durum
		if sec != s["secim"]:
			s["secim"] = sec
			Tema.dugme_stili(s["sat"], "", Color(0.13, 0.50, 0.28) if sec == 0 else Tema.ZEMIN2, Color(0.45, 0.88, 0.55) if sec == 0 else Tema.CIZGI)
			Tema.dugme_stili(s["tut"], "", Color(0.52, 0.34, 0.08) if sec == 1 else Tema.ZEMIN2, Tema.UYARI if sec == 1 else Tema.CIZGI)
