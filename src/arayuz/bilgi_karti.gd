class_name BilgiKarti
extends PanelContainer
## Secilen gemi, vinc, silo, kamyon, yapi ya da arsanin bilgi karti.

signal kapandi
signal rihtima_al(no: int)
signal sayfa_iste(ad: String)
signal gelistir_iste(id: String)
signal takip_iste
signal yagmur_karari
signal saha_karari(ne: String)
signal sivi_karari(ne: String, no: int)
signal tren_karari(ne: String, id: String)

var sim: LimanSim
var tur := ""
var nesne: Variant = null
var hiz := 1.0

var _simge: TextureRect
var _baslik: Label
var _durum: Label
var _durum_k: PanelContainer
var _cubuk: ProgressBar
var _ambar: HBoxContainer
var _ambarlar: Array = []
var _izgara: GridContainer
var _hucre: Array = []
var _silo: HBoxContainer
var _silolar: Array = []
var _not: Label
var _dugmeler: HBoxContainer
var _b_rihtim: Array[Button] = []
var _b_sayfa: Button
var _b_gelistir: Button
var _sayfa := ""
var _gelistir := ""
var _b_takip: Button
var _b_yagmur: Button
var _b_saha := {}
var _dugmeler2: HBoxContainer
var _b_sivi := {}
var _b_tren := {}


func kur(s: LimanSim) -> void:
	sim = s
	add_theme_stylebox_override("panel", Tema.kutu(Tema.ZEMIN, 18, Tema.CIZGI, 20))
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	var v := Tema.kutu_sutun(14)
	add_child(v)
	var h := Tema.kutu_satir(14)
	v.add_child(h)
	_simge = Tema.simge("gemi", 54, Tema.VURGU)
	h.add_child(_simge)
	_baslik = Tema.yazi("", 40, Tema.YAZI, true)
	_baslik.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_baslik.clip_text = true
	h.add_child(_baslik)
	_durum_k = Tema.panel(Tema.ZEMIN2, 8)
	_durum_k.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_durum_k.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(_durum_k)
	_durum = Tema.yazi("", 26, Tema.VURGU, true)
	_durum_k.add_child(_durum)
	var x := Button.new()
	x.icon = Tema.simge_doku("kapat")
	x.expand_icon = true
	x.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	x.focus_mode = Control.FOCUS_NONE
	x.custom_minimum_size = Vector2(76, 76)
	x.pressed.connect(func() -> void: kapandi.emit())
	h.add_child(x)
	_cubuk = Tema.cubuk(Tema.VURGU, 16)
	v.add_child(_cubuk)
	_ambar = Tema.kutu_satir(12)
	v.add_child(_ambar)
	for i in 3:
		var k := Tema.kutu_sutun(4)
		k.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var l := Tema.yazi("", 25, Tema.SOLUK)
		var c := Tema.cubuk(Tema.VURGU, 12)
		k.add_child(l)
		k.add_child(c)
		_ambar.add_child(k)
		_ambarlar.append([l, c])
	_silo = Tema.kutu_satir(12)
	v.add_child(_silo)
	for i in 6:
		var k := Tema.kutu_sutun(4)
		k.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var c := Tema.cubuk(Tema.VURGU, 16)
		c.fill_mode = ProgressBar.FILL_BOTTOM_TO_TOP
		c.custom_minimum_size = Vector2(0, 118)
		c.add_theme_stylebox_override("background", Tema.kutu(Color(0.02, 0.05, 0.08, 0.9), 10))
		var l := Tema.yazi("", 24, Tema.YAZI, true)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var l2 := Tema.yazi("", 21, Tema.SOLUK)
		l2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		k.add_child(c)
		k.add_child(l)
		k.add_child(l2)
		_silo.add_child(k)
		_silolar.append([c, l, l2])
	_izgara = GridContainer.new()
	_izgara.columns = 2
	_izgara.add_theme_constant_override("h_separation", 12)
	_izgara.add_theme_constant_override("v_separation", 12)
	_izgara.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(_izgara)
	for i in 6:
		var p := PanelContainer.new()
		p.add_theme_stylebox_override("panel", Tema.kutu(Color(1, 1, 1, 0.045), 10, Color.TRANSPARENT, 12))
		p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		p.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var q := Tema.kutu_satir(8)
		var a := Tema.yazi("", 27, Tema.SOLUK)
		a.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var b := Tema.yazi("", 33, Tema.YAZI, true)
		q.add_child(a)
		q.add_child(b)
		p.add_child(q)
		_izgara.add_child(p)
		_hucre.append([p, a, b])
	_not = Tema.yazi("", 28, Tema.SOLUK)
	_not.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_not)
	_dugmeler = Tema.kutu_satir(12)
	v.add_child(_dugmeler)
	for i in Veri.harita["rihtimlar"].size():
		var b := Tema.dugme("", true)
		b.pressed.connect(func() -> void: rihtima_al.emit(i))
		_dugmeler.add_child(b)
		_b_rihtim.append(b)
	_b_gelistir = Tema.dugme("", true)
	_b_gelistir.pressed.connect(func() -> void: gelistir_iste.emit(_gelistir))
	_dugmeler.add_child(_b_gelistir)
	_b_sayfa = Tema.dugme("")
	_b_sayfa.pressed.connect(func() -> void: sayfa_iste.emit(_sayfa))
	_dugmeler.add_child(_b_sayfa)
	_b_yagmur = Tema.dugme("")
	_b_yagmur.pressed.connect(func() -> void: yagmur_karari.emit())
	_dugmeler.add_child(_b_yagmur)
	for q in ["duzelt", "duzenle", "kural"]:
		var b := Tema.dugme("", q == "duzelt")
		b.pressed.connect(func() -> void: saha_karari.emit(q))
		_dugmeler.add_child(b)
		_b_saha[q] = b
	_b_takip = Tema.dugme(tr("TAKIP_ET"))
	_b_takip.pressed.connect(func() -> void: takip_iste.emit())
	_dugmeler.add_child(_b_takip)
	_dugmeler2 = Tema.kutu_satir(12)
	v.add_child(_dugmeler2)
	for q in ["vana", "onar", "bakim", "yika"]:
		var b := Tema.dugme("", q == "vana" or q == "onar")
		b.pressed.connect(func() -> void: sivi_karari.emit(q, int(nesne)))
		_dugmeler.add_child(b)
		_dugmeler.move_child(b, 0)
		_b_sivi[q] = b
	for q in ["siparis", "titiz"]:
		var b := Tema.dugme("")
		b.pressed.connect(func() -> void: sivi_karari.emit(q, int(nesne)))
		_dugmeler2.add_child(b)
		_b_sivi[q] = b
	for q in ["yolla", "sefer", "oteki"]:
		var b := Tema.dugme("", q == "yolla")
		b.pressed.connect(func() -> void: tren_karari.emit(q, str(nesne)))
		(_dugmeler if q == "yolla" else _dugmeler2).add_child(b)
		if q == "yolla":
			_dugmeler.move_child(b, 0)
		_b_tren[q] = b


