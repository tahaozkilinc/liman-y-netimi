class_name Pencere
extends ColorRect
## Ortada duran kucuk pencere: hos geldin (kapaliyken gelir) ve seviye atlama.

var _icerik: VBoxContainer
var _kapat_t := INF
var _t := 0.0
var _panel: PanelContainer
var _odul: Button
var _dukkan: Dukkan


func _init() -> void:
	color = Color(0.01, 0.03, 0.05, 0.62)
	set_anchors_preset(Control.PRESET_FULL_RECT)
	visible = false
	var c := CenterContainer.new()
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(c)
	_panel = Tema.panel(Tema.ZEMIN.lightened(0.03), 36)
	_panel.custom_minimum_size = Vector2(820, 0)
	c.add_child(_panel)
	_icerik = Tema.kutu_sutun(16)
	_panel.add_child(_icerik)
	gui_input.connect(func(o: InputEvent) -> void:
		if o is InputEventMouseButton and o.pressed and _t > 0.4:
			kapat())


func kapat() -> void:
	visible = false
	_odul = null


func _ac(kapat_sn: float) -> void:
	for c in _icerik.get_children():
		_icerik.remove_child(c)
		c.queue_free()
	_odul = null
	_kapat_t = kapat_sn
	_t = 0.0
	visible = true


func _orta(m: String, boy: int, renk: Color, kal := false) -> Label:
	var l := Tema.yazi(m, boy, renk, kal)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_icerik.add_child(l)
	return l


func _simge(ad: String, boy: float, renk: Color) -> void:
	var s := Tema.simge(ad, boy, renk)
	s.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_icerik.add_child(s)


func _satir(simge: String, ad: String, deger: String, renk := Tema.YAZI) -> void:
	var h := Tema.kutu_satir(12)
	h.add_child(Tema.simge(simge, 36, Tema.SOLUK))
	var a := Tema.yazi(ad, 29, Tema.SOLUK)
	a.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(a)
	h.add_child(Tema.yazi(deger, 31, renk, true))
	_icerik.add_child(h)


## Gun sonu raporu; oyunu durdurmaz, bir sure sonra kendisi kapanir.
func gun_sonu(g: Dictionary) -> void:
	if visible:
		return
	_ac(14.0)
	_orta(tr("GUN_RAPORU").format([int(g["gun"]) + 1]), 46, Tema.YAZI, true)
	var net := SayfaKasa.isletme_neti(g["kalem"])
	_orta(("+" if net >= 0.0 else "") + Tema.para(net), 62, Tema.IYI if net >= 0.0 else Tema.KOTU, true)
	_orta(tr("GUN_NET"), 25, Tema.SOLUK)
	for id in g["satis"]:
		var s: Dictionary = g["satis"][id]
		_satir("kamyon", "%s  %s t x $%s" % [tr(Veri.yukler[id]["ad"]), Tema.sayi(s["ton"]), Tema.sayi(s["tutar"] / maxf(s["ton"], 0.1), 1)], "+" + Tema.para(s["tutar"]), Tema.IYI)
	var k: Dictionary = g["kalem"]
	if k.get("konteyner", 0.0) >= 1.0:
		_satir("istif", tr("KASA_KONTEYNER"), "+" + Tema.para(k["konteyner"]), Tema.IYI)
	if k.get("demiryolu", 0.0) >= 1.0:
		_satir("tren", tr("GUN_DEMIRYOLU"), "+" + Tema.para(k["demiryolu"]), Tema.IYI)
	if k.get("derin", 0.0) >= 1.0:
		_satir("gemi", tr("KASA_DERIN"), "+" + Tema.para(k["derin"]), Tema.IYI)
	if k.get("olay", 0.0) <= -1.0:
		_satir("uyari", tr("KASA_OLAY"), Tema.para(k["olay"]), Tema.KOTU)
	if k.get("ceza", 0.0) <= -1.0:
		_satir("uyari", tr("KASA_CEZA"), Tema.para(k["ceza"]), Tema.KOTU)
	var prim: float = k.get("prim", 0.0) + k.get("demuraj", 0.0)
	if absf(prim) >= 1.0:
		_satir("saat", tr("GUN_PRIM"), Tema.para(prim), Tema.IYI if prim >= 0.0 else Tema.KOTU)
	_satir("kasa", tr("GUN_GIDER"), Tema.para(k.get("kira", 0.0) + k.get("isletme", 0.0)), Tema.KOTU)
	var m: Dictionary = g["gemi"]
	_satir("gemi", tr("GUN_GEMI"), "%d / %d" % [int(m.get("zamaninda", 0)), int(m.get("gec", 0))])
	if int(m.get("kacan", 0)) > 0:
		_satir("uyari", tr("GUN_KACAN"), str(int(m["kacan"])), Tema.KOTU)
	_satir("yildiz", tr("ITIBAR"), "%s / 5" % Tema.sayi(float(g["itibar"]) / 20.0, 1), Tema.UYARI)
	var b := Tema.dugme(tr("DEVAM"), true)
	b.pressed.connect(kapat)
	_icerik.add_child(b)


