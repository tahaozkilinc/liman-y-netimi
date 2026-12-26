class_name BilgiKarti
extends PanelContainer
## Secilen gemi, vinc, silo, kamyon ya da kilitli bolgenin bilgi karti.

signal kapandi
signal rihtima_al
signal takip_iste
signal yagmur_karari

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
var _b_rihtim: Button
var _b_takip: Button
var _b_yagmur: Button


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
	for i in 4:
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
	_b_rihtim = Tema.dugme(tr("RIHTIMA_AL"), true)
	_b_rihtim.pressed.connect(func() -> void: rihtima_al.emit())
	_dugmeler.add_child(_b_rihtim)
	_b_yagmur = Tema.dugme("")
	_b_yagmur.pressed.connect(func() -> void: yagmur_karari.emit())
	_dugmeler.add_child(_b_yagmur)
	_b_takip = Tema.dugme(tr("TAKIP_ET"))
	_b_takip.pressed.connect(func() -> void: takip_iste.emit())
	_dugmeler.add_child(_b_takip)


func ac(t: String, n: Variant = null) -> void:
	tur = t
	nesne = n
	visible = true
	_cubuk.visible = t == "gemi" or t == "kamyon" or t == "vinc"
	_ambar.visible = t == "gemi"
	_silo.visible = t == "silo"
	_izgara.visible = t != "bolge"
	_dugmeler.visible = t != "bolge"
	_not.visible = false
	_b_rihtim.visible = false
	_b_yagmur.visible = t == "vinc" or t == "gemi"
	_b_takip.visible = t != "bolge"
	_simge.texture = Tema.simge_doku({"gemi": "gemi", "vinc": "vinc", "silo": "depo", "kamyon": "kamyon", "bolge": "kilit"}[t])
	guncelle()


func kapat() -> void:
	visible = false
	tur = ""
	nesne = null


func _hucreler(d: Array) -> void:
	for i in 4:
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
			_vinc()
		"silo":
			_depo()
		"kamyon":
			_kamyon(nesne)
		"bolge":
			_baslik.text = tr(nesne["ad"])
			_dur(tr(nesne["not"]), Tema.UYARI)
			_not.visible = true
			_not.text = tr("KILITLI_ACIKLAMA")
	if _b_yagmur.visible:
		_b_yagmur.text = tr("YAGMURDA_DEVAM" if sim.yagmurda_devam else "YAGMURDA_DUR")


func _sure_yaz(sn: float) -> String:
	return Tema.sure(sn / maxf(hiz, 1.0))


func _gemi(g: Gemi) -> void:
	var y: Dictionary = Veri.yukler[g.yuk]
	_baslik.text = g.ad
	_dur(tr("DURUM_" + Gemi.Durum.keys()[g.durum]), Tema.UYARI if g.durum == Gemi.Durum.DEMIR else Tema.VURGU)
	var bos := g.toplam() - g.kalan()
	_dolgu(_cubuk, y["renk_c"], g.oran() if g.durum >= Gemi.Durum.CALISMA else (g.ilerleme() if g.durum != Gemi.Durum.DEMIR else 1.0))
	if g.durum < Gemi.Durum.CALISMA:
		_dolgu(_cubuk, Tema.UYARI if g.durum == Gemi.Durum.DEMIR else Tema.VURGU, _cubuk.value)
	for i in 3:
		_ambarlar[i][0].text = "%s %d: %s t" % [tr("AMBAR"), i + 1, Tema.sayi(g.ambar[i])]
		_dolgu(_ambarlar[i][1], y["renk_c"], g.ambar[i] / maxf(g.ambar_ilk[i], 1.0))
	var kal := "-"
	if g.durum == Gemi.Durum.CALISMA:
		kal = _sure_yaz(sim.kalan_sure(g))
	elif g.durum == Gemi.Durum.GIRIS or g.durum == Gemi.Durum.YANASMA or g.durum == Gemi.Durum.BAGLAMA:
		kal = _sure_yaz(g.sure - g.t)
	var calis := g.durum == Gemi.Durum.CALISMA
	_hucreler([
		["TONAJ", "%s / %s t" % [Tema.sayi(bos), Tema.sayi(g.toplam())]],
		["HIZ", "%s %s" % [Tema.sayi(sim.vinc_hizi_saat() if calis else 0.0), tr("BIRIM_TON_SAAT")]],
		["KALAN_SURE", kal],
		["KAZANC", Tema.para(g.kazanc), Tema.IYI]])
	var demir := g.durum == Gemi.Durum.DEMIR
	_not.visible = demir
	if demir:
		_not.text = tr("RIHTIM_SEC_IPUCU") + "." if sim.rihtim_bos() else tr("IPUCU_DOLU")
	_b_rihtim.visible = demir
	_b_rihtim.disabled = not sim.rihtim_bos()
	_b_yagmur.visible = calis