func ac(t: String, n: Variant = null) -> void:
	tur = t
	nesne = n
	visible = true
	_cubuk.visible = t in ["gemi", "kamyon", "vinc", "saha", "tren", "fabrika", "yolcu"]
	_ambar.visible = t == "gemi"
	_silo.visible = t == "silo" or t == "sivi"
	_izgara.visible = t != "bolge"
	_dugmeler.visible = true
	_not.visible = false
	for b in _b_rihtim:
		b.visible = false
	for q in _b_saha:
		_b_saha[q].visible = false
	for q in _b_sivi:
		_b_sivi[q].visible = t == "sivi"
	for q in _b_tren:
		_b_tren[q].visible = t == "tren"
	_dugmeler2.visible = t == "sivi" or t == "tren"
	_b_gelistir.visible = false
	_b_sayfa.visible = t in ["vinc", "silo", "saha", "sivi", "tren", "derin", "fabrika", "yolcu"]
	_sayfa = "piyasa" if t == "silo" else "gelistir"
	_b_sayfa.text = tr("SEKME_PIYASA" if t == "silo" else "SEKME_GELISTIR")
	_b_yagmur.visible = t == "vinc" or t == "gemi"
	_b_takip.visible = not t in ["bolge", "yapi", "saha", "sivi", "derin", "fabrika", "yolcu"]
	_simge.texture = Tema.simge_doku({"gemi": "gemi", "vinc": "vinc", "silo": "depo", "kamyon": "kamyon", "bolge": "kilit", "yapi": "mudur", "saha": "istif", "sivi": "damla", "tren": "tren", "derin": "liman", "fabrika": "depo", "yolcu": "gemi"}[t])
	guncelle()


func kapat() -> void:
	visible = false
	tur = ""
	nesne = null


func _hucreler(d: Array) -> void:
	for i in 6:
		_hucre[i][0].visible = i < d.size()
		if i < d.size():
			_hucre[i][1].text = tr(d[i][0])
			_hucre[i][2].text = d[i][1]
			_hucre[i][2].add_theme_color_override("font_color", d[i][2] if d[i].size() > 2 else Tema.YAZI)


func _dur(m: String, renk := Tema.VURGU) -> void:
	_durum_k.visible = m != ""
	_durum.text = m
	_durum.add_theme_color_override("font_color", renk)


func _dolgu(c: ProgressBar, renk: Color, oran: float) -> void:
	c.value = oran
	(c.get_theme_stylebox("fill") as StyleBoxFlat).bg_color = renk


func guncelle() -> void:
	match tur:
		"gemi":
			_gemi(nesne)
		"vinc":
			_vinc(int(nesne))
		"yapi":
			_mudur()
		"derin":
			_derin()
		"fabrika":
			_fabrika()
		"yolcu":
			_yolcu()
		"silo":
			_depo()
		"kamyon":
			_kamyon(nesne)
		"bolge":
			_bolge(nesne)
		"saha":
			_saha()
		"sivi":
			_sivi(int(nesne))
		"tren":
			_tren(str(nesne))
	if _b_yagmur.visible:
		_b_yagmur.text = tr(Veri.yagis_metni("YAGMURDA_DEVAM" if sim.yagmurda_devam else "YAGMURDA_DUR"))


func _sure_yaz(sn: float) -> String:
	return Tema.sure(sn / maxf(hiz, 1.0))


