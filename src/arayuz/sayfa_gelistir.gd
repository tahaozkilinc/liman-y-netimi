class_name SayfaGelistir
extends Sayfa
## Gelistirme listesi: alinabilenler ustte, kilitliler altta.

signal yerine_git(yer: Array)
signal alindi(id: String)

var _satir := {}
var _sira: Array = []


func _kur() -> void:
	for g in sim.gl.liste:
		_satir[g["id"]] = _satir_yap(g)


func _satir_yap(g: Dictionary) -> Dictionary:
	var id: String = g["id"]
	var p := satir_kutusu()
	icerik.add_child(p)
	var h := Tema.kutu_satir(16)
	p.add_child(h)
	var git := Button.new()
	git.focus_mode = Control.FOCUS_NONE
	git.icon = Tema.simge_doku(g["simge"])
	git.expand_icon = true
	git.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	git.custom_minimum_size = Vector2(96, 96)
	git.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	git.mouse_filter = Control.MOUSE_FILTER_PASS
	git.pressed.connect(func() -> void: yerine_git.emit(g["yer"]))
	h.add_child(git)
	var v := Tema.kutu_sutun(2)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(v)
	var ust := Tema.kutu_satir(10)
	v.add_child(ust)
	var ad := Tema.yazi(tr(g["ad"]), 32, Tema.YAZI, true)
	ust.add_child(ad)
	var sv := Tema.yazi("", 25, Tema.VURGU, true)
	ust.add_child(sv)
	var e := Tema.yazi("", 27, Tema.SOLUK)
	e.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(e)
	var c := Tema.cubuk(Tema.UYARI, 12)
	v.add_child(c)
	var b := dugme("", 232)
	b.pressed.connect(func() -> void:
		if sim.gelistir(id):
			alindi.emit(id)
			yenile())
	h.add_child(b)
	return {"kok": p, "git": git, "sv": sv, "etki": e, "cubuk": c, "dugme": b, "stil": ""}


## Sayfa acilinca ve alim yapilinca siralar; acikken satirlar yer degistirmez.
func yenile() -> void:
	var a: Array = []
	for g in sim.gl.liste:
		var id: String = g["id"]
		var d := sim.gelistirme_durumu(id)
		var s := sim.gl.sonraki(id)
		var p := 0.0
		match d:
			"insaat":
				p = 0.0
			"", "para":
				p = 1.0e3 + float(s["maliyet"]) / 1.0e4
			"seviye":
				p = 1.0e5 + float(s["sv"]) * 1.0e3 + float(s["maliyet"]) / 1.0e4
			"gerek":
				p = 1.0e6
			"bitti":
				p = 2.0e6
		a.append([p, id])
	a.sort()
	for i in a.size():
		icerik.move_child(_satir[a[i][1]]["kok"], i)
	_tazele()


## "Kepce 16 -> 18 t" gibi etki yazisi.
static func etki_yazisi(gl: Gelistirme, g: Dictionary) -> String:
	return "  ".join(PackedStringArray(etkiler(g, gl.seviye[g["id"]])))


## sv seviyesinden bir sonrakine gecince degisenler, satir satir.
static func etkiler(g: Dictionary, sv: int) -> Array:
	var ilk: Dictionary = g["seviyeler"][sv]
	var son: Dictionary = g["seviyeler"][sv + 1] if sv + 1 < g["seviyeler"].size() else {}
	var m := []
	for e in g["etki"]:
		var t: String = TranslationServer.translate(e[0] if e[1] != "acik" else "ETKI_ACIK_" + g["id"].to_upper())
		if e[1] == "acik":
			m.append(t)
			continue
		var x: float = ilk[e[1]]
		var y: bool = e[2] == "%"
		var bir: String = (" " + Tema.birim(e[2])) if e[2] != "" and not y else ""
		if son.is_empty():
			m.append("%s %s%s" % [t, Tema.yuzde(x) if y else Tema.sayi(x, e[3]), bir])
		elif float(son[e[1]]) != x:
			m.append("%s %s > %s%s" % [t, Tema.yuzde(x) if y else Tema.sayi(x, e[3]), Tema.yuzde(float(son[e[1]])) if y else Tema.sayi(float(son[e[1]]), e[3]), bir])
	var o: String = g.get("ozel", "")
	if o != "" and not son.is_empty():
		var k: String = o + str(sv + 1)
		if TranslationServer.translate(k) != k:
			m.append(TranslationServer.translate(k))
	return m


func _tazele() -> void:
	_sag.text = Tema.para(sim.para)
	for g in sim.gl.liste:
		var id: String = g["id"]
		var s: Dictionary = _satir[id]
		var son := sim.gl.sonraki(id)
		var d := sim.gelistirme_durumu(id)
		var n: int = sim.gl.seviye[id]
		s["sv"].text = "%s %d" % [tr("SV"), n] if n > 0 else ""
		s["etki"].text = etki_yazisi(sim.gl, g)
		s["cubuk"].visible = d == "insaat"
		var b: Button = s["dugme"]
		b.disabled = d != ""
		var stil := "kapali"
		match d:
			"":
				b.text = Tema.para(son["maliyet"])
				stil = "al"
			"para":
				b.text = Tema.para(son["maliyet"])
				stil = "az"
			"seviye":
				b.text = "%s %d" % [tr("SEVIYE"), int(son["sv"])]
			"gerek":
				b.text = tr("GEREK_" + g["gerek"].to_upper())
			"bitti":
				b.text = tr("TAMAM")
			"insaat":
				b.text = Tema.sure((sim.gl.insaat[id]["sure"] - sim.gl.insaat[id]["t"]))
				s["cubuk"].value = sim.gl.ilerleme(id)
				stil = "insa"
		if stil != s["stil"]:
			s["stil"] = stil
			var r: Color = {"al": Color(0.13, 0.50, 0.28), "az": Tema.ZEMIN2, "insa": Color(0.36, 0.25, 0.08)}.get(stil, Color(0.06, 0.10, 0.15))
			var ci: Color = {"al": Color(0.45, 0.88, 0.55), "az": Tema.CIZGI, "insa": Tema.UYARI}.get(stil, Color(1, 1, 1, 0.08))
			Tema.dugme_stili(b, "", r, ci)
			b.add_theme_stylebox_override("disabled", Tema.kutu(r, 12, ci, 10))
			b.add_theme_color_override("font_disabled_color", {"az": Tema.UYARI, "insa": Tema.UYARI}.get(stil, Tema.SOLUK))
			var acik: bool = stil != "kapali"
			s["git"].self_modulate.a = 1.0 if acik or n > 0 else 0.55
			Tema.dugme_stili(s["git"], "", Color(0.10, 0.36, 0.58) if acik or n > 0 else Tema.ZEMIN2, Tema.CIZGI)
