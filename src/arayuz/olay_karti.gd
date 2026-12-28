class_name OlayKarti
extends PanelContainer
## Suren liman olayi: ne oldugu, kalan sure ve iki secenek. Oyunu durdurmaz.

signal git

var sim: LimanSim
var _simge: TextureRect
var _ad: Label
var _metin: Label
var _sure: ProgressBar
var _d: Array[Button] = []
var _dk: HBoxContainer
var _iz := ""


func kur(s: LimanSim) -> void:
	sim = s
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	add_theme_stylebox_override("panel", Tema.kutu(Color(0.16, 0.09, 0.05, 0.95), 18, Tema.UYARI, 18))
	var v := Tema.kutu_sutun(10)
	add_child(v)
	var h := Tema.kutu_satir(14)
	v.add_child(h)
	_simge = Tema.simge("uyari", 52, Tema.UYARI)
	h.add_child(_simge)
	_ad = Tema.yazi("", 36, Tema.YAZI, true)
	_ad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_ad.clip_text = true
	h.add_child(_ad)
	var b := Tema.dugme(tr("OLAY_GOR"))
	b.size_flags_horizontal = Control.SIZE_SHRINK_END
	b.custom_minimum_size = Vector2(150, 72)
	b.pressed.connect(func() -> void: git.emit())
	h.add_child(b)
	_metin = Tema.yazi("", 28, Tema.SOLUK)
	_metin.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_metin)
	_sure = Tema.cubuk(Tema.UYARI, 10)
	v.add_child(_sure)
	_dk = Tema.kutu_satir(12)
	v.add_child(_dk)
	for i in 2:
		var q := Tema.dugme("", i == 0)
		q.custom_minimum_size.y = 104
		q.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		q.pressed.connect(func() -> void:
			sim.olaylar.karar(i, sim)
			guncelle())
		_dk.add_child(q)
		_d.append(q)


## sigar: ekranda yer var mi (sayfa acikken gizlenir).
func guncelle(sigar := true) -> void:
	var a := sim.olaylar.aktif
	visible = sigar and not a.is_empty() and (a["asama"] == "karar" or a["sure"] - a["t"] > 0.5) and not (a["tur"] == "firsat" and a["asama"] == "surer")
	if not visible:
		return
	var t := sim.olaylar.tanim(a["tur"])
	var karar: bool = a["asama"] == "karar"
	var ad: String = a["tur"].to_upper()
	var kal: float = (float(t["karar_sn"]) if karar else a["sure"]) - a["t"]
	_sure.value = kal / maxf(float(t["karar_sn"]) if karar else a["sure"], 1.0)
	_dk.visible = karar
	var iz := "%s%s%s%d" % [ad, a["asama"], a["gemi"], a["secim"]]
	if iz != _iz:
		_iz = iz
		_simge.texture = Tema.simge_doku(t["simge"])
		var y: String = tr(Veri.yukler[a["yuk"]]["ad"]) if a["yuk"] != "" else ""
		for i in 2:
			_d[i].text = tr("OLAY_%s_%d" % [ad, i]).format([Tema.para(a["ucret"][i])])
			_d[i].disabled = a["ucret"][i] > maxf(sim.para, 0.0) and i == 0
		_metin.text = (tr("OLAY_%s_A" % ad) if karar else tr("OLAY_%s_S" % ad)).format([a["gemi"], a["rihtim"] + 1, y])
		if karar and sim.ekip.calisiyor("teknik", sim):
			_metin.text += " " + tr("OLAY_EKIP")
	_ad.text = "%s  %s" % [tr("OLAY_" + ad), Tema.sure(kal)]