func _bolge(b: Dictionary) -> void:
	_baslik.text = tr(b["ad"])
	_not.visible = true
	_cubuk.visible = false
	_b_gelistir.visible = true
	var id: String = b["gelistirme"]
	_gelistir = id
	var d := sim.gelistirme_durumu(id)
	_not.text = tr("ACIKLAMA_" + id.to_upper())
	var s := sim.gl.sonraki(id)
	if d == "insaat":
		_dur(Tema.sure(sim.gl.insaat[id]["sure"] - sim.gl.insaat[id]["t"]), Tema.UYARI)
		_cubuk.visible = true
		_dolgu(_cubuk, Tema.UYARI, sim.gl.ilerleme(id))
		_b_gelistir.visible = false
		_dugmeler.visible = false
	elif not s.is_empty():
		_dur("%s %d" % [tr("SEVIYE"), int(s["sv"])] if d == "seviye" else tr("ARSA_HAZIR"), Tema.UYARI if d == "seviye" else Tema.IYI)
		_b_gelistir.text = "%s  %s" % [tr("KUR"), Tema.para(s["maliyet"])]
		_b_gelistir.disabled = d != ""
	else:
		_dur("")


func _mudur() -> void:
	_baslik.text = tr("GL_MUDUR")
	_dur("%s %d" % [tr("SV"), sim.gl.seviye["mudur"]])
	_hucreler([
		["CEVRIMDISI_SAAT", Tema.para(sim.cevrimdisi_saatlik()), Tema.IYI],
		["CEVRIMDISI_AZAMI", "%d %s" % [int(Veri.denge["cevrimdisi"]["azami_saat"]), tr("SAAT_KISA")]]])
	_not.visible = true
	_not.text = tr("MUDUR_NOT")
	_b_gelistir.visible = true
	_b_gelistir.disabled = false
	_gelistir = "#mudur"
	_b_gelistir.text = tr("EKIP_BASLIK")
	_b_sayfa.visible = true


## Derin su rihtiminin sahasi: yiginlar, fabrika bandi ve toz.
func _derin() -> void:
	var d := sim.derin
	_baslik.text = tr("GL_DERIN")
	var o := d.ton() / maxf(d.kapasite(), 1.0)
	_dur(Tema.yuzde(o * 100.0), Tema.KOTU if o > 0.9 else (Tema.UYARI if o > 0.7 else Tema.VURGU))
	var l := []
	for i in d.yigin.size():
		var q: Dictionary = d.yigin[i]
		l.append([tr("YIGIN").format([i + 1]) if q["ton"] < 0.5 else Veri.yukler[q["yuk"]]["ad"], "%s t" % Tema.sayi(q["ton"]) if q["ton"] >= 0.5 else tr("DEPO_BOS"), Tema.YAZI if q["ton"] < d.kap * 0.95 else Tema.UYARI])
	l.append(["FABRIKA_BANDI", ("%s " + Tema.birim("t/sn")) % Tema.sayi(d.bant_sn if d.bant_hiz > 0.5 else 0.0, 1)])
	l.append(["TOZ", Tema.yuzde(d.toz * 100.0), Tema.IYI if d.toz < 0.4 else (Tema.UYARI if d.toz < 0.75 else Tema.KOTU)])
	_hucreler(l)
	_not.visible = true
	_not.text = tr("SULAMA_ACIK_A" if d.sulama else "SULAMA_KAPALI_A").format([Tema.para(float(Veri.derin["toz"]["ceza"]))])
	_b_gelistir.visible = true
	_b_gelistir.disabled = false
	_gelistir = "#sulama"
	_b_gelistir.text = tr("SULAMA_ACIK" if d.sulama else "SULAMA_KAPALI")


func _fabrika() -> void:
	var f := sim.fabrika
	_baslik.text = tr("GL_FABRIKA")
	var d := "FABRIKA_DURDU" if not f.calis else ("FABRIKA_DOLU" if f.dolu() else ("FABRIKA_CALISIYOR" if f.girdi != "" else "FABRIKA_TAHIL_YOK"))
	_dur(tr(d), Tema.IYI if d == "FABRIKA_CALISIYOR" else Tema.UYARI)
	_dolgu(_cubuk, Veri.yukler["yem"]["renk_c"], f.stok / f.kapasite())
	_hucreler([
		["FABRIKA_STOK", "%s t" % Tema.sayi(f.stok)],
		["FABRIKA_URETIM", ("%s " + Tema.birim("t/sn")) % Tema.sayi(f.hiz, 1)],
		["FABRIKA_GIRDI", tr(Veri.yukler[f.girdi]["ad"]) if f.girdi != "" else "-"],
		["FABRIKA_FIYAT", "$%s/t" % Tema.sayi(sim.fiyat("yem") * f.carpan, 1), Tema.IYI]])
	_not.visible = true
	_not.text = tr("FABRIKA_NOT")
	_b_gelistir.visible = true
	_b_gelistir.disabled = false
	_gelistir = "#fabrika"
	_b_gelistir.text = tr("FABRIKA_KAPAT" if f.calis else "FABRIKA_AC")


func _yolcu() -> void:
	var y := sim.yolcu
	var vr := y.gemi_var()
	_baslik.text = y.ad if vr else tr("GL_YOLCU")
	_dur(tr("YD_%d" % y.durum), Tema.VURGU if vr else Tema.SOLUK)
	_dolgu(_cubuk, Tema.VURGU, y.oran() if y.bagli() else (y.ilerleme() if vr else 0.0))
	var m := y.memnun_carpani()
	_hucreler([
		["YOLCU_SAYISI", Tema.sayi(y.kisi) if vr else "-"],
		["KALAN_SURE", _sure_yaz(y.kalan_sn()) if vr else "-"],
		["YOLCU_MEMNUN", Tema.yuzde(m * 100.0) if vr else "-", Tema.IYI if m >= 1.0 else (Tema.UYARI if m > 0.8 else Tema.KOTU)],
		["YOLCU_KAZANC", Tema.para(y.kazanc if vr else 0.0), Tema.IYI],
		["YOLCU_TOPLAM", Tema.sayi(y.toplam_kisi)]])
	_not.visible = true
	_not.text = tr("YOLCU_NOT")
	_b_gelistir.visible = y.tur or (y.durum >= YolcuTerminali.GELIYOR and y.durum <= YolcuTerminali.INIYOR)
	_b_gelistir.disabled = not y.tur_olur(sim)
	_gelistir = "#tur"
	_b_gelistir.text = tr("YOLCU_TUR_VAR") if y.tur else "%s  %s" % [tr("YOLCU_TUR"), Tema.para(y.tur_ucreti(sim))]