## Iki secenekli soru.
func soru(simge: String, baslik: String, metin: String, evet: String, hayir: String, cevap: Callable) -> void:
	_ac(INF)
	_simge(simge, 100, Tema.VURGU)
	_orta(baslik, 44, Tema.YAZI, true)
	_orta(metin, 30, Tema.SOLUK)
	for q in [[evet, true], [hayir, false]]:
		var b := Tema.dugme(q[0], q[1])
		b.pressed.connect(func() -> void:
			kapat()
			cevap.call(q[1]))
		_icerik.add_child(b)


## Birkac secenekten biri: [[anahtar, simge, metin]].
func secim(simge: String, baslik: String, metin: String, liste: Array, cevap: Callable) -> void:
	_ac(INF)
	_simge(simge, 90, Tema.IYI)
	_orta(baslik, 44, Tema.YAZI, true)
	_orta(metin, 29, Tema.SOLUK)
	for q in liste:
		var b := Tema.dugme(q[2], true)
		b.icon = Tema.simge_doku(q[1])
		b.expand_icon = true
		b.add_theme_constant_override("icon_max_width", 48)
		b.pressed.connect(func() -> void:
			kapat()
			cevap.call(q[0]))
		_icerik.add_child(b)
	var z := Tema.dugme(tr("VAZGEC"))
	z.pressed.connect(kapat)
	_icerik.add_child(z)


func hosgeldin(sn: float, tutar: float, mudur: bool, azami: bool, gemi: int, ton: float) -> void:
	_ac(INF)
	_simge("kasa", 110, Tema.IYI)
	_orta(tr("HOSGELDIN"), 46, Tema.YAZI, true)
	var dk := int(sn / 60.0)
	_orta(tr("HOSGELDIN_SURE").format([("%d %s " % [dk / 60, tr("SAAT_KISA")] if dk >= 60 else "") + "%d %s" % [dk % 60, tr("DK")]]), 31, Tema.SOLUK)
	_orta("+" + Tema.para(tutar), 68, Tema.IYI, true)
	if gemi > 0 or ton >= 1.0:
		_orta(tr("HOSGELDIN_IS").format([gemi, Tema.sayi(ton)]), 29, Tema.YAZI)
	if azami:
		_orta(tr("HOSGELDIN_AZAMI"), 27, Tema.SOLUK)
	if not mudur:
		_orta(tr("HOSGELDIN_MUDUR"), 27, Tema.SOLUK)
	var b := Tema.dugme(tr("DEVAM"), true)
	b.pressed.connect(kapat)
	_icerik.add_child(b)


## Hos geldin penceresine istege bagli ek kazanc dugmesi; reklam hazir degilse gorunmez.
func odul_ekle(d: Dukkan) -> void:
	_dukkan = d
	_odul = Tema.dugme("")
	_odul.icon = Tema.simge_doku("hediye" if d.reklamsiz() else "video")
	_odul.expand_icon = true
	_odul.add_theme_constant_override("icon_max_width", 48)
	Tema.dugme_stili(_odul, "", Color(0.13, 0.42, 0.24), Tema.IYI)
	_odul.pressed.connect(func() -> void: d.odul_iste("kapali"))
	_icerik.add_child(_odul)
	_icerik.move_child(_odul, _icerik.get_child_count() - 2)
	_odul_bak()


func _odul_bak() -> void:
	if _odul:
		_odul.visible = _dukkan.odul_var("kapali")
		_odul.text = tr("ODUL_KAPALI_AL" if _dukkan.reklamsiz() else "ODUL_KAPALI").format([Tema.para(_dukkan.odul_degeri("kapali"))])


## Satin alma tamamlandi.
func tesekkur(ad: String, tutar: float) -> void:
	_ac(INF)
	_simge("hediye", 110, Tema.UYARI)
	_orta(tr("TESEKKUR"), 46, Tema.YAZI, true)
	_orta(ad, 32, Tema.SOLUK)
	if tutar > 0.0:
		_orta("+" + Tema.para(tutar), 62, Tema.IYI, true)
	var b := Tema.dugme(tr("DEVAM"), true)
	b.pressed.connect(kapat)
	_icerik.add_child(b)


func seviye(sv: int, odul: float, acilan: Array) -> void:
	_ac(6.0)
	_simge("yildiz", 120, Tema.UYARI)
	_orta("%s %d" % [tr("SEVIYE"), sv], 60, Tema.YAZI, true)
	_orta("+" + Tema.para(odul), 44, Tema.IYI, true)
	if not acilan.is_empty():
		var p := Sayfa.satir_kutusu(Color(0.16, 0.62, 0.95, 0.12), Color(Tema.VURGU, 0.5))
		var h := Tema.kutu_satir(14)
		p.add_child(h)
		h.add_child(Tema.simge(acilan[0], 54, Tema.VURGU))
		var l := Tema.yazi(tr(acilan[1]), 32, Tema.YAZI, true)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		h.add_child(l)
		_icerik.add_child(p)
	var b := Tema.dugme(tr("DEVAM"), true)
	b.pressed.connect(kapat)
	_icerik.add_child(b)


func guncelle(dt: float) -> void:
	if not visible:
		return
	_odul_bak()
	_t += dt
	_panel.pivot_offset = _panel.size * 0.5
	var a := clampf(_t / 0.22, 0.0, 1.0)
	_panel.scale = Vector2.ONE * (0.86 + 0.14 * (1.0 - pow(1.0 - a, 3.0)))
	modulate.a = a
	if _t > _kapat_t:
		kapat()
