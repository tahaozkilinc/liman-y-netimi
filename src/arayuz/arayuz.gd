class_name Arayuz
extends CanvasLayer
## Oyun ici arayuz: ust cubuk, gorevler, radar, bilgi karti, bildirim seridi, sekmeler, ayarlar.

signal hiz_degisti(h: float)
signal kalite_degisti(k: String)
signal yeniden_baslat

var sim: LimanSim
var dunya: Dunya
var hiz := 1.0
var kalite := "oto"
var fps_goster := false

var kart: BilgiKarti
var gorev: GorevPaneli
var radar: Radar
var etiket: Etiketler

var _kok: MarginContainer
var _para: Label
var _gelir: Label
var _ton: Label
var _hava_s: TextureRect
var _hava: Label
var _tarih: Label
var _hizlar: Array[Button] = []
var _sekme := {}
var _serit: Label
var _serit_s: TextureRect
var _serit_k: PanelContainer
var _serit_kuyruk: Array = []
var _serit_t := 9.0
var _fps: Label
var _ayar: Control
var _ayar_dugme := {}
var _bosluk: Control
var _para_g := 0.0
var _gemi_sira := 0
var _kamyon_sira := 0
var _kay := 0.0
var _geri_an := -9999


func kur(s: LimanSim, d: Dunya) -> void:
	sim = s
	dunya = d
	layer = 5
	_para_g = sim.para
	var ana := Control.new()
	ana.set_anchors_preset(Control.PRESET_FULL_RECT)
	ana.theme = Tema.tema()
	ana.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ana.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_child(ana)
	etiket = Etiketler.new()
	ana.add_child(etiket)
	etiket.kur(sim, dunya)
	etiket.isaret = _ogretici_hedef
	_kok = MarginContainer.new()
	_kok.set_anchors_preset(Control.PRESET_FULL_RECT)
	_kok.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ana.add_child(_kok)
	var v := Tema.kutu_sutun(12)
	_kok.add_child(v)
	v.add_child(_ust_kur())
	var h := Tema.kutu_satir(12)
	v.add_child(h)
	gorev = GorevPaneli.new()
	h.add_child(gorev)
	gorev.tamamlandi.connect(func(ad: String) -> void: bildir(tr("GOREV_TAMAM") + ": " + tr(ad), "iyi"))
	radar = Radar.new()
	radar.kur(sim, dunya)
	radar.git.connect(func(y: Vector3) -> void:
		dunya.kamera.birak()
		dunya.kamera.odakla(y, dunya.kamera.uzaklik, 0.25))
	h.add_child(radar)
	_fps = Tema.yazi("", 26, Tema.IYI, true)
	_fps.visible = false
	v.add_child(_fps)
	_bosluk = Control.new()
	_bosluk.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_bosluk.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(_bosluk)
	kart = BilgiKarti.new()
	kart.kur(sim)
	kart.kapandi.connect(sec_birak)
	kart.rihtima_al.connect(rihtima_al)
	kart.takip_iste.connect(takip)
	kart.yagmur_karari.connect(func() -> void: sim.yagmurda_devam = not sim.yagmurda_devam)
	v.add_child(kart)
	v.add_child(_serit_kur())
	v.add_child(_sekme_kur())
	_ayar = _ayar_kur()
	ana.add_child(_ayar)
	sim.para_geldi.connect(etiket.para_ekle)
	sim.olay.connect(gorev.olay)
	sim.bildirim.connect(func(a: String, arg: Array, t: String) -> void: bildir(_bicim(a, arg), t))
	hiz_sec(1.0)
	get_viewport().size_changed.connect(_guvenli_alan)
	_guvenli_alan()