func _dev_vinc() -> void:
	var d := sim.derin
	var g := sim.rihtimdaki_gemi(4)
	var c: bool = d.vincler.any(func(v: Dictionary) -> bool: return v["neden"] == "CALISIYOR")
	_baslik.text = tr("GL_DVINC")
	_dur(tr("CALISIYOR" if c else d.vincler[0]["neden"]), Tema.IYI if c else Tema.UYARI)
	_dolgu(_cubuk, Veri.yukler[g.yuk]["renk_c"] if g else Tema.VURGU, g.oran() if g else 0.0)
	_hucreler([
		["VINC_SAYISI", "2"],
		["ETKI_KEPCE", "%s t" % Tema.sayi(d.kepce)],
		["HIZ", ("%s " + Tema.birim("t/sn")) % Tema.sayi(d.hiz() if c else 0.0, 1)],
		["KALAN_SURE", _sure_yaz(sim.kalan_sure(g)) if g and g.durum == Gemi.Durum.CALISMA else "-"],
		["TASINAN", "%s t" % Tema.sayi(d.toplam)],
		["MAL_DEGERI", Tema.para(g.kazanc if g else 0.0)]])
	_not.visible = false
	_b_yagmur.visible = false


func _gemi(g: Gemi) -> void:
	var y: Dictionary = Veri.yukler[g.yuk]
	_baslik.text = g.ad
	if g.yukle:
		_baslik.text = "%s: %s" % [tr("IHRACAT_GEMISI"), g.ad]
	var sozl := tr("SOZLESMELI") if g.sozlesme else ""
	_dur(tr("SIRADA" if g.sirada else "DURUM_" + Gemi.Durum.keys()[g.durum]), Tema.UYARI if g.durum == Gemi.Durum.DEMIR or g.sirada else Tema.VURGU)
	var bos := g.toplam() - g.kalan()
	_dolgu(_cubuk, y["renk_c"], g.oran() if g.durum >= Gemi.Durum.CALISMA else (g.ilerleme() if g.durum != Gemi.Durum.DEMIR else 1.0))
	if g.durum < Gemi.Durum.CALISMA:
		_dolgu(_cubuk, Tema.UYARI if g.durum == Gemi.Durum.DEMIR else Tema.VURGU, _cubuk.value)
	var kon := g.konteyner()
	var sira := 0
	for i in 3:
		_ambarlar[i][0].get_parent().visible = i < 2 if kon else g.ambar_ilk[i] > 0.0
		if kon and i < 2:
			var n := g.kutular.size() if i == 0 else g.ihrac - g.yuklenen.size()
			var ilk := g.hareket_ilk - g.ihrac if i == 0 else g.ihrac
			_ambarlar[i][0].text = tr("KUTU_INECEK" if i == 0 else "KUTU_BINECEK").format([n])
			_dolgu(_ambarlar[i][1], y["renk_c"] if i == 0 else y["renk2_c"], float(n) / maxf(ilk, 1.0))
			continue
		sira += 1 if g.ambar_ilk[i] > 0.0 else 0
		_ambarlar[i][0].text = "%s %d: %s t" % [tr("BOLME" if g.sivi() else "AMBAR"), sira, Tema.sayi(g.ambar[i])]
		_dolgu(_ambarlar[i][1], y["renk_c"], g.ambar[i] / maxf(g.ambar_ilk[i], 1.0))
	var calis := g.durum == Gemi.Durum.CALISMA
	if g.yukle and calis:
		_dur(tr("DURUM_YUKLEME") if sim.ihracat.neden == "IH_YUKLUYOR" else tr(Veri.yagis_metni(sim.ihracat.neden)), Tema.VURGU if sim.ihracat.neden != "BEKLE_YAGMUR" else Tema.UYARI)
	if g.kizgin and g.durum == Gemi.Durum.KAPAMA:
		_dur(tr("ROMORKOR_BEKLIYOR"), Tema.KOTU)
	if g.kacti:
		_dur(tr("DURUM_KACTI"), Tema.KOTU)
	var demir := g.durum == Gemi.Durum.DEMIR
	var kal := "-"
	if calis:
		kal = _sure_yaz(sim.kalan_sure(g))
	elif demir:
		kal = "~" + _sure_yaz(sim.kalan_sure(g))
	elif g.durum == Gemi.Durum.GIRIS or g.durum == Gemi.Durum.YANASMA or g.durum == Gemi.Durum.BAGLAMA:
		kal = _sure_yaz(g.sure - g.t)
	var ruh := Etiketler.ruh_hali(g)
	var ruh_renk: Color = [Tema.IYI, Tema.UYARI, Tema.KOTU][ruh]
	if demir:
		_dolgu(_cubuk, ruh_renk, g.sabir_orani())
	var gec := g.gecen > g.serbest
	var bitti := g.durum >= Gemi.Durum.KAPAMA
	# is surerken prim, bu hizla bitirilirse alinacak tutardir
	var ek := 0.0 if bitti else sim.kalan_sure(g) + (gl_yanasma() if g.durum <= Gemi.Durum.YANASMA else 0.0)
	var pr := sim.prim_hesabi(g, ek)
	_hucreler([
		["KUTU" if kon else "TONAJ", "%s / %s%s" % [Tema.sayi(bos), Tema.sayi(g.toplam()), "" if kon else " t"]],
		["SABIR", tr("RUH_%d" % ruh), ruh_renk] if demir else (["HAREKET", ("%s " + Tema.birim("sn")) % Tema.sayi(sim.konteyner.hareket_sn(), 1)] if kon else ["POMPA", ("%s " + Tema.birim("t/sn")) % Tema.sayi(sim.sivi.olcum if calis else sim.sivi.hiz(g.yuk), 1)] if g.sivi() else ["ETKI_YUKLEME", ("%s " + Tema.birim("t/sn")) % Tema.sayi(sim.ihracat.akis if calis else sim.ihracat.ton_sn, 1)] if g.yukle else ["HIZ", "%s %s" % [Tema.sayi(sim.vinc_hizi_saat(g.rihtim) if calis else 0.0), tr("BIRIM_TON_SAAT")]]),
		["KALAN_SURE", kal],
		["KACAN_DEGER", Tema.para(g.kalan() * (g.fiyat if g.yukle else sim.fiyat(g.yuk))), Tema.KOTU] if g.kacti else ["TASIMA_BEDELI" if kon else "MAL_DEGERI", Tema.para(g.toplam() * (g.fiyat if g.yukle else sim.fiyat(g.yuk)) if g.durum < Gemi.Durum.CALISMA else g.kazanc)],
		["GECIKME" if gec else "SERBEST", _sure_yaz(absf(g.serbest - g.gecen)), Tema.KOTU if gec else (Tema.UYARI if g.gecen > g.serbest * 0.75 else Tema.YAZI)],
		["ITIBAR", "-" + Tema.sayi(-float(Veri.denge["itibar"]["kacan"]) / 20.0, 1), Tema.KOTU] if g.kacti else ["DEMURAJ" if pr < 0.0 else "PRIM", ("" if bitti else "~") + Tema.para(pr), Tema.KOTU if pr < 0.0 else Tema.IYI]])
	_not.visible = demir or sozl != ""
	if demir:
		_not.text = tr("IPUCU_SIRADA").format([g.rihtim + 1]) if g.rihtim >= 0 else (tr("RIHTIM_SEC_IPUCU") if range(Veri.harita["rihtimlar"].size()).any(func(i: int) -> bool: return sim.rihtim_uygun(g, i) and sim.rihtim_bos(i)) else tr("IPUCU_DOLU"))
	if demir and g.sabir_ilk > 0.0:
		_not.text = tr("SABIR_NOT").format([_sure_yaz(g.sabir / (float(Veri.denge["sabir"]["sira_c"]) if g.rihtim >= 0 else 1.0))]) + " " + _not.text
	if g.kacti:
		_not.visible = true
		_not.text = tr("KACTI_NOT")
	if sozl != "" and not g.kacti:
		_not.text = sozl + (". " + _not.text if demir else "")
	for i in Veri.harita["rihtimlar"].size():
		var b := _b_rihtim[i]
		b.visible = demir and sim.rihtim_uygun(g, i)
		if b.visible:
			b.disabled = g.rihtim == i
			b.text = tr(("RIHTIMA_AL_%d" if sim.rihtim_bos(i) else "SIRAYA_AL_%d") % (i + 1))
	_b_yagmur.visible = calis and g.dokme()
	_b_takip.visible = not (demir and sim.iskeleler[1].acik)


