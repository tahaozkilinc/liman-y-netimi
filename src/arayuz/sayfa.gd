class_name Sayfa
extends PanelContainer
## Alttan acilan sayfa: baslik, kapatma dugmesi ve kaydirilabilir icerik.

signal kapandi

var sim: LimanSim
var icerik: VBoxContainer
var _baslik: Label
var _sag: Label
var _kaydir: ScrollContainer
var _t := 0.0


func kur(s: LimanSim, simge: String, baslik: String) -> void:
	sim = s
	add_theme_stylebox_override("panel", Tema.kutu(Color(Tema.ZEMIN, 0.97), 20, Tema.CIZGI, 18))
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	var v := Tema.kutu_sutun(14)
	add_child(v)
	var h := Tema.kutu_satir(14)
	v.add_child(h)
	h.add_child(Tema.simge(simge, 50, Tema.VURGU))
	_baslik = Tema.yazi(baslik, 40, Tema.YAZI, true)
	h.add_child(_baslik)
	_sag = Tema.yazi("", 28, Tema.SOLUK, true)
	_sag.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sag.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_sag.clip_text = true
	h.add_child(_sag)
	var x := Button.new()
	x.icon = Tema.simge_doku("kapat")
	x.expand_icon = true
	x.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	x.focus_mode = Control.FOCUS_NONE
	x.custom_minimum_size = Vector2(76, 76)
	x.pressed.connect(func() -> void: kapandi.emit())
	h.add_child(x)
	_kaydir = ScrollContainer.new()
	_kaydir.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_kaydir.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_kaydir.scroll_deadzone = 18
	v.add_child(_kaydir)
	icerik = Tema.kutu_sutun(12)
	icerik.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	icerik.mouse_filter = Control.MOUSE_FILTER_PASS
	_kaydir.add_child(icerik)
	_kur()


func ac() -> void:
	visible = true
	_kaydir.scroll_vertical = 0
	yenile()


func kapat() -> void:
	visible = false


## Saniyede dort kez yazilari tazeler.
func guncelle(dt: float) -> void:
	_t += dt
	if visible and _t > 0.25:
		_t = 0.0
		_tazele()


func yenile() -> void:
	_tazele()


# alt siniflar doldurur
func _kur() -> void:
	pass


func _tazele() -> void:
	pass


func _temizle(k: Node) -> void:
	for c in k.get_children():
		k.remove_child(c)
		c.queue_free()


static func satir_kutusu(renk := Color(1, 1, 1, 0.045), cizgi := Color.TRANSPARENT) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Tema.kutu(renk, 14, cizgi, 14))
	p.mouse_filter = Control.MOUSE_FILTER_PASS
	return p


static func dugme(metin: String, en: float) -> Button:
	var b := Tema.dugme(metin)
	b.size_flags_horizontal = Control.SIZE_SHRINK_END
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.custom_minimum_size = Vector2(en, 92)
	b.mouse_filter = Control.MOUSE_FILTER_PASS
	return b