# ------------------------------------------------------------------ kurulum
func _ust_kur() -> Control:
	var p := Tema.panel(Tema.ZEMIN, 16)
	var v := Tema.kutu_sutun(12)
	p.add_child(v)
	var h := Tema.kutu_satir(16)
	v.add_child(h)
	var am := PanelContainer.new()
	am.add_theme_stylebox_override("panel", Tema.kutu(Color(0.10, 0.45, 0.76), 14, Color(0.42, 0.78, 1.0), 12))
	am.mouse_filter = Control.MOUSE_FILTER_IGNORE
	am.add_child(Tema.simge("vinc", 58))
	h.add_child(am)
	var a := Tema.kutu_sutun(0)
	h.add_child(a)
	a.add_child(Tema.yazi(tr("OYUN_ADI"), 25, Tema.VURGU, true))
	var ph := Tema.kutu_satir(12)
	a.add_child(ph)
	_para = Tema.yazi("", 48, Tema.YAZI, true)
	ph.add_child(_para)
	_gelir = Tema.yazi("", 27, Tema.IYI)
	ph.add_child(_gelir)
	h.add_child(Tema.bosluk())
	var t := Tema.kutu_sutun(0)
	h.add_child(t)
	t.add_child(Tema.yazi(tr("TOPLAM_TON"), 23, Tema.SOLUK))
	_ton = Tema.yazi("", 36, Tema.YAZI, true)
	t.add_child(_ton)
	var b := Button.new()
	b.icon = Tema.simge_doku("ayar")
	b.expand_icon = true
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(84, 84)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.pressed.connect(func() -> void: _ayar.visible = true)
	h.add_child(b)
	var h2 := Tema.kutu_satir(12)
	v.add_child(h2)
	_hava_s = Tema.simge("gunes", 44, Tema.UYARI)
	h2.add_child(_hava_s)
	var tv := Tema.kutu_sutun(0)
	h2.add_child(tv)
	_tarih = Tema.yazi("", 31, Tema.YAZI, true)
	tv.add_child(_tarih)
	_hava = Tema.yazi("", 23, Tema.SOLUK)
	tv.add_child(_hava)
	h2.add_child(Tema.bosluk())
	for q in Veri.denge["hizlar"]:
		var d := Button.new()
		d.focus_mode = Control.FOCUS_NONE
		d.custom_minimum_size = Vector2(92, 72)
		if q == 0:
			d.icon = Tema.simge_doku("duraklat")
			d.expand_icon = true
			d.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		else:
			d.text = "%dx" % int(q)
		d.set_meta("hiz", float(q))
		d.pressed.connect(hiz_sec.bind(float(q)))
		h2.add_child(d)
		_hizlar.append(d)
	return p


func _serit_kur() -> Control:
	_serit_k = Tema.panel(Tema.ZEMIN, 10)
	_serit_k.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var h := Tema.kutu_satir(12)
	_serit_k.add_child(h)
	_serit_s = Tema.simge("bilgi", 34, Tema.VURGU)
	h.add_child(_serit_s)
	_serit = Tema.yazi("", 28)
	_serit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_serit.clip_text = true
	h.add_child(_serit)
	return _serit_k


func _sekme_kur() -> Control:
	var p := Tema.panel(Tema.ZEMIN, 8)
	var h := Tema.kutu_satir(6)
	p.add_child(h)
	for q in [["liman", "SEKME_LIMAN"], ["gemi", "SEKME_GEMI"], ["vinc", "SEKME_VINC"], ["depo", "SEKME_DEPO"], ["kamyon", "SEKME_KAMYON"]]:
		var b := Button.new()
		b.text = tr(q[1])
		b.icon = Tema.simge_doku(q[0])
		b.expand_icon = true
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		b.add_theme_font_size_override("font_size", 27)
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(0, 128)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(sekme.bind(q[0]))
		h.add_child(b)
		_sekme[q[0]] = b
	return p


func _ayar_kur() -> Control:
	var k := ColorRect.new()
	k.color = Color(0.01, 0.03, 0.05, 0.62)
	k.set_anchors_preset(Control.PRESET_FULL_RECT)
	k.visible = false
	var c := CenterContainer.new()
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	k.add_child(c)
	var p := Tema.panel(Tema.ZEMIN.lightened(0.02), 34)
	p.custom_minimum_size = Vector2(860, 0)
	c.add_child(p)
	var v := Tema.kutu_sutun(22)
	p.add_child(v)
	v.add_child(Tema.yazi(tr("AYARLAR"), 46, Tema.YAZI, true))
	v.add_child(Tema.yazi(tr("GORUNTU"), 30, Tema.SOLUK))
	var h := Tema.kutu_satir(12)
	v.add_child(h)
	for q in [["oto", "KALITE_OTO"], ["dusuk", "KALITE_DUSUK"], ["yuksek", "KALITE_YUKSEK"]]:
		var b := Tema.dugme(tr(q[1]))
		b.pressed.connect(kalite_sec.bind(q[0]))
		h.add_child(b)
		_ayar_dugme[q[0]] = b
	var f := Tema.dugme("")
	f.pressed.connect(func() -> void: fps_sec(not fps_goster))
	v.add_child(f)
	_ayar_dugme["fps"] = f
	var y := Tema.dugme(tr("YENIDEN"))
	y.pressed.connect(func() -> void:
		if y.text == tr("YENIDEN_ONAY"):
			yeniden_baslat.emit()
		y.text = tr("YENIDEN_ONAY"))
	v.add_child(y)
	var n := Tema.yazi(tr("KAYIT_YOK"), 26, Tema.UYARI)
	n.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(n)
	v.add_child(Tema.yazi("%s  |  %s" % [ProjectSettings.get_setting("application/config/version"), tr("SURUM")], 26, Tema.SOLUK))
	var z := Tema.dugme(tr("KAPAT"), true)
	var kapa := func() -> void:
		k.visible = false
		y.text = tr("YENIDEN")
	z.pressed.connect(kapa)
	v.add_child(z)
	k.gui_input.connect(func(o: InputEvent) -> void:
		if o is InputEventMouseButton and o.pressed:
			kapa.call())
	return k