func gl_yanasma() -> float:
	return sim.gl.deger("romorkor", "yanasma")


func _sts() -> void:
	var k := sim.konteyner
	var v: Dictionary = k.vincler[0]
	for q in k.vincler:
		if not (q["neden"] as String).begins_with("BEKLE"):
			v = q
	var g := sim.rihtimdaki_gemi(2)
	_baslik.text = tr("STS_BASLIK")
	_dur(tr(v["neden"]), Tema.UYARI if (v["neden"] as String).begins_with("BEKLE") else Tema.IYI)
	_dolgu(_cubuk, Veri.yukler["konteyner"]["renk_c"], g.oran() if g else 0.0)
	var top := 0
	for q in k.vincler:
		top += int(q["tasinan"])
	_hucreler([
		["VINC_SAYISI", str(k.vincler.size())],
		["HAREKET", ("%s " + Tema.birim("sn")) % Tema.sayi(k.hareket_sn(), 1)],
		["TASINAN", tr("KUTU_ADET").format([Tema.sayi(top)])],
		["CEKICI_SAYISI", str(k.cekiciler.size())],
		["KALAN_SURE", _sure_yaz(sim.kalan_sure(g)) if g and g.durum == Gemi.Durum.CALISMA else "-"],
		["TASIMA_BEDELI", Tema.para(g.kazanc if g else 0.0)]])
	_not.visible = true
	_not.text = tr("DARBOGAZ_" + k.darbogaz())
	_b_yagmur.visible = false


