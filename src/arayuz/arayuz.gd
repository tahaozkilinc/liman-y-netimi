class_name Arayuz
extends CanvasLayer
## Oyun ici arayuz: ust cubuk, gorevler, radar, bilgi karti, bildirim seridi, sekmeler, ayarlar.

signal hiz_degisti(h: float)
signal dil_degisti(d: String)
signal kalite_degisti(k: String)
signal yeniden_baslat
signal kaydet_iste
signal ana_ekran_iste
signal menu_kapandi
signal liman_sec(id: String)
signal bildirim_degisti(acik: bool)
signal ses_degisti
signal devret(secim: String)

var sim: LimanSim
var dunya: Dunya
var hiz := 1.0
const COKME := "user://cokme.txt"   ## araclar/ios/bildirim.mm yazar

var acilista := false          ## acilis animasyonu suruyor
var kalite := "oto"
var fps_goster := false
var efekt := true
var ortam := true
var muzik := true
var titresim := true
var dukkan: Dukkan              ## yoksa ya da telefon desteklemiyorsa magaza gorunmez

var kart: BilgiKarti
var olay_k: OlayKarti
var gorev: GorevPaneli
var radar: Radar
var etiket: Etiketler
var pencere: Pencere
var ana_ekran: AnaEkran
var limanlar: LimanlarEkrani
var sayfalar := {}           ## ad -> Sayfa

var _kok: MarginContainer
var _para: Label
var _gelir: Label
var _itibar: Label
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
const DILLER := {"": "", "tr": "Türkçe", "en": "English", "de": "Deutsch", "es": "Español", "fr": "Français"}   ## bos: telefonun dili
var dil := ""
var _ayar: Control
var _ayar_dugme := {}
var _bosluk: Control
var _para_g := 0.0
var _gemi_sira := 0
var _rozet := {}
var _sv: Label
var _xp: ProgressBar
var _sayfa_kap: Control
var _t := 0.0
var _gorev_gor := ""
var _kay := 0.0
var _geri_an := -9999
var _hk_t := 0.0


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
	gorev.kur(sim)
	h.add_child(gorev)
	gorev.dokunuldu.connect(func() -> void: sekme("hedef"))
	sim.gorev.tamamlandi.connect(func(g: Dictionary) -> void: bildir("%s: %s  +%s" % [tr("GOREV_TAMAM"), tr(g["ad"]), Tema.para(g["odul"])], "iyi"))
	radar = Radar.new()
	radar.kur(sim, dunya)
	radar.git.connect(func(y: Vector3) -> void:
		dunya.kamera.birak()
		dunya.kamera.odakla(y, dunya.kamera.uzaklik, 0.25))
	# gorev kalmayinca da radar sagda dursun
	gorev.visibility_changed.connect(func() -> void:
		radar.size_flags_horizontal = Control.SIZE_FILL if gorev.visible else Control.SIZE_SHRINK_END | Control.SIZE_EXPAND)
	h.add_child(radar)
	_fps = Tema.yazi("", 26, Tema.IYI, true)
	_fps.visible = false
	v.add_child(_fps)
	_bosluk = Control.new()
	_bosluk.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_bosluk.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(_bosluk)
	olay_k = OlayKarti.new()
	olay_k.kur(sim)
	olay_k.git.connect(_olaya_git)
	v.add_child(olay_k)
	kart = BilgiKarti.new()
	kart.kur(sim)
	kart.kapandi.connect(sec_birak)
	kart.rihtima_al.connect(rihtima_al)
	kart.sayfa_iste.connect(sayfa_ac)
	kart.gelistir_iste.connect(_karttan_gelistir)
	kart.takip_iste.connect(takip)
	kart.yagmur_karari.connect(func() -> void: sim.yagmurda_devam = not sim.yagmurda_devam)
	kart.saha_karari.connect(func(ne: String) -> void:
		var ko := sim.konteyner
		match ne:
			"kural":
				ko.hizli = not ko.hizli
			"duzelt":
				if ko.duzelt_iste():
					bildir(tr("BILDIRIM_DUZELT_BASLADI"), "bilgi")
			"duzenle":
				if ko.duzenle_iste(sim):
					bildir(tr("BILDIRIM_DUZENLE_BASLADI"), "bilgi")
		kart.guncelle())
	kart.sivi_karari.connect(_sivi_karari)
	kart.tren_karari.connect(func(ne: String, id: String) -> void:
		var dy := sim.demiryolu
		match ne:
			"yolla":
				if dy.yolla(id):
					bildir(tr("BILDIRIM_TREN_YOLLANDI"), "bilgi")
			"sefer":
				dy.izin_ver(id, not dy.izin[id])
			"oteki":
				_ac("tren", "kutu" if id == "sivi" else "sivi")
				takip()
		kart.guncelle())
	v.add_child(kart)
	_sayfa_kap = Control.new()
	_sayfa_kap.visible = false
	_sayfa_kap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(_sayfa_kap)
	_sayfa_ekle("gelistir", SayfaGelistir.new(), "gelistir", "SEKME_GELISTIR")
	_sayfa_ekle("piyasa", SayfaPiyasa.new(), "piyasa", "PIYASA_BASLIK")
	_sayfa_ekle("sozlesme", SayfaSozlesme.new(), "sozlesme", "SEKME_SOZLESME")
	_sayfa_ekle("ekip", SayfaEkip.new(), "mudur", "EKIP_BASLIK")
	_sayfa_ekle("hedef", SayfaHedef.new(), "yildiz", "HEDEF_BASLIK")
	sayfalar["hedef"].devret_iste.connect(_devir_sor)
	sayfalar["hedef"].bolum_oku.connect(_bolum_oku)
	_sayfa_ekle("kasa", SayfaKasa.new(), "kasa", "KASA_BASLIK")
	if _dukkanli():
		var sd := SayfaDukkan.new()
		sd.dukkan = dukkan
		_sayfa_ekle("dukkan", sd, "magaza", "DUKKAN_BASLIK")
		dukkan.degisti.connect(sd.yenile)
		dukkan.odul_verildi.connect(func(tur: String, x: float) -> void:
			kutlama()
			bildir(tr("ODUL_USTA_OLDU") if tur == "usta" else tr("ODUL_OLDU").format([Tema.para(x)]), "iyi"))
		dukkan.urun_verildi.connect(func(id: String, x: float) -> void:
			kutlama()
			pencere.tesekkur(tr(dukkan.urun(id)["ad"]), x))
		dukkan.olmadi.connect(func(n: String) -> void:
			bildir(tr("DUKKAN_" + n.to_upper()), "iyi" if n == "geri_tamam" else ("bilgi" if n in ["bekliyor", "reklam_vazgecti"] else "uyari")))
	sayfalar["gelistir"].yerine_git.connect(func(y: Array) -> void:
		sayfa_kapat()
		dunya.kamera.birak()
		dunya.kamera.odakla(Veri.yer(Vector3(y[0], y[1], y[2])), y[3]))
	sayfalar["gelistir"].alindi.connect(_alindi)
	sayfalar["piyasa"].depoya_git.connect(func() -> void:
		sayfa_kapat()
		_ac("silo")
		takip())
	sayfalar["sozlesme"].imzalandi.connect(func() -> void: kaydet_iste.emit())
	v.add_child(_serit_kur())
	v.add_child(_sekme_kur())
	_ayar = _ayar_kur()
	ana.add_child(_ayar)
	pencere = Pencere.new()
	ana.add_child(pencere)
	ana_ekran = AnaEkran.new()
	ana.add_child(ana_ekran)
	ana.move_child(ana_ekran, _ayar.get_index())
	# pencereler (hos geldin) menunun altinda bekler
	ana.move_child(pencere, ana_ekran.get_index())
	ana_ekran.kur(sim)
	ana_ekran.visible = false
	ana_ekran.basla.connect(menu_kapat)
	ana_ekran.yeni_oyun.connect(func() -> void: yeniden_baslat.emit())
	ana_ekran.ayarlar.connect(ayar_ac)
	limanlar = LimanlarEkrani.new()
	ana.add_child(limanlar)
	limanlar.kur()
	limanlar.sec.connect(func(id: String) -> void: liman_sec.emit(id))
	ana_ekran.limanlar.connect(limanlar.ac)
	sim.para_geldi.connect(etiket.para_ekle)
	sim.satildi.connect(_satildi)
	sim.gun_bitti.connect(func(g: Dictionary) -> void:
		if not sim.uzakta:
			pencere.gun_sonu(g))
	sim.seviye_atladi.connect(_seviye_atladi)
	sim.insaat_bitti.connect(func(id: String) -> void:
		var g: Dictionary = sim.gl.tanim[id]
		bildir(tr("BILDIRIM_INSAAT").format([tr(g["ad"])]), "iyi")
		if not sim.uzakta:
			etiket.is_bitti(g, SayfaGelistir.etkiler(g, sim.gl.seviye[id] - 1))
			if id in InsaatGorsel.GENIS and sim.gl.seviye[id] == 1:
				dunya.havai_fisek(Veri.yer(Vector3(g["yer"][0], 0, g["yer"][2])))
		radar.harita_yenile()
		kaydet_iste.emit())
	radar.harita_yenile()
	sim.bildirim.connect(func(a: String, arg: Array, t: String) -> void: bildir(_bicim(Veri.yagis_metni(a), arg), t))
	hiz_sec(1.0)
	get_tree().node_added.connect(_canlandir)
	for b in ana.find_children("*", "BaseButton", true, false):
		_canlandir(b)
	get_viewport().size_changed.connect(_guvenli_alan)
	_guvenli_alan()