func _guvenli_alan() -> void:
	var g := get_viewport().get_visible_rect().size
	var w := Vector2(DisplayServer.window_get_size())
	var ust := 0.0
	var alt := 0.0
	if OS.has_feature("mobile") and w.y > 0.0:
		var a := DisplayServer.get_display_safe_area()
		ust = maxf(0.0, a.position.y) / w.y * g.y
		alt = maxf(0.0, w.y - a.end.y) / w.y * g.y
	_kok.add_theme_constant_override("margin_top", int(16 + ust))
	_kok.add_theme_constant_override("margin_bottom", int(16 + alt))
	_kok.add_theme_constant_override("margin_left", 16)
	_kok.add_theme_constant_override("margin_right", 16)


# ------------------------------------------------------------------ secim ve kamera
func dokun(ekran: Vector2) -> void:
	var r := dunya.sec(ekran)
	match r.get("tur", ""):
		"rihtim":
			rihtima_al()
		"gemi":
			gemi_sec(r["gemi"])
		"vinc":
			vinc_sec()
		"silo":
			_ac("silo")
			dunya.kamera.birak()
			dunya.kamera.odakla(_silo_yeri(), 210.0)
		"kamyon":
			_ac("kamyon", r["kamyon"])
			takip()
		"bolge":
			_ac("bolge", r["bolge"])
		_:
			sec_birak()


func _silo_yeri() -> Vector3:
	var s: Dictionary = Veri.harita["silo"]
	return Vector3(s["x"], 14, s["z"] + 4)


func _ac(t: String, n: Variant = null) -> void:
	kart.ac(t, n)
	gorev.dar(true)
	radar.visible = false
	dunya.secim_goster(dunya.gemiler.get(n.no) if t == "gemi" else null)
	_isaretle()


func gemi_sec(g: Gemi) -> void:
	_ac("gemi", g)
	sim.olay.emit("gemi_secildi", 1)
	takip()


func vinc_sec() -> void:
	_ac("vinc")
	sim.olay.emit("vinc_secildi", 1)
	takip()


func sec_birak() -> void:
	kart.kapat()
	gorev.dar(false)
	radar.visible = true
	dunya.secim_goster(null)
	dunya.kamera.birak()
	_isaretle()


func takip() -> void:
	var k := dunya.kamera
	match kart.tur:
		"gemi":
			var g: Gemi = kart.nesne
			var gv: GemiGorsel = dunya.gemiler.get(g.no)
			if gv == null:
				return
			if g.durum == Gemi.Durum.DEMIR:
				# gemi ve rihtim ayni karede gorunsun
				k.birak()
				k.odakla((gv.position + dunya.rihtim_yeri()) * 0.5 + Vector3(4, 0, 8), 690.0)
			else:
				k.izle(func() -> Vector3: return gv.global_position + Vector3(0, 9, 0) if is_instance_valid(gv) else k.hedef, 270.0)
		"vinc":
			k.izle(func() -> Vector3: return dunya.vinc.position + Vector3(0, 13, 0), 150.0)
		"kamyon":
			var no: int = kart.nesne.no
			k.izle(func() -> Vector3:
				var y := dunya.kamyon_gorsel(no)
				return y.position + Vector3(0, 2, 0) if y else k.hedef, 105.0)
		"silo":
			k.birak()
			k.odakla(_silo_yeri(), 210.0)


func rihtima_al() -> void:
	var g: Gemi = kart.nesne if kart.tur == "gemi" else sim.bekleyen_gemi()
	if g == null:
		return
	if not sim.rihtim_ver(g):
		if g.durum == Gemi.Durum.DEMIR:
			bildir(tr("BILDIRIM_RIHTIM_DOLU"), "uyari")
		return
	_ac("gemi", g)
	takip()