func _vinc() -> void:
	var v := sim.vinc
	var g := sim.rihtimdaki_gemi()
	_baslik.text = tr(Veri.ekipman["vinc"]["ad"])
	var bek := v.neden.begins_with("BEKLE")
	_dur(tr(v.neden), Tema.UYARI if bek else Tema.IYI)
	_dolgu(_cubuk, Veri.yukler[g.yuk]["renk_c"] if g else Tema.VURGU, g.oran() if g else 0.0)
	_hucreler([
		["TASINAN", "%s t" % Tema.sayi(v.tasinan)],
		["HIZ", "%s %s" % [Tema.sayi(sim.vinc_hizi_saat()), tr("BIRIM_TON_SAAT")]],
		["KALAN_SURE", _sure_yaz(sim.kalan_sure(g)) if g and g.durum == Gemi.Durum.CALISMA else "-"],
		["KAZANC", Tema.para(g.kazanc if g else 0.0), Tema.IYI]])
	_not.visible = true
	_not.text = tr("YAGMURDA_ACIK_DEVAM" if sim.yagmurda_devam else "YAGMURDA_ACIK_DUR")


func _depo() -> void:
	_baslik.text = tr("DEPO_BASLIK")
	var kap := float(Veri.ekipman["silo"]["kapasite"])
	var deger := 0.0
	for i in 6:
		var s: Dictionary = sim.silolar[i]
		var dolu: bool = s["ton"] > 0.5
		_dolgu(_silolar[i][0], Veri.yukler[s["yuk"]]["renk_c"] if dolu else Tema.VURGU, s["ton"] / kap)
		_silolar[i][1].text = Tema.sayi(s["ton"]) + " t"
		_silolar[i][2].text = tr(Veri.yukler[s["yuk"]]["ad"]) if dolu else tr("DEPO_BOS")
		if dolu:
			deger += s["ton"] * sim.yuk_geliri(s["yuk"]) * s["kalite"]
	var t := sim.silo_toplam()
	_dur("%%%d" % int(roundf(t / sim.silo_kapasite() * 100.0)))
	_hucreler([
		["SILO_TOPLAM", "%s / %s t" % [Tema.sayi(t), Tema.sayi(sim.silo_kapasite())]],
		["SILO_DEGER", Tema.para(deger), Tema.IYI]])


func _kamyon(k: Kamyon) -> void:
	_baslik.text = tr("KAMYON_BASLIK")
	_dur(tr(["KAMYON_GELIYOR", "KAMYON_TARTI", "KAMYON_DOLUMA", "KAMYON_DOLUM", "KAMYON_KANTARA", "KAMYON_TARTI", "KAMYON_GIDIYOR"][k.durum]))
	var kap := float(Veri.ekipman["kamyon"]["kapasite"])
	_dolgu(_cubuk, Veri.yukler[k.yuk]["renk_c"] if k.yuk != "" else Tema.VURGU, k.ton / kap)
	_hucreler([
		["KANTAR", "%s / %s t" % [Tema.sayi(k.ton, 1), Tema.sayi(kap)]],
		["DEGER", Tema.para(k.ton * sim.yuk_geliri(k.yuk) * k.kalite) if k.yuk != "" else "-", Tema.IYI]])