func _dukkanli() -> bool:
	return dukkan != null and Dukkan.destek()


## Basilan dugme hafifce iceri cekilir.
func _canlandir(n: Node) -> void:
	if n is BaseButton and is_ancestor_of(n):
		var b: BaseButton = n
		b.button_down.connect(func() -> void:
			b.pivot_offset = b.size * 0.5
			b.create_tween().tween_property(b, "scale", Vector2.ONE * 0.95, 0.06))
		b.button_up.connect(func() -> void:
			b.create_tween().tween_property(b, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT))


## Ekranin ustunden kisa bir konfeti yagmuru.
func kutlama() -> void:
	var k := Konfeti.new()
	pencere.get_parent().add_child(k)
	k.baslat()


# ------------------------------------------------------------------ kurulum
func _ust_kur() -> Control:
	var p := Tema.panel(Tema.ZEMIN, 16)
	var v := Tema.kutu_sutun(12)
	p.add_child(v)
	var h := Tema.kutu_satir(16)
	v.add_child(h)
	p.gui_input.connect(func(o: InputEvent) -> void:
		if o is InputEventMouseButton and o.pressed and o.button_index == MOUSE_BUTTON_LEFT:
			if sayfa() == "kasa":
				sayfa_kapat()
			else:
				sayfa_ac("kasa"))
	var am := PanelContainer.new()
	am.add_theme_stylebox_override("panel", Tema.kutu(Color(0.10, 0.45, 0.76), 14, Color(0.42, 0.78, 1.0), 8))
	am.mouse_filter = Control.MOUSE_FILTER_IGNORE
	am.custom_minimum_size = Vector2(104, 0)
	var av := Tema.kutu_sutun(0)
	am.add_child(av)
	var sl := Tema.yazi(tr("SEVIYE"), 20, Color(0.80, 0.92, 1.0), true)
	sl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	av.add_child(sl)
	_sv = Tema.yazi("1", 46, Tema.YAZI, true)
	_sv.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	av.add_child(_sv)
	_xp = Tema.cubuk(Color(1.0, 0.80, 0.25), 12)
	av.add_child(_xp)
	h.add_child(am)
	var a := Tema.kutu_sutun(0)
	a.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(a)
	a.add_child(Tema.yazi(tr(Veri.liman_bilgi["ad"]), 25, Tema.VURGU, true))
	var ph := Tema.kutu_satir(12)
	a.add_child(ph)
	_para = Tema.yazi("", 48, Tema.YAZI, true)
	ph.add_child(_para)
	_gelir = Tema.yazi("", 27, Tema.IYI)
	ph.add_child(_gelir)
	h.add_child(Tema.bosluk())
	var t := Tema.kutu_sutun(0)
	h.add_child(t)
	t.add_child(Tema.yazi(tr("ITIBAR"), 23, Tema.SOLUK))
	var ih := Tema.kutu_satir(6)
	t.add_child(ih)
	ih.add_child(Tema.simge("yildiz", 32, Tema.UYARI))
	_itibar = Tema.yazi("", 36, Tema.YAZI, true)
	ih.add_child(_itibar)
	var b := Button.new()
	b.icon = Tema.simge_doku("ayar")
	b.expand_icon = true
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(84, 84)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.pressed.connect(ayar_ac)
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
	if _dukkanli():
		var m := Button.new()
		m.icon = Tema.simge_doku("magaza")
		m.expand_icon = true
		m.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		m.focus_mode = Control.FOCUS_NONE
		m.custom_minimum_size = Vector2(92, 72)
		m.pressed.connect(func() -> void:
			if sayfa() == "dukkan":
				sayfa_kapat()
			else:
				sayfa_ac("dukkan"))
		h2.add_child(m)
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
	for q in [["liman", "SEKME_LIMAN"], ["gemi", "SEKME_GEMI"], ["piyasa", "SEKME_PIYASA"], ["gelistir", "SEKME_GELISTIR"], ["sozlesme", "SEKME_SOZLESME"], ["ekip", "SEKME_EKIP"]]:
		var b := Button.new()
		b.text = tr(q[1])
		b.icon = Tema.simge_doku("mudur" if q[0] == "ekip" else q[0])
		b.expand_icon = true
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		b.add_theme_font_size_override("font_size", 25)
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(0, 128)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(sekme.bind(q[0]))
		h.add_child(b)
		_sekme[q[0]] = b
		var r := PanelContainer.new()
		r.add_theme_stylebox_override("panel", Tema.kutu(Color(0.85, 0.27, 0.20), 20, Color(1, 1, 1, 0.8), 4))
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		r.custom_minimum_size = Vector2(42, 42)
		var l := Tema.yazi("", 24, Tema.YAZI, true)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		r.add_child(l)
		r.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
		r.position = Vector2(-50, 4)
		b.add_child(r)
		r.visible = false
		_rozet[q[0]] = [r, l]
	return p


