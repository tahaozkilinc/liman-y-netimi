class_name Tema
extends RefCounted
## Arayuzun ortak renkleri, yazi tipleri ve parca ureticileri.

const ZEMIN := Color(0.050, 0.094, 0.141, 0.93)
const ZEMIN2 := Color(0.085, 0.150, 0.215, 0.95)
const CIZGI := Color(0.170, 0.310, 0.430, 0.9)
const VURGU := Color(0.16, 0.62, 0.95)
const YAZI := Color(0.94, 0.97, 0.99)
const SOLUK := Color(0.62, 0.72, 0.80)
const IYI := Color(0.38, 0.83, 0.50)
const UYARI := Color(0.97, 0.69, 0.25)
const KOTU := Color(0.93, 0.39, 0.32)

static var _simge := {}


static func kalin() -> Font:
	return load("res://assets/fontlar/RobotoCondensed-Bold.ttf")


static func ince() -> Font:
	return load("res://assets/fontlar/RobotoCondensed-Regular.ttf")


static func kutu(renk: Color, kose := 14, cizgi := Color.TRANSPARENT, ic := 0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = renk
	s.set_corner_radius_all(kose)
	s.corner_detail = 6
	if cizgi.a > 0.0:
		s.border_color = cizgi
		s.set_border_width_all(2)
	s.set_content_margin_all(ic)
	return s


static func tema() -> Theme:
	var t := Theme.new()
	t.default_font = ince()
	t.default_font_size = 32
	t.set_font("font", "Button", kalin())
	t.set_font_size("font_size", "Button", 34)
	t.set_color("font_color", "Button", YAZI)
	t.set_color("font_hover_color", "Button", YAZI)
	t.set_color("font_pressed_color", "Button", YAZI)
	t.set_color("font_focus_color", "Button", YAZI)
	t.set_color("font_hover_pressed_color", "Button", YAZI)
	t.set_color("font_disabled_color", "Button", Color(SOLUK, 0.55))
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	dugme_stili(t, "Button", ZEMIN2, CIZGI)
	return t


static func dugme_stili(t: Object, tur: String, renk: Color, cizgi: Color) -> void:
	var n := kutu(renk, 12, cizgi, 10)
	var b := kutu(renk.lightened(0.16), 12, VURGU, 10)
	var d := kutu(Color(renk, renk.a * 0.5), 12, Color(cizgi, 0.3), 10)
	if t is Theme:
		t.set_stylebox("normal", tur, n)
		t.set_stylebox("hover", tur, n)
		t.set_stylebox("pressed", tur, b)
		t.set_stylebox("hover_pressed", tur, b)
		t.set_stylebox("disabled", tur, d)
	else:
		var c := t as Control
		c.add_theme_stylebox_override("normal", n)
		c.add_theme_stylebox_override("hover", n)
		c.add_theme_stylebox_override("pressed", b)
		c.add_theme_stylebox_override("hover_pressed", b)
		c.add_theme_stylebox_override("disabled", d)


static func panel(renk := ZEMIN, ic := 16) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", kutu(renk, 16, CIZGI, ic))
	p.mouse_filter = Control.MOUSE_FILTER_STOP
	return p


static func yazi(metin: String, boy := 32, renk := YAZI, kal := false) -> Label:
	var l := Label.new()
	l.text = metin
	l.add_theme_font_size_override("font_size", boy)
	l.add_theme_color_override("font_color", renk)
	if kal:
		l.add_theme_font_override("font", kalin())
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


static func simge_doku(ad: String) -> Texture2D:
	if not _simge.has(ad):
		_simge[ad] = load("res://assets/ikonlar/%s.png" % ad)
	return _simge[ad]


static func simge(ad: String, boy: float, renk := YAZI) -> TextureRect:
	var r := TextureRect.new()
	r.texture = simge_doku(ad)
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.custom_minimum_size = Vector2(boy, boy)
	r.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	r.self_modulate = renk
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


static func dugme(metin: String, ana := false) -> Button:
	var b := Button.new()
	b.text = metin
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(0, 92)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.clip_text = true
	b.draw.connect(sigdir.bind(b))
	if ana:
		dugme_stili(b, "", Color(0.10, 0.45, 0.76), Color(0.42, 0.78, 1.0))
	return b


## Dugme yazisi sigmazsa puntosu kuculur (Almanca ve Fransizca metinler daha uzundur).
static func sigdir(b: Button) -> void:
	if not b.has_meta("punto"):
		b.set_meta("punto", b.get_theme_font_size("font_size"))
	var tam: int = b.get_meta("punto")
	var su_an := b.get_theme_font_size("font_size")
	if su_an != int(b.get_meta("punto_son", su_an)):
		tam = su_an        # baska bir yer puntoyu degistirmis
		b.set_meta("punto", tam)
	var yer := b.size.x - b.get_theme_stylebox("normal").get_minimum_size().x
	if b.icon:
		yer -= b.get_theme_constant("icon_max_width") + b.get_theme_constant("h_separation")
	var en := b.get_theme_font("font").get_string_size(b.tr(b.text), HORIZONTAL_ALIGNMENT_LEFT, -1, tam).x
	var n := tam if en <= yer or yer <= 0.0 else maxi(18, int(tam * yer / en))
	b.set_meta("punto_son", n)
	if n != su_an:
		b.add_theme_font_size_override.call_deferred("font_size", n)


static func cubuk(renk := VURGU, boy := 18) -> ProgressBar:
	var c := ProgressBar.new()
	c.show_percentage = false
	c.max_value = 1.0
	c.step = 0.0
	c.custom_minimum_size = Vector2(0, boy)
	c.add_theme_stylebox_override("background", kutu(Color(0.02, 0.05, 0.08, 0.9), int(boy / 2.0)))
	c.add_theme_stylebox_override("fill", kutu(renk, int(boy / 2.0)))
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


static func kutu_satir(ara := 12) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", ara)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return h


static func kutu_sutun(ara := 8) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", ara)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return v


static func bosluk() -> Control:
	var c := Control.new()
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


# ------------------------------------------------------------------ sayi bicimleri (dile gore)
static func _tr_mi() -> bool:
	return TranslationServer.get_locale().begins_with("tr")


## Turkcede %45, diger dillerde 45%.
static func yuzde(x: float) -> String:
	var n := int(roundf(x))
	return ("%%%d" if _tr_mi() else "%d%%") % n


## Kisa para yaziminda bin ve milyon ekleri.
static func kisa_ek(milyon: bool) -> String:
	return (" Mn" if milyon else " B") if _tr_mi() else ("M" if milyon else "K")


## Veri dosyalarindaki birimler Turkcedir; gosterirken cevrilir.
static func birim(b: String) -> String:
	return {"sn": TranslationServer.translate("BIRIM_SN"), "t/sn": TranslationServer.translate("BIRIM_TSN")}.get(b, b)


static func sayi(x: float, ondalik := 0) -> String:
	var m := ("%." + str(ondalik) + "f") % absf(x)
	var p := m.split(".")
	var t := p[0]
	var s := ""
	var dil := TranslationServer.get_locale().left(2)
	var ayrac := "," if dil == "en" else (char(0xA0) if dil == "fr" else ".")
	while t.length() > 3:
		s = ayrac + t.right(3) + s
		t = t.left(t.length() - 3)
	s = t + s
	if p.size() > 1:
		s += ("." if dil == "en" else ",") + p[1]
	return ("-" if x < 0.0 and s.trim_prefix("0") != "" else "") + s


static func para(x: float) -> String:
	return ("-$" if x < -0.5 else "$") + sayi(absf(x))


static func sure(sn: float) -> String:
	var s := int(ceilf(maxf(sn, 0.0)))
	return "%d:%02d" % [s / 60, s % 60]


## Buyuk harf; Turkcede i ve i noktasiz ayrimi korunur.
static func buyuk(m: String) -> String:
	if TranslationServer.get_locale().begins_with("tr"):
		m = m.replace("i", "\u0130").replace("\u0131", "I")
	return m.to_upper()