## Konteyner sahasi: doluluk, yanlis istif ve istif kurali.
func _saha() -> void:
	var k := sim.konteyner
	_baslik.text = tr("SAHA_BASLIK")
	var n := k.kutu_sayisi()
	var kap := k.kapasite()
	var o := float(n) / maxf(kap, 1.0)
	_dolgu(_cubuk, Tema.KOTU if o > 0.85 else (Tema.UYARI if o > 0.65 else Tema.VURGU), o)
	var yan := k.yanlislar()
	var gom := k.gomulu()
	if yan.is_empty():
		_dur(Tema.yuzde(o * 100.0))
	else:
		_dur(tr("YANLIS_ISTIF"), Tema.KOTU)
	var tir := k.bekleyen_tir()
	_hucreler([
		["SAHA_KUTU", "%d / %d" % [n, kap]],
		["SAHA_SOGUK", "%d / %d" % [k.kutu_sayisi(-1, 1) - yan.size(), k.soguk.size() * 3 * k.kat]],
		["SAHA_GOMULU", str(gom), Tema.IYI if gom == 0 else (Tema.UYARI if gom < 6 else Tema.KOTU)],
		["SAHA_TIR", str(tir), Tema.YAZI if tir < 3 else Tema.UYARI],
		["SAHA_IHRAC", str(k.kutu_sayisi(1))],
		["SAHA_YANLIS", str(yan.size()), Tema.IYI if yan.is_empty() else Tema.KOTU]])
	_not.visible = true
	if not yan.is_empty():
		var az := INF
		for q in yan:
			az = minf(az, float(k._d["bozulma_sn"]) - float(k.yigin[q[0]][q[1]]["isi"]))
		_not.text = tr("SAHA_NOT_DUZELIYOR" if k.duzelt or k._oto else "SAHA_NOT_YANLIS").format([_sure_yaz(az)])
	else:
		_not.text = tr("SAHA_NOT_HIZLI" if k.hizli else "SAHA_NOT_DUZENLI")
	_b_saha["duzelt"].visible = not yan.is_empty() and not k._oto
	_b_saha["duzelt"].disabled = k.duzelt
	_b_saha["duzelt"].text = tr("SAHA_DUZELT")
	var u: float = k._d["duzenle_ucret"]
	_b_saha["duzenle"].visible = yan.is_empty() or k._oto
	_b_saha["duzenle"].disabled = gom == 0 or k.duzenle_kalan > 0 or sim.para < u
	_b_saha["duzenle"].text = tr("SAHA_DUZENLENIYOR") if k.duzenle_kalan > 0 else "%s %s" % [tr("SAHA_DUZENLE"), Tema.para(u)]
	_b_saha["kural"].visible = true
	_b_saha["kural"].text = tr("KURAL_HIZLI" if k.hizli else "KURAL_DUZENLI")


func _vinc(n: int) -> void:
	if n == 2:
		_sts()
		return
	if n == 4:
		_dev_vinc()
		return
	if n == Ihracat.RIHTIM:
		_yukleyici()
		return
	var isk := sim.iskeleler[n]
	var v := isk.vinc
	var g := sim.rihtimdaki_gemi(n)
	_baslik.text = tr(Veri.ekipman["vinc" if n == 0 else "vinc2"]["ad"])
	var bek := v.neden.begins_with("BEKLE")
	_dur(tr(v.neden), Tema.UYARI if bek else Tema.IYI)
	_dolgu(_cubuk, Veri.yukler[g.yuk]["renk_c"] if g else Tema.VURGU, g.oran() if g else 0.0)
	_hucreler([
		["KEPCE", "%s t" % Tema.sayi(v.kapasite)],
		["CEVRIM", ("%s " + Tema.birim("sn")) % Tema.sayi(isk.cevrim_sn, 1)],
		["TASINAN", "%s t" % Tema.sayi(v.tasinan)],
		["HIZ", "%s %s" % [Tema.sayi(sim.vinc_hizi_saat(n)), tr("BIRIM_TON_SAAT")]],
		["KALAN_SURE", _sure_yaz(sim.kalan_sure(g)) if g and g.durum == Gemi.Durum.CALISMA else "-"],
		["MAL_DEGERI", Tema.para(g.kazanc if g else 0.0)]])
	_not.visible = true
	_not.text = tr(Veri.yagis_metni("YAGMURDA_ACIK_DEVAM")).format([int(sim.gl.deger("ortu", "islak"))]) if sim.yagmurda_devam else tr(Veri.yagis_metni("YAGMURDA_ACIK_DUR"))


func _yukleyici() -> void:
	var ih := sim.ihracat
	var g := sim.rihtimdaki_gemi(Ihracat.RIHTIM)
	_baslik.text = tr("GL_IHRACAT")
	_dur(tr(Veri.yagis_metni(ih.neden)), Tema.UYARI if ih.neden in ["BEKLE_YAGMUR", "IH_MAL_YOK", "IH_DURDU"] else Tema.IYI)
	_dolgu(_cubuk, Veri.yukler[g.yuk]["renk_c"] if g else Tema.VURGU, g.oran() if g else 0.0)
	_hucreler([
		["ETKI_YUKLEME", ("%s " + Tema.birim("t/sn")) % Tema.sayi(ih.akis, 1)],
		["TASINAN", "%s t" % Tema.sayi(ih.toplam)],
		["KALAN_SURE", _sure_yaz(sim.kalan_sure(g)) if g and g.durum == Gemi.Durum.CALISMA else "-"],
		["MAL_DEGERI", Tema.para(g.kazanc if g else 0.0)]])
	_not.visible = g == null
	_not.text = tr("IH_YOK") if ih.siparis.is_empty() else tr("IH_TOPLA")