func _sayfa_ekle(ad: String, s: Sayfa, simge: String, baslik: String) -> void:
	_sayfa_kap.add_child(s)
	s.kur(sim, simge, tr(baslik))
	s.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	s.kapandi.connect(sayfa_kapat)
	sayfalar[ad] = s


# ------------------------------------------------------------------ sayfalar
func sayfa() -> String:
	for ad in sayfalar:
		if sayfalar[ad].visible:
			return ad
	return ""


var _hosgeldin := Callable()


func menu_ac(kayit_var: bool) -> void:
	sayfa_kapat()
	sec_birak()
	_kok.visible = false
	etiket.visible = false
	ana_ekran.ac(kayit_var)


func menu_kapat() -> void:
	ana_ekran.visible = false
	_kok.visible = true
	etiket.visible = true
	sekme("liman")
	menu_kapandi.emit()
	if _hosgeldin:
		get_tree().create_timer(0.8).timeout.connect(func() -> void:
			if _hosgeldin and not menude():
				_hosgeldin.call()
				_hosgeldin = Callable())


## Oyun acilirken bir kez oynar; altinda menu hazir bekler.
func acilis_oynat() -> Acilis:
	var a := Acilis.new()
	pencere.get_parent().add_child(a)
	acilista = true
	a.bitti.connect(func() -> void: acilista = false)
	return a


func menude() -> bool:
	return ana_ekran != null and ana_ekran.visible


func ayar_ac() -> void:
	_ayar_dugme["menu"].visible = not menude()
	ayar_tazele()
	_ayar.visible = true


func _satildi(s: Dictionary) -> void:
	if sim.uzakta:
		return
	var y: Dictionary = Veri.yukler[s["yuk"]]
	var ek := "%s t %s x $%s" % [Tema.sayi(s["ton"]), tr(y["ad"]), Tema.sayi(s["fiyat"])]
	etiket.satis_ekle(s, ek)
	# onemli haberleri ezmesin: serit bosken gosterilir
	if _serit_kuyruk.is_empty() and _serit_t > 3.0:
		var m := tr("SATIS_SERIT").format([tr(y["ad"]), Tema.sayi(s["ton"]), Tema.sayi(s["fiyat"], 1), Tema.para(s["tutar"])])
		if s["kalite"] < 0.995:
			m += "  (%s)" % tr("SATIS_KARISIK" if y.get("sivi", false) else "SATIS_ISLAK").format([Tema.sayi((1.0 - s["kalite"]) * 100.0)])
		_serit_kuyruk.append([m, "satis"])


func sayfa_ac(ad: String) -> void:
	if kart.visible:
		sec_birak()
	for q in sayfalar:
		if q != ad:
			sayfalar[q].kapat()
	_sayfa_kap.visible = true
	gorev.dar(true)
	radar.visible = false
	sayfalar[ad].ac()
	sim.olay.emit("sayfa_" + ad, 1)
	_isaretle()


func sayfa_kapat() -> void:
	for q in sayfalar:
		sayfalar[q].kapat()
	_sayfa_kap.visible = false
	if not kart.visible:
		gorev.dar(false)
		radar.visible = true
	_isaretle()


