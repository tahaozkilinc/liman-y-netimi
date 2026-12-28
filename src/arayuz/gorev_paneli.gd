class_name GorevPaneli
extends PanelContainer
## "Aktif Gorevler" paneli. Ilerleme benzetimdeki Gorevler sinifindadir; burasi yalniz gosterir.

signal dokunuldu

var sim: LimanSim
var _rozet: Label
var _gorunen: Array = []
var _satir := {}
var _liste: VBoxContainer
var _baslik: HBoxContainer
var _dar := false
var hiz := 1.0


func kur(s: LimanSim) -> void:
	sim = s
	add_theme_stylebox_override("panel", Tema.kutu(Tema.ZEMIN, 16, Tema.CIZGI, 16))
	mouse_filter = Control.MOUSE_FILTER_STOP
	size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var v := Tema.kutu_sutun(10)
	add_child(v)
	_baslik = Tema.kutu_satir(10)
	v.add_child(_baslik)
	_baslik.add_child(Tema.simge("tamam", 34, Tema.VURGU))
	_baslik.add_child(Tema.yazi(tr("GOREVLER"), 34, Tema.YAZI, true))
	_baslik.add_child(Tema.bosluk())
	_rozet = Tema.yazi("", 26, Tema.UYARI, true)
	_baslik.add_child(_rozet)
	gui_input.connect(func(o: InputEvent) -> void:
		if o is InputEventMouseButton and o.pressed and o.button_index == MOUSE_BUTTON_LEFT:
			dokunuldu.emit())
	_liste = Tema.kutu_sutun(10)
	v.add_child(_liste)


func dar(d: bool) -> void:
	_dar = d
	_baslik.visible = not d


func guncelle(dt: float) -> void:
	var aktif := sim.gorev.guncelle(dt, sim.liman_seviyesi)
	# suren hikaye gorevi en ustte durur
	if not sim.hikaye.gorev.is_empty() and not _dar:
		aktif = [{"id": "hk_" + sim.hikaye.gorev["id"], "hikaye": true, "ad": Hikaye.anahtar(sim.hikaye.gorev["id"], "G")}] + aktif.slice(0, 2)
	# siradaki gorevler azalinca bosalan yeri gunluk gorevler doldurur
	aktif = aktif.duplicate()
	for q in sim.hedef.gunluk:
		if aktif.size() < 3 and not q["bitti"]:
			aktif.append({"id": "gn_" + q["id"], "gunluk": q})
	_gorunen = aktif
	var n := sim.hedef.hazir_sayisi(sim) + (1 if sim.hedef.haftalik == "hazir" else 0)
	_rozet.text = tr("HEDEF_ROZET").format([n]) if n > 0 else tr("HEDEF_AC")
	_rozet.add_theme_color_override("font_color", Tema.UYARI if n > 0 else Tema.SOLUK)
	if _dar and aktif.size() > 1:
		aktif = aktif.slice(0, 1)
	var var_olan := {}
	for g in aktif:
		var_olan[g["id"]] = true
		if not _satir.has(g["id"]):
			_satir_ekle(g)
		_satir_guncelle(g)
	for id in _satir.keys():
		if not var_olan.has(id):
			_satir[id]["kok"].queue_free()
			_satir.erase(id)
	visible = not aktif.is_empty() or (not _dar and (n > 0 or not sim.hedef.gunluk.is_empty()))


func _satir_ekle(g: Dictionary) -> void:
	var kok := Tema.kutu_sutun(4)
	_liste.add_child(kok)
	# sira: gorevler dosyasindaki duzen
	var i := 0
	for q in _gorunen:
		if q["id"] == g["id"]:
			break
		if _satir.has(q["id"]):
			i += 1
	_liste.move_child(kok, mini(i, _liste.get_child_count() - 1))
	var h := Tema.kutu_satir(10)
	kok.add_child(h)
	var s := Tema.simge("tamam", 30, Color(1, 1, 1, 0.18))
	h.add_child(s)
	var ad := Tema.yazi(SayfaHedef.gunluk_yazi(g["gunluk"], sim) if g.has("gunluk") else tr(g["ad"]), 28)
	ad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ad.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	h.add_child(ad)
	var say := Tema.yazi("", 25, Tema.IYI, true)
	h.add_child(say)
	var c := Tema.cubuk(Tema.VURGU, 8)
	kok.add_child(c)
	_satir[g["id"]] = {"kok": kok, "simge": s, "ad": ad, "say": say, "cubuk": c}


func _satir_guncelle(g: Dictionary) -> void:
	var s: Dictionary = _satir[g["id"]]
	if g.has("gunluk"):
		var q: Dictionary = g["gunluk"]
		s["ad"].text = SayfaHedef.gunluk_yazi(q, sim)
		s["say"].text = "+" + SayfaKasa.GunGrafigi.kisa(q["odul"])
		s["cubuk"].value = sim.hedef.ilerleme(q, sim) / q["hedef"]
		s["simge"].texture = Tema.simge_doku("saat")
		s["simge"].self_modulate = Tema.SOLUK
		return
	if g.has("hikaye"):
		if sim.hikaye.gorev.is_empty():
			return
		var hd := float(sim.hikaye.bolum(sim.hikaye.gorev["id"])["gorev"]["hedef"])
		var de := sim.hikaye.gorev_deger(sim)
		var ka := sim.hikaye.kalan()
		s["say"].text = Tema.sure(ka / maxf(hiz, 1.0)) if ka >= 0.0 else "%s/%s" % [Tema.sayi(floorf(de)), Tema.sayi(hd)]
		s["say"].add_theme_color_override("font_color", Tema.KOTU if ka >= 0.0 and ka < 120.0 else Tema.UYARI)
		s["cubuk"].value = de / hd
		s["simge"].texture = Tema.simge_doku("sozlesme")
		s["simge"].self_modulate = Tema.UYARI
		return
	var h := float(g["hedef"])
	var bitti: bool = sim.gorev.biten.has(g["id"])
	var d := h if bitti else clampf(sim.gorev.deger(g), 0.0, h)
	s["say"].text = "+" + SayfaKasa.GunGrafigi.kisa(float(g["odul"]))
	s["cubuk"].value = d / h
	s["cubuk"].visible = h > 1.0
	s["simge"].self_modulate = Tema.IYI if bitti else Color(1, 1, 1, 0.18)
	s["ad"].add_theme_color_override("font_color", Tema.IYI if bitti else Tema.YAZI)