func _depo() -> void:
	_baslik.text = tr("DEPO_BASLIK")
	var kap := float(Veri.ekipman["silo"]["kapasite"])
	var deger := 0.0
	for i in 6:
		_silolar[i][0].get_parent().visible = i < sim.silolar.size()
		if i >= sim.silolar.size():
			continue
		var s: Dictionary = sim.silolar[i]
		var dolu: bool = s["ton"] > 0.5
		_dolgu(_silolar[i][0], Veri.yukler[s["yuk"]]["renk_c"] if dolu else Tema.VURGU, s["ton"] / kap)
		_silolar[i][1].text = Tema.sayi(s["ton"]) + " t"
		_silolar[i][2].text = tr(Veri.yukler[s["yuk"]]["ad"]) if dolu else tr("DEPO_BOS")
		if dolu:
			deger += s["ton"] * sim.fiyat(s["yuk"]) * s["kalite"]
	var t := sim.silo_toplam()
	_dur(Tema.yuzde(t / sim.silo_kapasite() * 100.0))
	_hucreler([
		["SILO_TOPLAM", "%s / %s t" % [Tema.sayi(t), Tema.sayi(sim.silo_kapasite())]],
		["SILO_DEGER", Tema.para(deger), Tema.IYI]])


func _kamyon(k: Kamyon) -> void:
	_baslik.text = tr("KAMYON_BASLIK")
	_dur(tr(["KAMYON_GELIYOR", "KAMYON_TARTI", "KAMYON_DOLUMA", "KAMYON_DOLUM", "KAMYON_KANTARA", "KAMYON_TARTI", "KAMYON_GIDIYOR"][k.durum]))
	if k.ariza > 0.0:
		_dur(tr("KAMYON_ARIZA"), Tema.KOTU)
	elif k.ek > 0.0:
		_dur(tr(k.ek_neden), Tema.UYARI)
	elif k.durum <= Kamyon.Durum.TARTI_BOS and k.bekle > 1.5:
		_dur(tr("KAMYON_SIRADA"), Tema.UYARI)
	if sim.hatlar[2].kamyonlar.has(k):
		_baslik.text = tr("TANKER_BASLIK")
	var kap := float(Veri.ekipman["kamyon"]["kapasite"])
	_dolgu(_cubuk, Veri.yukler[k.yuk]["renk_c"] if k.yuk != "" else Tema.VURGU, k.ton / kap)
	_hucreler([
		["KANTAR", "%s / %s t" % [Tema.sayi(k.ton, 1), Tema.sayi(kap)]],
		["DEGER", Tema.para(k.ton * sim.fiyat(k.yuk) * k.kalite) if k.yuk != "" else "-", Tema.IYI]])


## Sivi terminali: tanklar, pompa, boru sagligi ve acil isler. n: secilen tank ya da -1.
func _sivi(n: int) -> void:
	var s := sim.sivi
	_baslik.text = tr("SIVI_BASLIK")
	var kotu: bool = s.neden == "SV_YANLIS" or not s.sizinti.is_empty()
	_dur(tr("SV_SIZINTI" if not s.sizinti.is_empty() else s.neden), Tema.KOTU if kotu else (Tema.IYI if s.neden == "SV_POMPA" else (Tema.UYARI if s.neden in ["SV_TEMIZLIK", "SV_DOLU", "SV_ONARIM", "SV_BAKIM"] else Tema.VURGU)))
	for i in 6:
		_silolar[i][0].get_parent().visible = i < s.tanklar.size()
		if i >= s.tanklar.size():
			continue
		var q: Dictionary = s.tanklar[i]
		var dolu: bool = q["ton"] > 0.5
		var kir: bool = not dolu and q["son"] != ""
		_dolgu(_silolar[i][0], Veri.yukler[q["yuk"]]["renk_c"] if dolu else Tema.VURGU, q["ton"] / s.kap())
		_silolar[i][1].text = Tema.sayi(q["ton"]) + " t" if dolu else str(i + 1)
		_silolar[i][1].add_theme_color_override("font_color", Tema.KOTU if s.vana.get("tank", -1) == i else (Tema.VURGU if i == n else Tema.YAZI))
		var alt: String = tr("TANK_YIKANIYOR").format([_sure_yaz(q["yik"])]) if q["yik"] > 0.0 else (tr(Veri.yukler[q["yuk"]]["ad"]) if dolu else tr("TANK_KIRLI" if kir else "TANK_TEMIZ"))
		if dolu and q["kalite"] < 0.97:
			alt = Tema.yuzde(q["kalite"] * 100.0)
		_silolar[i][2].text = alt
		_silolar[i][2].add_theme_color_override("font_color", Tema.UYARI if kir or (dolu and q["kalite"] < 0.97) else Tema.SOLUK)
	var deger := 0.0
	for q in s.tanklar:
		if q["ton"] > 0.5:
			deger += q["ton"] * sim.fiyat(q["yuk"]) * q["kalite"]
	var sag := s.boru_sagligi()
	_hucreler([
		["POMPA", ("%s " + Tema.birim("t/sn")) % Tema.sayi(s.olcum if s.akis > 0.0 else s.ton_sn, 1)],
		["BORU_SAGLIK", Tema.yuzde(sag * 100.0), Tema.IYI if sag > 0.5 else (Tema.UYARI if sag > 0.2 else Tema.KOTU)],
		["TANK_TOPLAM", "%s / %s t" % [Tema.sayi(s.ton()), Tema.sayi(s.kapasite())]],
		["SILO_DEGER", Tema.para(deger), Tema.IYI]])
	_not.visible = true
	if not s.vana.is_empty():
		_not.text = tr("SIVI_NOT_VANA").format([int(s.vana["tank"]) + 1])
	elif not s.sizinti.is_empty():
		_not.text = tr("SIVI_NOT_ONARIM").format([_sure_yaz(s.onarim)]) if s.onarim > 0.0 else tr("SIVI_NOT_SIZINTI").format([_sure_yaz(float(s._d["sizinti"]["cevre_sn"]) - s.sizinti["t"]), Tema.para(float(s._d["sizinti"]["ceza"]))])
	elif s.neden == "SV_DOLU":
		_not.text = tr("SIVI_NOT_DOLU")
	else:
		_not.text = tr("SIVI_NOT_TITIZ" if s.titiz else "SIVI_NOT_HIZLI")
	_b_sivi["vana"].visible = not s.vana.is_empty()
	_b_sivi["vana"].text = tr("VANA_KAPAT")
	_b_sivi["onar"].visible = not s.sizinti.is_empty()
	_b_sivi["onar"].disabled = s.onarim > 0.0
	_b_sivi["onar"].text = "%s %s" % [tr("BORU_ONAR"), Tema.para(float(s._d["sizinti"]["onarim_ucret"]))]
	_b_sivi["bakim"].visible = s.bakim_olur() and s.vana.is_empty()
	_b_sivi["bakim"].text = "%s %s" % [tr("BORU_BAKIM"), Tema.para(float(s._d["sizinti"]["bakim_ucret"]))]
	var k := kirli_tank(n)
	_b_sivi["yika"].visible = k >= 0 and s.vana.is_empty() and s.sizinti.is_empty()
	if k >= 0:
		_b_sivi["yika"].text = "%s %s" % [tr("TANK_YIKA").format([k + 1]), Tema.para(float(s._d["temizlik"]["ucret"]))]
	_b_sivi["siparis"].text = tr("SIPARIS") + ": " + (tr("SIPARIS_KARISIK") if s.siparis == "" else tr(Veri.yukler[s.siparis]["ad"]))
	_b_sivi["titiz"].text = tr("KURAL_TITIZ" if s.titiz else "KURAL_CABUK")
	_b_sayfa.visible = not (_b_sivi["vana"].visible and _b_sivi["onar"].visible)