func _alindi(id: String) -> void:
	kaydet_iste.emit()
	var g: Dictionary = sim.gl.tanim[id]
	bildir(tr("BILDIRIM_INSAAT_BASLADI").format([tr(g["ad"])]), "iyi")
	# yapilan is izlensin: kamera oraya gider
	sayfa_kapat()
	dunya.kamera.birak()
	var y: Array = g["yer"]
	dunya.kamera.odakla(Veri.yer(Vector3(y[0], y[1], y[2])), float(y[3]) * 1.15)


## Olayin oldugu yere gider.
func _olaya_git() -> void:
	var a := sim.olaylar.aktif
	if a.is_empty():
		return
	if a["rihtim"] >= 0:
		dunya.kamera.birak()
		dunya.kamera.odakla(dunya.vinc_yeri(a["rihtim"]), 300.0)
	elif a.has("bozuk") or a["tur"] == "sis":
		sekme("liman")
		dunya.kamera.birak()
		if a.has("bozuk"):
			dunya.kamera.odakla(dunya.bozuk_yeri(a["bozuk"]), 170.0)
		else:
			dunya.kamera.odakla(Vector3(dunya.bas_kamera()["x"], 0, dunya.bas_kamera()["z"]), 620.0)
	elif a["tur"] == "silo":
		_ac("silo")
		takip()
	elif a["tur"] == "tir":
		var k := sim.olaylar._tir(sim)
		if k:
			var y := sim.hatlar[a["hat"]].yol.konum(k.s)
			sekme("liman")
			dunya.kamera.birak()
			dunya.kamera.odakla(Veri.yer(Vector3(y.x, 0, y.y)), 170.0)
	elif a["tur"] == "firsat":
		sayfa_ac("piyasa")
	else:
		sekme("liman")


## Limani devretme: once bonus secilir, sonra bir kez daha sorulur.
func _devir_sor() -> void:
	var p := sim.devir_puani()
	if p <= 0:
		return
	var d: Dictionary = Veri.hedefler["devir"]["secim"]
	var l := []
	for k in d:
		l.append([k, d[k]["simge"], tr(d[k]["ad"]).format([int(roundf(p * float(d[k]["c"]) * 100.0))])])
	pencere.secim("liman", tr("DEVIR_BASLIK"), tr("DEVIR_SOR"), l, func(k: String) -> void:
		pencere.soru("uyari", tr("DEVIR_EMIN"), tr("DEVIR_EMIN_A").format([tr(Veri.liman_bilgi["ad"])]), tr("DEVIR_EVET"), tr("VAZGEC"), func(e: bool) -> void:
			if e:
				devret.emit(k)))


func _karttan_gelistir(id: String) -> void:
	if id.begins_with("#"):
		if id == "#mudur":
			sayfa_ac("ekip")
		elif id == "#sulama":
			sim.derin.sulama = not sim.derin.sulama
			kart.guncelle()
		elif id == "#fabrika":
			sim.fabrika.calis = not sim.fabrika.calis
			kart.guncelle()
		elif id == "#tur":
			sim.yolcu.tur_duzenle(sim)
			kart.guncelle()
	elif sim.gelistir(id):
		sec_birak()
		_alindi(id)


# ------------------------------------------------------------------ hikaye
## Siradaki hikaye penceresi, ekranda baska pencere ya da sayfa yokken acilir.
func _hikaye(dt: float) -> void:
	var h := sim.hikaye
	_hk_t = 0.0 if h.sunu.is_empty() or pencere.visible or sayfa() != "" else _hk_t + dt
	if _hk_t < 0.6:
		return
	_hk_t = 0.0
	var id: String = h.sunu["id"]
	var b := h.bolum(id)
	if b.is_empty():
		h.sunu = {}
		return
	var ek := []
	var sec := []
	if h.sunu["secimli"]:
		for i in b["secim"].size():
			var s: Dictionary = b["secim"][i]
			var e := PackedStringArray()
			var p := h.tutar(s, sim)
			if p != 0.0:
				e.append(("+" if p > 0.0 else "") + Tema.para(p))
			if float(s.get("itibar", 0.0)) != 0.0:
				e.append(("+ " if s["itibar"] > 0 else "- ") + tr("HK_ITIBAR"))
			sec.append([tr(Hikaye.anahtar(id, "S%d" % i)), "   ".join(e)])
	elif h.sunu["metin"] == "K" and float(b["gorev"].get("odul_dk", 0.0)) > 0.0:
		ek.append(["hediye", tr("GOREV_TAMAM"), "+" + Tema.para(h.etki_dk(float(b["gorev"]["odul_dk"]), sim)), Tema.IYI])
	if b.has("son") or h.sunu["metin"] == "K":
		kutlama()
	pencere.hikaye(b["kisi"], tr(Hikaye.anahtar(id, "B")), tr(Hikaye.anahtar(id, h.sunu["metin"])), ek, sec, func(n: int) -> void:
		h.cevap(n, sim)
		if not h.gorev.is_empty():
			bildir(tr("HK_GOREV_YENI").format([tr(Hikaye.anahtar(id, "G"))]), "bilgi")
		if b.has("son"):
			dunya.havai_fisek(dunya.rihtim_yeri(0))
		kaydet_iste.emit())


## Defterden eski bir bolum yeniden okunur.
func _bolum_oku(i: int) -> void:
	var q: Array = sim.hikaye.gecmis[i]
	var b := sim.hikaye.bolum(q[0])
	if b.is_empty() or (not sim.hikaye.sunu.is_empty() and sim.hikaye.sunu["id"] == q[0]):
		return
	pencere.hikaye(b["kisi"], tr(Hikaye.anahtar(q[0], "B")), sim.hikaye.okunan(i), [], [], func(_n: int) -> void: pass)


func _seviye_atladi(sv: int, odul: float) -> void:
	var a: Array = Veri.seviyeler["acilan"]
	var yeni := {}
	if Veri.liman == "ana":
		for b in Veri.limanlar:
			if int(b.get("kilit", 0)) == sv:
				yeni = b
				if get_tree().current_scene.get("kayitli"):
					Kayit.liman_ac(b["id"])
	pencere.seviye(sv, odul, a[sv - 1] if sv <= a.size() else [], yeni, limanlar.ac)
	kutlama()
	kaydet_iste.emit()