func sekme(ad: String) -> void:
	match ad:
		"liman":
			sec_birak()
			var b: Dictionary = Veri.harita["kamera"]["baslangic"]
			dunya.kamera.odakla(Vector3(b["x"], 0, b["z"]), b["uzaklik"])
		"gemi":
			var l: Array = sim.gemiler.filter(func(g: Gemi) -> bool: return g.durum < Gemi.Durum.AYRILMA)
			if l.is_empty():
				bildir(tr("GEMI_YOK"), "bilgi")
				return
			# once rihtim bekleyen, sonra sirayla
			if kart.tur != "gemi":
				_gemi_sira = maxi(0, l.find(sim.bekleyen_gemi()))
			else:
				_gemi_sira += 1
			gemi_sec(l[_gemi_sira % l.size()])
		"vinc":
			vinc_sec()
		"depo":
			_ac("silo")
			takip()
		"kamyon":
			if sim.kamyonlar.is_empty():
				bildir(tr("KAMYON_YOK"), "bilgi")
				return
			_kamyon_sira += 1
			_ac("kamyon", sim.kamyonlar[_kamyon_sira % sim.kamyonlar.size()])
			takip()


func _isaretle() -> void:
	var a: String = {"gemi": "gemi", "vinc": "vinc", "silo": "depo", "kamyon": "kamyon", "": "liman"}.get(kart.tur, "")
	for k in _sekme:
		var b: Button = _sekme[k]
		if k == a:
			Tema.dugme_stili(b, "", Color(0.10, 0.36, 0.58), Tema.VURGU)
		else:
			Tema.dugme_stili(b, "", Color(1, 1, 1, 0.0), Color(1, 1, 1, 0.0))


## Ogretici okunun gosterecegi 3D nokta.
func _ogretici_hedef() -> Variant:
	if _ayar.visible:
		return null
	match gorev.siradaki():
		"gemi_sec":
			for gv in dunya.gemiler.values():
				return gv.position + Vector3(0, 40, 0)
		"rihtim_ver":
			var g := sim.bekleyen_gemi()
			if g and kart.tur != "gemi":
				return dunya.gemiler[g.no].position + Vector3(0, 40, 0) if dunya.gemiler.has(g.no) else null
			if g and dunya.rihtim_acik():
				return dunya.rihtim_yeri() + Vector3(0, 22, 0)
		"vince_bak":
			return dunya.vinc.position + Vector3(-6, 46, 0)
	return null


# ------------------------------------------------------------------ bildirimler, hiz, ayar
func _bicim(a: String, arg: Array) -> String:
	var m := []
	for q in arg:
		if q is String and q.begins_with("@"):
			m.append(tr(q.substr(1)))
		elif q is float or q is int:
			m.append(Tema.sayi(float(q)))
		else:
			m.append(q)
	return tr(a).format(m)


func bildir(metin: String, tip: String) -> void:
	_serit_kuyruk.append([metin, tip])
	while _serit_kuyruk.size() > 3:
		_serit_kuyruk.pop_front()


func _serit_guncelle(dt: float) -> void:
	_serit_t += dt
	if not _serit_kuyruk.is_empty() and _serit_t > 1.6:
		var q: Array = _serit_kuyruk.pop_front()
		_serit.text = q[0]
		var r: Color = {"iyi": Tema.IYI, "uyari": Tema.UYARI, "bilgi": Tema.VURGU}.get(q[1], Tema.VURGU)
		_serit_s.texture = Tema.simge_doku({"iyi": "tamam", "uyari": "uyari"}.get(q[1], "bilgi"))
		_serit_s.self_modulate = r
		_serit_t = 0.0
	_serit_k.modulate.a = 1.0 if _serit_t < 6.0 else maxf(0.55, 1.0 - (_serit_t - 6.0) * 0.5)
	_serit.modulate.a = smoothstep(0.0, 0.25, _serit_t)


## Android geri tusu: once acik pencere, sonra kart kapanir; cikmak icin iki kez basilir.
func geri() -> bool:
	if _ayar.visible:
		_ayar.visible = false
	elif kart.visible:
		sec_birak()
	elif Time.get_ticks_msec() - _geri_an < 2500:
		return false
	else:
		_geri_an = Time.get_ticks_msec()
		_serit_kuyruk.clear()
		_serit_t = 9.0
		bildir(tr("CIKIS_TEKRAR"), "uyari")
	return true


func hiz_sec(h: float) -> void:
	hiz = h
	hiz_degisti.emit(h)
	for b in _hizlar:
		var sec: bool = b.get_meta("hiz") == h
		Tema.dugme_stili(b, "", Color(0.10, 0.45, 0.76) if sec else Tema.ZEMIN2, Color(0.42, 0.78, 1.0) if sec else Tema.CIZGI)


