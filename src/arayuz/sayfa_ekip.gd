class_name SayfaEkip
extends Sayfa
## Limani oyuncu yerine yoneten ekip: gorevliler, zekalari, hatalarinin maliyeti, egitim.

const SIMGE := {"operasyon": "gemi", "satis": "piyasa", "teknik": "gelistir", "sozlesme": "sozlesme"}

var _satir := {}


func _kur() -> void:
	var l := Tema.yazi(tr("EKIP_ACIKLAMA"), 27, Tema.SOLUK)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	icerik.add_child(l)
	for r in Ekip.ROL:
		_satir[r] = _kart(r)


func _kart(r: String) -> Dictionary:
	var p := satir_kutusu(Color(1, 1, 1, 0.045), Color(Tema.CIZGI, 0.6))
	icerik.add_child(p)
	var v := Tema.kutu_sutun(10)
	p.add_child(v)
	var h := Tema.kutu_satir(14)
	v.add_child(h)
	var s := Tema.simge(SIMGE[r], 58, Tema.VURGU)
	h.add_child(s)
	var a := Tema.kutu_sutun(0)
	a.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(a)
	a.add_child(Tema.yazi(tr("EKIP_" + r.to_upper()), 34, Tema.YAZI, true))
	var is_l := Tema.yazi(tr("EKIP_IS_" + r.to_upper()), 25, Tema.SOLUK)
	is_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	a.add_child(is_l)
	var zk := Tema.kutu_sutun(0)
	h.add_child(zk)
	var zb := Tema.yazi(tr("ZEKA"), 22, Tema.SOLUK, true)
	zb.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	zk.add_child(zb)
	var z := Tema.yazi("", 42, Tema.YAZI, true)
	z.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	zk.add_child(z)
	var alt := Tema.kutu_sutun(10)
	v.add_child(alt)
	var bl := Tema.kutu_satir(5)
	alt.add_child(bl)
	var bolme := []
	for i in 10:
		var c := Panel.new()
		c.custom_minimum_size = Vector2(0, 14)
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bl.add_child(c)
		bolme.append(c)
	var durum := Tema.yazi("", 26, Tema.SOLUK)
	durum.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	alt.add_child(durum)
	var d := Tema.kutu_satir(12)
	alt.add_child(d)
	var egit := Tema.dugme("", true)
	egit.custom_minimum_size.y = 88
	egit.mouse_filter = Control.MOUSE_FILTER_PASS
	egit.pressed.connect(func() -> void:
		sim.ekip.egit(r, sim)
		_tazele())
	d.add_child(egit)
	var kim := Tema.dugme("")
	kim.custom_minimum_size.y = 88
	kim.mouse_filter = Control.MOUSE_FILTER_PASS
	kim.pressed.connect(func() -> void:
		sim.ekip.izin[r] = not sim.ekip.izin[r]
		_tazele())
	d.add_child(kim)
	return {"kutu": p, "simge": s, "z": z, "zk": zk, "alt": alt, "bolme": bolme, "iz": "", "durum": durum, "egit": egit, "kim": kim, "is": is_l}


func _tazele() -> void:
	var e := sim.ekip
	_sag.text = tr("EKIP_MAAS").format([Tema.para(e.maas(sim))])
	for r in _satir:
		var s: Dictionary = _satir[r]
		var var_mi := e.var_mi(r, sim)
		s["alt"].visible = var_mi
		s["zk"].visible = var_mi
		s["simge"].self_modulate = Tema.VURGU if var_mi else Color(Tema.SOLUK, 0.5)
		s["is"].text = tr("EKIP_IS_" + r.to_upper())
		if not var_mi:
			var n: int = Ekip.ROL.find(r) + 1
			s["is"].text += "\n" + tr("EKIP_KILITLI").format([n, int(sim.gl.tanim["mudur"]["seviyeler"][n]["sv"])])
			continue
		var z: int = e.zeka[r]
		var renk := Tema.KOTU if z < 3 else (Tema.UYARI if z < 6 else Tema.IYI)
		var iz := "%d%s" % [z, e.egitim.has(r)]
		if iz != s["iz"]:
			s["iz"] = iz
			for i in 10:
				var c := renk if i < z else (Color(Tema.VURGU, 0.55) if i == z and e.egitim.has(r) else Color(1, 1, 1, 0.09))
				s["bolme"][i].add_theme_stylebox_override("panel", Tema.kutu(c, 5))
		s["z"].text = str(z)
		s["z"].add_theme_color_override("font_color", renk)
		s["durum"].text = tr("EKIP_DURUM").format([int(roundf(e.hata_orani(r) * 100.0)), e.karar_say[r], e.hata_say[r], Tema.para(e.zarar[r])])
		var d := e.egitim_durumu(r, sim)
		var b: Button = s["egit"]
		b.disabled = d != ""
		match d:
			"bitti":
				b.text = tr("EKIP_USTA")
			"suruyor":
				b.text = tr("EKIP_EGITIMDE").format([Tema.sure(e.egitim[r]["sure"] - e.egitim[r]["t"])])
			"seviye":
				b.text = "%s %d" % [tr("SEVIYE"), e.egitim_seviyesi(r)]
			_:
				b.text = tr("EKIP_EGIT").format([SayfaKasa.GunGrafigi.kisa(e.egitim_ucreti(r)), Tema.sure(e.egitim_suresi(r))])
		var ben: bool = e.izin[r]
		s["kim"].text = tr("EKIP_BEN" if ben else "EKIP_OTO")
		Tema.dugme_stili(s["kim"], "", Tema.ZEMIN2 if ben else Color(0.13, 0.50, 0.28), Tema.CIZGI if ben else Color(0.45, 0.88, 0.55))