## Ana ekrandayken beklenir; pencere limana girince acilir.
func hosgeldin(sn: float, tutar: float, gemi: int, ton: float) -> void:
	if menude():
		_hosgeldin = hosgeldin.bind(sn, tutar, gemi, ton)
		return
	var c: Dictionary = Veri.denge["cevrimdisi"]
	pencere.hosgeldin(sn, tutar, sim.gl.seviye["mudur"] > 0, sn >= float(c["azami_saat"]) * 3600.0 - 1.0, gemi, ton)
	if _dukkanli():
		pencere.odul_ekle(dukkan)


func _rozet_koy(ad: String, m: String) -> void:
	_rozet[ad][0].visible = m != ""
	_rozet[ad][1].text = m


func _rozetler() -> void:
	var n := 0
	for g in sim.gl.liste:
		if sim.gelistirme_durumu(g["id"]) == "":
			n += 1
	_rozet_koy("gelistir", str(n) if n > 0 else "")
	_rozet_koy("sozlesme", "!" if sim.ihracat.yeni or (sim.sozlesme.yeni and sim.sozlesme.aktif.is_empty()) else "")
	var b := sim.bekleyen_gemi()
	_rozet_koy("gemi", "!" if b and b.rihtim < 0 else "")
	var eg := 0
	for r in Ekip.ROL:
		if sim.ekip.egitim_durumu(r, sim) == "":
			eg += 1
	_rozet_koy("ekip", str(eg) if eg > 0 else "")
	_rozet_koy("piyasa", "!" if sim.bant_dolu_sebep else "")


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
	v.add_child(Tema.yazi(tr("AYAR_DIL"), 30, Tema.SOLUK))
	var hd := GridContainer.new()
	hd.columns = 3
	for ara in ["h_separation", "v_separation"]:
		hd.add_theme_constant_override(ara, 12)
	v.add_child(hd)
	for q in DILLER:
		var b := Tema.dugme(tr("DIL_OTO") if q == "" else DILLER[q])
		b.pressed.connect(func() -> void:
			if dil != q:
				dil_degisti.emit(q))
		hd.add_child(b)
		_ayar_dugme["dil_" + q] = b
	var f := Tema.dugme("")
	f.pressed.connect(func() -> void: fps_sec(not fps_goster))
	v.add_child(f)
	_ayar_dugme["fps"] = f
	v.add_child(Tema.yazi(tr("AYAR_SES"), 30, Tema.SOLUK))
	var hs := GridContainer.new()
	hs.columns = 2
	for ara in ["h_separation", "v_separation"]:
		hs.add_theme_constant_override(ara, 12)
	v.add_child(hs)
	for q in ["efekt", "ortam", "muzik"] + (["titresim"] if Ses.titresir() else []):
		var b := Tema.dugme("")
		b.pressed.connect(func() -> void:
			set(q, not get(q))
			ses_degisti.emit()
			ayar_tazele())
		hs.add_child(b)
		_ayar_dugme[q] = b
	if Bildirimler.destek():
		v.add_child(Tema.yazi(tr("AYAR_BILDIRIM"), 30, Tema.SOLUK))
		var bl := Tema.dugme("")
		bl.pressed.connect(func() -> void:
			bildirim_degisti.emit(not Bildirimler.acik)
			ayar_tazele())
		v.add_child(bl)
		_ayar_dugme["bildirim"] = bl
	if _dukkanli():
		var gz := Tema.dugme(tr("REKLAM_GIZLILIK"))
		gz.pressed.connect(dukkan.gizlilik_ac)
		v.add_child(gz)
		_ayar_dugme["gizlilik"] = gz
	if FileAccess.file_exists(COKME):
		var ck := Tema.dugme(tr("COKME_KOPYALA"))
		ck.pressed.connect(func() -> void:
			DisplayServer.clipboard_set(FileAccess.get_file_as_string(COKME))
			ck.text = tr("COKME_KOPYALANDI"))
		v.add_child(ck)
	var gp := Tema.dugme(tr("GIZLILIK_POLITIKASI"))
	gp.pressed.connect(func() -> void: OS.shell_open(Veri.dukkan["gizlilik_adres"]))
	v.add_child(gp)
	var y := Tema.dugme(tr("MENU_DON"))
	y.pressed.connect(func() -> void:
		k.visible = false
		ana_ekran_iste.emit())
	v.add_child(y)
	_ayar_dugme["menu"] = y
	var n := Tema.yazi(tr("KAYIT_BILGI" if OS.is_userfs_persistent() else "KAYIT_KALICI_DEGIL"), 26, Tema.SOLUK if OS.is_userfs_persistent() else Tema.UYARI)
	n.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(n)
	v.add_child(Tema.yazi("%s  |  %s" % [ProjectSettings.get_setting("application/config/version"), tr("SURUM")], 26, Tema.SOLUK))
	var z := Tema.dugme(tr("KAPAT"), true)
	var kapa := func() -> void: k.visible = false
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
	if ana_ekran:
		ana_ekran.bosluk_ver(ust, alt)
		limanlar.bosluk_ver(ust, alt)
	_kok.add_theme_constant_override("margin_top", int(16 + ust))
	_kok.add_theme_constant_override("margin_bottom", int(16 + alt))
	_kok.add_theme_constant_override("margin_left", 16)
	_kok.add_theme_constant_override("margin_right", 16)


