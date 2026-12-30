class_name LimanlarEkrani
extends ColorRect
## Limanlar: oynanacak limani secme, yeni liman paketini indirme ve silme.

signal sec(id: String)
signal kapandi

var _liste: VBoxContainer
var _kap: MarginContainer
var _paket: Paket
var _cubuk: ProgressBar
var _yuzde: Label
var _hata := {}
var _sil_sor := ""


func _init() -> void:
	color = Color(0.02, 0.06, 0.10, 0.94)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false


func kur() -> void:
	_kap = MarginContainer.new()
	_kap.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_kap)
	var v := Tema.kutu_sutun(20)
	_kap.add_child(v)
	var b := Tema.yazi(tr("LIMANLAR"), 64, Tema.YAZI, true)
	b.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(b)
	var a := Tema.yazi(tr("LIMANLAR_A"), 30, Tema.SOLUK)
	a.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	a.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(a)
	var k := ScrollContainer.new()
	k.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	k.size_flags_vertical = Control.SIZE_EXPAND_FILL
	k.scroll_deadzone = 18
	v.add_child(k)
	_liste = Tema.kutu_sutun(22)
	_liste.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	k.add_child(_liste)
	var g := Tema.dugme(tr("LIMANLAR_GERI"))
	g.custom_minimum_size.y = 110
	g.pressed.connect(kapat)
	v.add_child(g)


func bosluk_ver(ust: float, alt: float) -> void:
	for q in [["margin_top", 60 + ust], ["margin_bottom", 44 + alt], ["margin_left", 44], ["margin_right", 44]]:
		_kap.add_theme_constant_override(q[0], int(q[1]))


func ac() -> void:
	_hata.clear()
	_sil_sor = ""
	visible = true
	_yenile()


func kapat() -> void:
	visible = false
	kapandi.emit()


func _process(_dt: float) -> void:
	if visible and _paket and is_instance_valid(_cubuk):
		_cubuk.value = _paket.oran() * 100.0
		_yuzde.text = tr("LIMAN_INIYOR").format([Tema.sayi(_paket.oran() * 100.0)])


func _yenile() -> void:
	for c in _liste.get_children():
		_liste.remove_child(c)
		c.queue_free()
	for b in Veri.limanlar:
		_kart(b)


func _kart(b: Dictionary) -> void:
	var id: String = b["id"]
	var burada: bool = id == Veri.liman
	var acik := burada or Kayit.liman_acik(b)
	var p := Tema.panel(Color(Tema.ZEMIN2, 0.95), 18)
	if burada:
		p.add_theme_stylebox_override("panel", Tema.kutu(Color(Tema.ZEMIN2, 0.95), 18, Tema.VURGU, 18))
	p.mouse_filter = Control.MOUSE_FILTER_PASS
	_liste.add_child(p)
	var v := Tema.kutu_sutun(12)
	p.add_child(v)
	var r := TextureRect.new()
	r.texture = load("res://assets/limanlar/%s.jpg" % id)
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	r.custom_minimum_size = Vector2(0, 330)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(r)
	if not acik:
		_kilit_koy(r)
	v.add_child(Tema.yazi(tr(b["ad"]), 44, Tema.YAZI, true))
	var a := Tema.yazi(tr(b["aciklama"]), 29, Tema.SOLUK)
	a.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(a)
	if not acik:
		var sv := maxi(int(Kayit.bak("ana").get("liman_seviyesi", 1)), 1)
		var n := Tema.yazi(tr("LIMAN_KILIT").format([tr(Veri.liman_tanim("ana")["ad"]), int(b["kilit"])]), 31, Tema.UYARI, true)
		n.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(n)
		var c := Tema.cubuk()
		c.max_value = float(b["kilit"])
		c.value = float(sv)
		v.add_child(c)
		v.add_child(Tema.yazi("%s %d / %d" % [tr("SEVIYE"), sv, int(b["kilit"])], 27, Tema.SOLUK))
		return
	var s := Kayit.bak(id)
	var gun := int((float(Veri.denge["baslangic"]["saat"]) + float(s.get("zaman", 0.0)) / float(Veri.denge["gun_suresi_sn"]) * 24.0) / 24.0) + 1
	var d := tr("LIMAN_DURUM").format([s["liman_seviyesi"], gun, Tema.para(s["para"])]) if s.has("liman_seviyesi") else tr("LIMAN_YENI")
	v.add_child(Tema.yazi(d, 29, Tema.VURGU))
	if _hata.has(id):
		var h := Tema.yazi(tr(_hata[id]), 28, Tema.UYARI)
		h.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(h)
	if _paket and _paket.id == id:
		_yuzde = Tema.yazi("", 28)
		v.add_child(_yuzde)
		_cubuk = Tema.cubuk()
		v.add_child(_cubuk)
		var x := Tema.dugme(tr("LIMAN_VAZGEC"))
		x.pressed.connect(func() -> void: _paket.vazgec())
		v.add_child(x)
		return
	var h2 := Tema.kutu_satir(14)
	v.add_child(h2)
	var hazir := Paket.hazir(b)
	var o := Tema.dugme(tr("LIMAN_BURADA" if burada else ("LIMAN_OYNA" if hazir else "LIMAN_INDIR")).format([Tema.sayi(float(b.get("boyut", 0)) / 1.0e6)]), true)
	o.custom_minimum_size.y = 100
	o.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	o.disabled = _paket != null and not burada
	o.pressed.connect(func() -> void:
		if burada:
			kapat()
		elif hazir:
			sec.emit(id)
		else:
			_indir(b))
	h2.add_child(o)
	if hazir and not burada and id != "ana":
		var x := Tema.dugme(tr("LIMAN_SIL_ONAY" if _sil_sor == id else "LIMAN_SIL"))
		x.custom_minimum_size = Vector2(300, 100)
		x.pressed.connect(func() -> void:
			if _sil_sor == id:
				Paket.sil(id)
				_sil_sor = ""
			else:
				_sil_sor = id
			_yenile.call_deferred())
		h2.add_child(x)


## Kilitli limanin resmi karartilir, ortasina kilit konur.
func _kilit_koy(r: TextureRect) -> void:
	r.self_modulate = Color(0.34, 0.40, 0.48)
	var k := Tema.simge("kilit", 104, Color(1, 1, 1, 0.92))
	k.set_anchors_preset(Control.PRESET_CENTER)
	k.position = Vector2(-52, -52)
	r.add_child(k)


func _indir(b: Dictionary) -> void:
	_hata.erase(b["id"])
	_paket = Paket.new()
	add_child(_paket)
	_paket.bitti.connect(func(id: String, hata: String) -> void:
		_paket = null
		if hata != "":
			_hata[id] = hata
		_yenile.call_deferred())
	_paket.indir(b, Veri.paket_adres)
	_yenile.call_deferred()
