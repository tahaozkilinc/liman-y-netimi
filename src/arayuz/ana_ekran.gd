class_name AnaEkran
extends Control
## Acilis ekrani: canli liman manzarasi ustunde oyun adi, limanin ozeti ve dugmeler.

signal basla
signal yeni_oyun
signal ayarlar
signal limanlar

var sim: LimanSim
var kayit_var := false
var _govde: MarginContainer
var _ozet: PanelContainer
var _deger := {}
var _bas: Button
var _yer: Label               ## limanin adi
var _gun: Label               ## kac gundur isletiliyor
var _yeni: Button
var _t := 0.0


func kur(s: LimanSim) -> void:
	sim = s
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	for q in [[0.0, 0.42, 0.88, 0.0], [0.52, 1.0, 0.0, 0.94]]:
		var g := Gradient.new()
		g.set_color(0, Color(0.02, 0.06, 0.10, q[2]))
		g.set_color(1, Color(0.02, 0.06, 0.10, q[3]))
		var gt := GradientTexture2D.new()
		gt.gradient = g
		gt.fill_from = Vector2(0, 0)
		gt.fill_to = Vector2(0, 1)
		gt.width = 4
		gt.height = 128
		var r := TextureRect.new()
		r.texture = gt
		r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		r.anchor_right = 1.0
		r.anchor_top = q[0]
		r.anchor_bottom = q[1]
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(r)
	_govde = MarginContainer.new()
	_govde.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_govde.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_govde)
	var v := Tema.kutu_sutun(20)
	_govde.add_child(v)
	var ad := Tema.yazi(tr("OYUN_ADI"), 124, Tema.YAZI, true)
	ad.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ad.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.55))
	ad.add_theme_constant_override("shadow_offset_y", 6)
	ad.add_theme_constant_override("shadow_outline_size", 14)
	v.add_child(ad)
	var cz := ColorRect.new()
	cz.color = Tema.VURGU
	cz.custom_minimum_size = Vector2(260, 7)
	cz.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	cz.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(cz)
	var alt := Tema.yazi(tr("MENU_ALT"), 36, Color(0.80, 0.90, 0.97))
	alt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	alt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(alt)
	var b := Control.new()
	b.size_flags_vertical = Control.SIZE_EXPAND_FILL
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(b)
	_yer = Tema.yazi("", 46, Tema.YAZI, true)
	_gun = Tema.yazi("", 34, Tema.VURGU)
	for y in [_yer, _gun]:
		y.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		y.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.6))
		y.add_theme_constant_override("shadow_offset_y", 3)
		v.add_child(y)
	_ozet = Tema.panel(Color(Tema.ZEMIN, 0.82), 22)
	_ozet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(_ozet)
	var h := Tema.kutu_satir(10)
	_ozet.add_child(h)
	for q in [["sv", "yildiz", "SEVIYE", Tema.UYARI], ["para", "kasa", "KASA_BASLIK", Tema.IYI], ["itibar", "mudur", "ITIBAR", Tema.VURGU], ["gemi", "gemi", "MENU_GEMI", Tema.SOLUK], ["gun", "saat", "MENU_GUN_KISA", Tema.VURGU]]:
		var k := Tema.kutu_sutun(2)
		k.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(k)
		var s2 := Tema.simge(q[1], 44, q[3])
		s2.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		k.add_child(s2)
		var d := Tema.yazi("", 38, Tema.YAZI, true)
		var l := Tema.yazi(tr(q[2]), 24, Tema.SOLUK)
		for y in [d, l]:
			y.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			k.add_child(y)
		_deger[q[0]] = d
	_bas = Tema.dugme("", true)
	_bas.custom_minimum_size.y = 140
	_bas.add_theme_font_size_override("font_size", 54)
	_bas.pressed.connect(func() -> void: basla.emit())
	v.add_child(_bas)
	var h2 := Tema.kutu_satir(16)
	v.add_child(h2)
	_yeni = Tema.dugme(tr("MENU_YENI"))
	_yeni.custom_minimum_size.y = 104
	_yeni.pressed.connect(func() -> void:
		if _yeni.text == tr("MENU_YENI_ONAY"):
			yeni_oyun.emit()
		_yeni.text = tr("MENU_YENI_ONAY")
		Tema.dugme_stili(_yeni, "", Color(0.55, 0.16, 0.12), Color(1.0, 0.55, 0.45)))
	h2.add_child(_yeni)
	var lm := Tema.dugme(tr("MENU_LIMANLAR"))
	lm.custom_minimum_size.y = 104
	lm.pressed.connect(func() -> void: limanlar.emit())
	h2.add_child(lm)
	var ay := Tema.dugme(tr("AYARLAR"))
	ay.custom_minimum_size.y = 104
	ay.pressed.connect(func() -> void: ayarlar.emit())
	h2.add_child(ay)
	var su := Tema.yazi("%s  |  %s" % [ProjectSettings.get_setting("application/config/version"), tr("SURUM")], 24, Color(Tema.SOLUK, 0.8))
	su.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(su)


func ac(var_mi: bool) -> void:
	kayit_var = var_mi
	visible = true
	_ozet.visible = var_mi
	_yeni.visible = var_mi
	_yeni.text = tr("MENU_YENI")
	Tema.dugme_stili(_yeni, "", Tema.ZEMIN2, Tema.CIZGI)
	_bas.text = tr("MENU_DEVAM" if var_mi else "MENU_BASLA")
	_deger["sv"].text = str(sim.liman_seviyesi)
	_deger["para"].text = SayfaKasa.GunGrafigi.kisa(sim.para) if sim.para >= 1.0e6 else Tema.para(sim.para)
	_deger["itibar"].text = Tema.sayi(sim.itibar / 20.0, 1)
	_deger["gemi"].text = Tema.sayi(sim.biten_gemi)
	var g := sim.gecen_gun()
	_deger["gun"].text = Tema.sayi(g + 1)
	_yer.text = tr(Veri.liman_bilgi["ad"])
	_gun.text = tr("MENU_GUN").format([Tema.sayi(g)]) if g > 0 else tr("MENU_GUN_ILK")
	_gun.visible = var_mi


func bosluk_ver(ust: float, alt: float) -> void:
	_govde.add_theme_constant_override("margin_top", int(120 + ust))
	_govde.add_theme_constant_override("margin_bottom", int(44 + alt))
	_govde.add_theme_constant_override("margin_left", 56)
	_govde.add_theme_constant_override("margin_right", 56)


## Manzarayi yavasca kaydirir.
func guncelle(dt: float, k: LimanKamera) -> void:
	_t += dt
	k.v_offset = 0.0
	var m: Array = Veri.harita["kamera"]["menu"]
	k.uzaklik = m[2]
	k.hedef = Vector3(m[0] + sin(_t * 0.07) * 18.0, 0, m[1] + sin(_t * 0.05) * 16.0)
	_bas.self_modulate = Color.WHITE.lerp(Color(1.25, 1.25, 1.25), 0.5 + 0.5 * sin(_t * 2.4))