## Yikanabilecek tank: secilen tank uygunsa o, degilse ilk kirli bos tank.
func kirli_tank(n: int) -> int:
	var l := []
	for i in sim.sivi.tanklar.size():
		var q: Dictionary = sim.sivi.tanklar[i]
		if q["ton"] <= 0.01 and q["son"] != "" and q["yik"] <= 0.0:
			l.append(i)
	return n if l.has(n) else (l[0] if not l.is_empty() else -1)


func _tren(id: String) -> void:
	var d := sim.demiryolu
	var k: Dictionary = d.katar[id]
	_baslik.text = tr("TREN_SIVI" if id == "sivi" else "TREN_KUTU")
	var ad: String = ["TREN_YOK", "TREN_GELIYOR", "TREN_YUKLENIYOR", "TREN_GIDIYOR"][k["durum"]]
	if not d.izin[id] and k["durum"] == 0:
		ad = "TREN_DURDU"
	_dur(tr(ad), Tema.IYI if k["durum"] == 2 else (Tema.UYARI if k["durum"] == 0 else Tema.VURGU))
	var kap := d.kapasite(k)
	var y: float = d.yuklu(k) if k["durum"] > 0 else 0.0
	var renk: Color = Veri.yukler[k["yuk"]]["renk_c"] if k["yuk"] != "" else Veri.yukler["konteyner"]["renk_c"]
	_dolgu(_cubuk, renk, y / maxf(kap, 1.0))
	if id == "sivi":
		_hucreler([
			["VAGON_SAYISI", str(d.vagon["sivi"])],
			["TREN_YUK", "%s / %s t" % [Tema.sayi(y), Tema.sayi(kap)]],
			["TREN_URUN", tr(Veri.yukler[k["yuk"]]["ad"]) if k["yuk"] != "" else "-"],
			["DEGER", Tema.para(y * sim.fiyat(k["yuk"]) * float(d._d["sivi"]["prim_c"]) * k["kalite"]) if k["yuk"] != "" else "-", Tema.IYI]])
	else:
		_hucreler([
			["VAGON_SAYISI", str(d.vagon["kutu"])],
			["TREN_YUK", tr("KUTU_ADET").format(["%d / %d" % [int(y), int(kap)]])],
			["TREN_BEKLEYEN", tr("KUTU_ADET").format([str(sim.konteyner.ray_kutusu_sayisi() if sim.konteyner.acik else 0)])],
			["TREN_SEFER", str(d.toplam_tren)]])
	_not.visible = true
	_not.text = tr("TREN_NOT_SIVI" if id == "sivi" else "TREN_NOT_KUTU")
	_b_tren["yolla"].text = tr("TREN_YOLLA")
	_b_tren["yolla"].disabled = k["durum"] != 2 or k["yolla"] or y <= 0.0
	_b_tren["sefer"].text = tr("SEFER_ACIK" if d.izin[id] else "SEFER_KAPALI")
	_b_tren["oteki"].text = tr("TREN_KUTU" if id == "sivi" else "TREN_SIVI")
	_b_takip.visible = k["durum"] > 0