# ------------------------------------------------------------------ secim ve kamera
func dokun(ekran: Vector2) -> void:
	if sayfa() != "":
		sayfa_kapat()
		return
	var acil := etiket.acil_bul(ekran)
	var r := dunya.sec(ekran) if acil < -1 else {"tur": "sivi", "no": acil}
	match r.get("tur", ""):
		"rihtim":
			rihtima_al(r["no"])
		"gemi":
			gemi_sec(r["gemi"])
		"vinc":
			vinc_sec(r["no"])
		"silo":
			_ac("silo")
			takip()
		"saha":
			_ac("saha")
			takip()
		"sivi":
			_ac("sivi", r["no"])
			takip()
		"tren":
			_ac("tren", r["id"])
			takip()
		"derin":
			_ac("derin")
			takip()
		"fabrika", "yolcu":
			_ac(r["tur"])
			takip()
		"yapi":
			_ac("yapi", r["id"])
		"kamyon":
			_ac("kamyon", r["kamyon"])
			takip()
		"bolge":
			_ac("bolge", r["bolge"])
		_:
			sec_birak()


func _sivi_karari(ne: String, no: int) -> void:
	var s := sim.sivi
	match ne:
		"vana":
			s.vana_kapat(sim)
		"onar":
			s.onar(sim)
		"bakim":
			if s.bakim_yap(sim):
				bildir(tr("BILDIRIM_BAKIM_BASLADI"), "bilgi")
		"yika":
			s.tank_temizle(kart.kirli_tank(no), sim)
		"titiz":
			s.titiz = not s.titiz
		"siparis":
			# karisik, sonra sirayla urunler
			var l := [""] + Veri.yukler.keys().filter(func(id: String) -> bool: return Veri.yukler[id].get("sivi", false))
			s.siparis = l[(l.find(s.siparis) + 1) % l.size()]
	kart.guncelle()


func _silo_yeri() -> Vector3:
	var s: Dictionary = Veri.harita["silo"]
	return Veri.yer(Vector3(SiloGorsel.silo_x(Veri.harita, 0) - (sim.silolar.size() - 1) * s["ara"] * 0.5 + 4.0, 24, s["z"] + 4))


func _ac(t: String, n: Variant = null) -> void:
	if sayfa() != "":
		sayfa_kapat()
	kart.ac(t, n)
	gorev.dar(true)
	radar.visible = false
	dunya.secim_goster(dunya.gemiler.get(n.no) if t == "gemi" else null)
	_isaretle()


func gemi_sec(g: Gemi) -> void:
	_ac("gemi", g)
	sim.olay.emit("gemi_secildi", 1)
	takip()


func vinc_sec(n := 0) -> void:
	_ac("vinc", n)
	sim.olay.emit("vinc_secildi", 1)
	takip()


func sec_birak() -> void:
	kart.kapat()
	if sayfa() == "":
		gorev.dar(false)
		radar.visible = true
	dunya.secim_goster(null)
	dunya.kamera.birak()
	_isaretle()


func takip() -> void:
	var k := dunya.kamera
	match kart.tur:
		"fabrika":
			k.birak()
			k.odakla(Veri.yer(Vector3(-86, 0, -236)), 360.0)
		"yolcu":
			k.birak()
			k.odakla(Veri.yer(Vector3(382, 0, -350)), 560.0)
		"derin":
			k.birak()
			k.odakla(Veri.yer(Vector3(246, 0, -220)), 300.0)
		"sivi":
			k.birak()
			var h: Dictionary = Veri.harita["sivi"]
			var y := Vector3(-116, 0, -92)
			if not sim.sivi.sizinti.is_empty():
				var q: Array = h["sizinti"][sim.sivi.sizinti["yer"]]
				y = Vector3(q[0], 0, q[2])
			k.odakla(Veri.yer(y), 240.0)
		"tren":
			var id: String = kart.nesne
			var d := sim.demiryolu
			var rz: float = Veri.harita["demiryolu"]["ray_z"][id]
			if d.katar[id]["durum"] == 0:
				k.birak()
				k.odakla(Vector3(float(Veri.harita["demiryolu"]["dur"][id]) - 45.0, 0, rz), 300.0)
			else:
				k.izle(func() -> Vector3:
					var t: Dictionary = d.katar[id]
					return Vector3(clampf(t["x"] - d.boy(t) * 0.5, -240.0, 320.0), 0, rz) if t["durum"] > 0 else k.hedef, 300.0)
		"gemi":
			var g: Gemi = kart.nesne
			var gv: GemiGorsel = dunya.gemiler.get(g.no)
			if gv == null:
				return
			if not g.dokme():
				k.izle(func() -> Vector3: return gv.global_position + Vector3(0, 9, 0) if is_instance_valid(gv) else k.hedef, 500.0 if g.dev() else 380.0)
			elif g.durum == Gemi.Durum.DEMIR:
				# gemi ve rihtimlar ayni karede gorunsun
				k.birak()
				var iki := sim.iskeleler[1].acik
				var o := (dunya.rihtim_yeri(0) + dunya.rihtim_yeri(1)) * 0.5 if iki else dunya.rihtim_yeri(0)
				k.odakla((gv.position + o) * 0.5 + Vector3(4, 0, 8), 800.0 if iki else 690.0)
			else:
				k.izle(func() -> Vector3: return gv.global_position + Vector3(0, 9, 0) if is_instance_valid(gv) else k.hedef, 270.0)
		"vinc":
			var n: int = kart.nesne
			k.izle(func() -> Vector3: return dunya.vinc_yeri(n) + Vector3(0, 13, 0), 150.0 if n < 2 else (300.0 if n == 4 else 210.0))
		"kamyon":
			var no: int = kart.nesne.no
			k.izle(func() -> Vector3:
				var y := dunya.kamyon_gorsel(no)
				return y.position + Vector3(0, 2, 0) if y else k.hedef, 105.0)
		"saha":
			k.birak()
			var yan := sim.konteyner.yanlislar()
			if yan.is_empty():
				k.odakla(Vector3(98, 0, 52), 330.0)
			else:
				k.odakla(sim.konteyner.yer_konum(yan[0][0], yan[0][1]), 190.0)
		"silo":
			k.birak()
			k.odakla(_silo_yeri(), 225.0)