func kalite_sec(k: String) -> void:
	kalite = k
	kalite_degisti.emit(k)
	ayar_tazele()


func fps_sec(a: bool) -> void:
	fps_goster = a
	_fps.visible = a
	kalite_degisti.emit(kalite)
	ayar_tazele()


func ayar_tazele() -> void:
	for k in ["oto", "dusuk", "yuksek"]:
		var sec: bool = k == kalite
		Tema.dugme_stili(_ayar_dugme[k], "", Color(0.10, 0.45, 0.76) if sec else Tema.ZEMIN2, Color(0.42, 0.78, 1.0) if sec else Tema.CIZGI)
	var f: Button = _ayar_dugme["fps"]
	f.text = tr("FPS_GOSTER")
	Tema.dugme_stili(f, "", Color(0.10, 0.45, 0.76) if fps_goster else Tema.ZEMIN2, Color(0.42, 0.78, 1.0) if fps_goster else Tema.CIZGI)


# ------------------------------------------------------------------ kare guncelleme
func guncelle(dt: float) -> void:
	_para_g = lerpf(_para_g, sim.para, 1.0 - exp(-dt * 7.0))
	if absf(_para_g - sim.para) < 1.0:
		_para_g = sim.para
	_para.text = Tema.para(_para_g)
	var g := sim.dakikalik_gelir()
	_gelir.text = "+%s/%s" % [Tema.para(g), tr("DK")] if g > 0.0 else ""
	_ton.text = Tema.sayi(sim.toplam_ton) + " t"
	var b: Dictionary = Veri.denge["baslangic"]
	var gun := Time.get_unix_time_from_datetime_dict({"year": int(b["yil"]), "month": int(b["ay"]), "day": int(b["gun"]), "hour": 0, "minute": 0, "second": 0}) + sim.gecen_gun() * 86400
	var td := Time.get_datetime_dict_from_unix_time(int(gun))
	var s := sim.gun_saati()
	_tarih.text = "%d %s %d  |  %02d:%02d" % [td["day"], tr("AY_%d" % td["month"]), td["year"], int(s), int(fmod(s, 1.0) * 60.0)]
	_hava.text = tr(Veri.hava["durumlar"][sim.hava]["ad"]) if hiz > 0.0 else tr("DURAKLADI")
	var gece := s < 5.8 or s > 20.6
	_hava_s.texture = Tema.simge_doku({"acik": "ay" if gece else "gunes", "bulutlu": "bulut", "yagmur": "yagmur"}[sim.hava])
	_hava_s.self_modulate = {"acik": Color(0.75, 0.85, 1.0) if gece else Tema.UYARI, "bulutlu": Tema.SOLUK, "yagmur": Tema.VURGU}[sim.hava]
	if kart.visible:
		if (kart.tur == "gemi" and kart.nesne.durum == Gemi.Durum.GITTI) or (kart.tur == "kamyon" and not sim.kamyonlar.has(kart.nesne)):
			sec_birak()
		else:
			kart.hiz = hiz
			kart.guncelle()
	# demirdeki gemi seciliyken bos rihtim isaretlenir
	var dem: bool = kart.tur == "gemi" and kart.nesne.durum == Gemi.Durum.DEMIR and sim.rihtim_bos()
	if dem != dunya.rihtim_acik():
		dunya.rihtim_goster(dem)
		if dem and dunya.kamera.takip.is_valid():
			takip()
	if kart.tur == "gemi" and dunya.gemiler.has(kart.nesne.no):
		dunya.secim_goster(dunya.gemiler[kart.nesne.no])
	gorev.guncelle(dt)
	if radar.visible:
		radar.guncelle(dt)
	_serit_guncelle(dt)
	etiket.alan = Rect2(Vector2(16, _bosluk.global_position.y), Vector2(etiket.size.x - 32, _bosluk.size.y))
	etiket.guncelle(dt)
	# kart acikken nesne kartin ustunde kalan alanin ortasinda dursun
	var g2 := get_viewport().get_visible_rect().size
	var fark := (g2.y * 0.5 - etiket.alan.get_center().y) / g2.y if kart.visible else 0.02
	_kay = lerpf(_kay, fark, 1.0 - exp(-dt * 5.0))
	dunya.kamera.v_offset = -_kay * 2.0 * tan(deg_to_rad(dunya.kamera.fov * 0.5)) * dunya.kamera.uzaklik
	if fps_goster:
		_fps.text = "%d FPS  |  %d cizim" % [Engine.get_frames_per_second(), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)]
