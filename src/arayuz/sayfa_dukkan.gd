class_name SayfaDukkan
extends Sayfa
## Magaza: istege bagli odullu videolar ve satin almalar. Hicbiri oyunu bitirmek icin gerekli degildir.

var dukkan: Dukkan
var _odul := {}
var _odul_n: Label
var _urun := {}
var _magaza_n: Label
var _geri: Button


func _satir_yap(simge: String, renk: Color, ad: String, en: float) -> Array:
	var p := satir_kutusu()
	icerik.add_child(p)
	var h := Tema.kutu_satir(16)
	p.add_child(h)
	h.add_child(Tema.simge(simge, 60, renk))
	var v := Tema.kutu_sutun(2)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(v)
	v.add_child(Tema.yazi(ad, 32, Tema.YAZI, true))
	var a := _not(v)
	var b := dugme("", en)
	h.add_child(b)
	return [p, a, b]


func _not(k: Control) -> Label:
	var l := Tema.yazi("", 26, Tema.SOLUK)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	k.add_child(l)
	return l


func _kur() -> void:
	icerik.add_child(Tema.yazi(tr("DUKKAN_ODUL_BASLIK"), 33, Tema.YAZI, true))
	_odul_n = _not(icerik)
	for t in [["sponsor", "hediye"], ["usta", "gelistir"]]:
		var s := _satir_yap(t[1], Tema.IYI, tr("ODUL_%s_AD" % t[0].to_upper()), 230.0)
		s[2].pressed.connect(func() -> void: dukkan.odul_iste(t[0]))
		s[2].expand_icon = true
		s[2].add_theme_constant_override("icon_max_width", 42)
		_odul[t[0]] = s
	icerik.add_child(Tema.yazi(tr("DUKKAN_SATIS_BASLIK"), 33, Tema.YAZI, true))
	_magaza_n = _not(icerik)
	for u in Veri.dukkan["urunler"]:
		var s := _satir_yap(u["simge"], Tema.UYARI, tr(u["ad"]), 260.0)
		s[2].pressed.connect(func() -> void: dukkan.al(u["id"]))
		_urun[u["id"]] = s
	_geri = Tema.dugme(tr("DUKKAN_GERI"))
	_geri.mouse_filter = Control.MOUSE_FILTER_PASS
	_geri.pressed.connect(func() -> void: dukkan.geri_yukle())
	icerik.add_child(_geri)
	_not(icerik).text = tr("DUKKAN_NOT")


func _tazele() -> void:
	if not visible:
		return
	var var_mi := false
	for t in _odul:
		var s: Array = _odul[t]
		s[0].visible = dukkan.odul_var(t)
		var_mi = var_mi or s[0].visible
		var x := dukkan.odul_degeri(t)
		s[1].text = tr("ODUL_%s_A" % t.to_upper()).format([Tema.para(x) if t != "usta" else Tema.sure(x)]) + "\n" + tr("ODUL_KALAN").format([dukkan.kalan(t)])
		s[2].text = tr("ODUL_AL" if dukkan.reklamsiz() else "ODUL_IZLE")
		s[2].icon = Tema.simge_doku("hediye" if dukkan.reklamsiz() else "video")
	if sim.liman_seviyesi < int(Veri.dukkan["acilis_sv"]):
		_odul_n.text = tr("DUKKAN_ODUL_SEVIYE").format([int(Veri.dukkan["acilis_sv"])])
	elif not var_mi:
		_odul_n.text = tr("DUKKAN_ODUL_BITTI" if dukkan.kalan("sponsor") == 0 else "DUKKAN_ODUL_YOK")
	else:
		_odul_n.text = tr("DUKKAN_ODUL_A")
	var hazir: bool = not dukkan.durum.get("fiyat", {}).is_empty()
	_magaza_n.text = tr("DUKKAN_SATIS_A" if hazir else "DUKKAN_MAGAZA")
	for id in _urun:
		var s: Array = _urun[id]
		var u := dukkan.urun(id)
		var f := dukkan.fiyat(u)
		var bende: bool = id == "reklamsiz" and dukkan.reklamsiz()
		s[0].visible = f != "" or bende
		s[1].text = tr(u["aciklama"]) if u.has("aciklama") else "+" + Tema.para(dukkan.tutar(u))
		s[2].text = tr("DUKKAN_SENDE") if bende else (tr("DUKKAN_BEKLE") if dukkan.mesgul() and dukkan.durum["surec"] == u["kod"] else f)
		s[2].disabled = bende or dukkan.mesgul()
	_geri.visible = hazir and not dukkan.reklamsiz()
	_geri.disabled = dukkan.mesgul()