func rihtima_al(n: int) -> void:
	var g: Gemi = kart.nesne if kart.tur == "gemi" else sim.bekleyen_gemi()
	if g == null or not sim.rihtim_ver(g, n):
		return
	_ac("gemi", g)
	takip()


func sekme(ad: String) -> void:
	match ad:
		"liman":
			sayfa_kapat()
			sec_birak()
			var b: Dictionary = dunya.bas_kamera()
			dunya.kamera.odakla(Vector3(b["x"], 0, b["z"]), b["uzaklik"])
		"gemi":
			var l: Array = sim.gemiler.filter(func(g: Gemi) -> bool: return g.durum < Gemi.Durum.AYRILMA)
			if l.is_empty():
				bildir(tr("GEMI_YOK"), "bilgi")
				return
			# once rihtim bekleyen, sonra sirayla
			var bek := sim.bekleyen_gemi()
			if kart.tur != "gemi":
				_gemi_sira = maxi(0, l.find(bek if bek and bek.rihtim < 0 else sim.rihtimdaki_gemi(0)))
			else:
				_gemi_sira = l.find(kart.nesne) + 1
			gemi_sec(l[_gemi_sira % l.size()])
		_:
			if sayfa() == ad:
				sayfa_kapat()
			else:
				sayfa_ac(ad)


func _isaretle() -> void:
	var a := sayfa()
	if a == "":
		a = {"gemi": "gemi", "": "liman"}.get(kart.tur, "")
	for k in _sekme:
		var b: Button = _sekme[k]
		if k == a:
			Tema.dugme_stili(b, "", Color(0.10, 0.36, 0.58), Tema.VURGU)
		else:
			Tema.dugme_stili(b, "", Color(1, 1, 1, 0.0), Color(1, 1, 1, 0.0))


## Ogretici okunun gosterecegi 3D nokta.
func _ogretici_hedef() -> Variant:
	if _ayar.visible or pencere.visible or sayfa() != "":
		return null
	match _gorev_gor:
		"gemi_sec":
			for gv in dunya.gemiler.values():
				return gv.position + Vector3(0, 40, 0)
		"rihtim_ver":
			var g := sim.bekleyen_gemi()
			if g and kart.tur != "gemi":
				return dunya.gemiler[g.no].position + Vector3(0, 40, 0) if dunya.gemiler.has(g.no) else null
			if g and g.dokme() and dunya.rihtim_acik(0):
				return dunya.rihtim_yeri(0) + Vector3(0, 22, 0)
	return null


## Ogretici gorevinin istedigi sekme yanip soner.
func _sekme_isareti() -> void:
	var ad: String = {"vinc_gelistir": "gelistir", "filo": "gelistir", "bant": "gelistir", "silo": "gelistir", "rihtim2": "gelistir", "mudur": "gelistir", "ihracat": "gelistir", "atolye": "gelistir", "ihracat_1": "sozlesme", "ihracat_4": "sozlesme", "sozlesme_6": "sozlesme", "konteyner": "gelistir", "sts2": "gelistir", "sivi": "gelistir", "demiryolu": "gelistir", "derin": "gelistir", "fabrika": "gelistir", "yolcu": "gelistir", "egitim": "ekip",
		"tut": "piyasa", "sozlesme": "sozlesme"}.get(_gorev_gor, "")
	if ad == "gelistir" and not _rozet["gelistir"][0].visible:
		ad = ""
	for k in _sekme:
		_sekme[k].self_modulate = Color.WHITE.lerp(Color(1.7, 1.45, 0.7), 0.5 + 0.5 * sin(_t * 5.0)) if k == ad and sayfa() != ad else Color.WHITE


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
		var r: Color = {"iyi": Tema.IYI, "uyari": Tema.UYARI, "kotu": Tema.KOTU, "satis": Tema.IYI, "bilgi": Tema.VURGU}.get(q[1], Tema.VURGU)
		_serit_s.texture = Tema.simge_doku({"iyi": "tamam", "uyari": "uyari", "kotu": "uyari", "satis": "kamyon"}.get(q[1], "bilgi"))
		_serit_s.self_modulate = r
		_serit_t = 0.0
	_serit_k.modulate.a = 1.0 if _serit_t < 6.0 else maxf(0.55, 1.0 - (_serit_t - 6.0) * 0.5)
	_serit.modulate.a = smoothstep(0.0, 0.25, _serit_t)


## Android geri tusu: once acik pencere, sonra kart kapanir; cikmak icin iki kez basilir.
func geri() -> bool:
	if _ayar.visible:
		_ayar.visible = false
	elif pencere.visible and not menude():
		pencere.kapat()
	elif sayfa() != "" and not menude():
		sayfa_kapat()
	elif kart.visible and not menude():
		sec_birak()
	elif limanlar.visible:
		limanlar.kapat()
	elif menude():
		return false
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
	for q in DILLER:
		var bu: bool = q == dil
		Tema.dugme_stili(_ayar_dugme["dil_" + q], "", Color(0.10, 0.45, 0.76) if bu else Tema.ZEMIN2, Color(0.42, 0.78, 1.0) if bu else Tema.CIZGI)
	for k in ["oto", "dusuk", "yuksek"]:
		var sec: bool = k == kalite
		Tema.dugme_stili(_ayar_dugme[k], "", Color(0.10, 0.45, 0.76) if sec else Tema.ZEMIN2, Color(0.42, 0.78, 1.0) if sec else Tema.CIZGI)
	var f: Button = _ayar_dugme["fps"]
	f.text = tr("FPS_GOSTER")
	for k in ["efekt", "ortam", "muzik", "titresim"]:
		if not _ayar_dugme.has(k):
			continue
		var ac: bool = get(k)
		_ayar_dugme[k].text = "%s: %s" % [tr("SES_" + k.to_upper()), tr("SES_ACIK" if ac else "SES_KAPALI")]
		Tema.dugme_stili(_ayar_dugme[k], "", Color(0.10, 0.45, 0.76) if ac else Tema.ZEMIN2, Color(0.42, 0.78, 1.0) if ac else Tema.CIZGI)
	if _ayar_dugme.has("gizlilik"):
		_ayar_dugme["gizlilik"].visible = dukkan.durum.get("gizlilik", false)
	if _ayar_dugme.has("bildirim"):
		var b: Button = _ayar_dugme["bildirim"]
		var a := Bildirimler.acik
		b.text = tr("BILDIRIM_ACIK" if a and not Bildirimler.engelli() else ("BILDIRIM_ENGELLI" if a else "BILDIRIM_KAPALI"))
		Tema.dugme_stili(b, "", Color(0.10, 0.45, 0.76) if a else Tema.ZEMIN2, Color(0.42, 0.78, 1.0) if a else Tema.CIZGI)
	Tema.dugme_stili(f, "", Color(0.10, 0.45, 0.76) if fps_goster else Tema.ZEMIN2, Color(0.42, 0.78, 1.0) if fps_goster else Tema.CIZGI)


# ------------------------------------------------------------------ kare guncelleme
func guncelle(dt: float) -> void:
	if menude():
		ana_ekran.guncelle(dt, dunya.kamera)
		pencere.guncelle(dt)
		return
	_para_g = lerpf(_para_g, sim.para, 1.0 - exp(-dt * 7.0))
	if absf(_para_g - sim.para) < 1.0:
		_para_g = sim.para
	_para.text = Tema.para(_para_g)
	var g := sim.dakikalik_gelir()
	_gelir.text = "+%s/%s" % [Tema.para(g), tr("DK")] if g > 0.0 else ""
	_itibar.text = Tema.sayi(sim.itibar / 20.0, 1)
	_itibar.add_theme_color_override("font_color", Tema.KOTU if sim.itibar < 30.0 else (Tema.UYARI if sim.itibar < 50.0 else Tema.YAZI))
	var b: Dictionary = Veri.denge["baslangic"]
	var gun := Time.get_unix_time_from_datetime_dict({"year": int(b["yil"]), "month": int(b["ay"]), "day": int(b["gun"]), "hour": 0, "minute": 0, "second": 0}) + sim.gecen_gun() * 86400
	var td := Time.get_datetime_dict_from_unix_time(int(gun))
	var s := sim.gun_saati()
	_tarih.text = "%d %s %d  |  %02d:%02d" % [td["day"], tr("AY_%d" % td["month"]), td["year"], int(s), int(fmod(s, 1.0) * 60.0)]
	_hava.text = tr("OLAY_FIRTINA" if sim.olaylar.firtina else Veri.yagis_metni(Veri.hava["durumlar"][sim.hava]["ad"])) if hiz > 0.0 else tr("DURAKLADI")
	var gece := s < 5.8 or s > 20.6
	_hava_s.texture = Tema.simge_doku({"acik": "ay" if gece else "gunes", "bulutlu": "bulut", "yagmur": Veri.yagis()}[sim.hava])
	_hava_s.self_modulate = {"acik": Color(0.75, 0.85, 1.0) if gece else Tema.UYARI, "bulutlu": Tema.SOLUK, "yagmur": Tema.VURGU}[sim.hava]
	_t += dt
	_sv.text = str(sim.liman_seviyesi)
	_xp.value = sim.xp_orani()
	if kart.visible:
		if (kart.tur == "gemi" and kart.nesne.durum == Gemi.Durum.GITTI) or (kart.tur == "kamyon" and not sim.hatlar.any(func(h: KamyonHatti) -> bool: return h.kamyonlar.has(kart.nesne))) or (kart.tur == "bolge" and sim.bolge_acik(kart.nesne["id"])):
			sec_birak()
		else:
			kart.hiz = hiz
			kart.guncelle()
	# demirdeki gemi seciliyken uygun rihtimlar isaretlenir
	var degisti := false
	for n in Veri.harita["rihtimlar"].size():
		var ac: bool = kart.tur == "gemi" and kart.nesne.durum == Gemi.Durum.DEMIR and kart.nesne.rihtim < 0 and sim.rihtim_uygun(kart.nesne, n) and sim.rihtim_bos(n)
		if ac != dunya.rihtim_acik(n):
			dunya.rihtim_goster(n, ac)
			degisti = degisti or ac
	if degisti and dunya.kamera.takip.is_valid():
		takip()
	if kart.tur == "gemi" and dunya.gemiler.has(kart.nesne.no):
		dunya.secim_goster(dunya.gemiler[kart.nesne.no])
	gorev.hiz = hiz
	gorev.guncelle(dt)
	_hikaye(dt)
	olay_k.guncelle(not _sayfa_kap.visible and not kart.visible)
	_gorev_gor = sim.gorev.siradaki(sim.liman_seviyesi)
	_rozetler()
	_sekme_isareti()
	for ad in sayfalar:
		sayfalar[ad].guncelle(dt)
	pencere.guncelle(dt)
	_sayfa_kap.custom_minimum_size.y = get_viewport().get_visible_rect().size.y * 0.56
	if radar.visible:
		radar.guncelle(dt)
	_serit_guncelle(dt)
	etiket.alan = Rect2(Vector2(16, _bosluk.global_position.y), Vector2(etiket.size.x - 32, _bosluk.size.y))
	etiket.guncelle(dt)
	# kart acikken nesne kartin ustunde kalan alanin ortasinda dursun
	var g2 := get_viewport().get_visible_rect().size
	var fark := (g2.y * 0.5 - etiket.alan.get_center().y) / g2.y if kart.visible or _sayfa_kap.visible else 0.02
	_kay = lerpf(_kay, fark, 1.0 - exp(-dt * 5.0))
	dunya.kamera.v_offset = -_kay * 2.0 * tan(deg_to_rad(dunya.kamera.fov * 0.5)) * dunya.kamera.uzaklik
	if fps_goster:
		_fps.text = "%d FPS  |  %d cizim" % [Engine.get_frames_per_second(), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)]
