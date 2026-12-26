class_name GorevPaneli
extends PanelContainer
## "Aktif Gorevler" paneli. Adimlar data/gorevler.json dosyasindan gelir.

signal tamamlandi(ad: String)

const EN_COK := 3

var sayac := {}          ## olay -> bastan beri toplam
var biten := {}          ## gorev id -> tamamlanma ani (ms)
var _bas := {}           ## gorev id -> gorundugu andaki sayac
var _satir := {}
var _liste: VBoxContainer
var _baslik: HBoxContainer
var _dar := false
var _t := 0.0


func _init() -> void:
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
	_liste = Tema.kutu_sutun(10)
	v.add_child(_liste)


func olay(ad: String, miktar: float) -> void:
	sayac[ad] = float(sayac.get(ad, 0.0)) + miktar


func dar(d: bool) -> void:
	_dar = d
	_baslik.visible = not d


func _deger(g: Dictionary) -> float:
	return float(sayac.get(g["olay"], 0.0)) - (float(_bas.get(g["id"], 0.0)) if g.get("gorununce", false) else 0.0)


## Ekranda en ustteki tamamlanmamis gorevin kimligi (ogretici oku icin).
func siradaki() -> String:
	for g in Veri.gorevler:
		if not biten.has(g["id"]):
			return g["id"]
	return ""


func guncelle(dt: float) -> void:
	_t += dt
	var aktif: Array = []
	for g in Veri.gorevler:
		var id: String = g["id"]
		if biten.has(id):
			if _t - biten[id] < 2.2:
				aktif.append(g)
			continue
		if aktif.size() >= EN_COK:
			break
		if not _bas.has(id):
			_bas[id] = float(sayac.get(g["olay"], 0.0))
		if _deger(g) >= float(g["hedef"]) - 0.001:
			biten[id] = _t
			tamamlandi.emit(g["ad"])
		aktif.append(g)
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
	visible = not aktif.is_empty()


func _satir_ekle(g: Dictionary) -> void:
	var kok := Tema.kutu_sutun(4)
	_liste.add_child(kok)
	# sira: gorevler dosyasindaki duzen
	var i := 0
	for q in Veri.gorevler:
		if q["id"] == g["id"]:
			break
		if _satir.has(q["id"]):
			i += 1
	_liste.move_child(kok, mini(i, _liste.get_child_count() - 1))
	var h := Tema.kutu_satir(10)
	kok.add_child(h)
	var s := Tema.simge("tamam", 30, Color(1, 1, 1, 0.18))
	h.add_child(s)
	var ad := Tema.yazi(tr(g["ad"]), 29)
	ad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ad.clip_text = true
	h.add_child(ad)
	var say := Tema.yazi("", 27, Tema.SOLUK, true)
	h.add_child(say)
	var c := Tema.cubuk(Tema.VURGU, 8)
	kok.add_child(c)
	_satir[g["id"]] = {"kok": kok, "simge": s, "ad": ad, "say": say, "cubuk": c}


func _satir_guncelle(g: Dictionary) -> void:
	var s: Dictionary = _satir[g["id"]]
	var h := float(g["hedef"])
	var bitti := biten.has(g["id"])
	var d := h if bitti else clampf(_deger(g), 0.0, h)
	if h > 1.0:
		s["say"].text = "%s/%s" % ([Tema.sayi(d / 1000.0) + "B", Tema.sayi(h / 1000.0) + "B"] if h >= 10000.0 else [Tema.sayi(floorf(d)), Tema.sayi(h)])
	s["cubuk"].value = d / h
	s["cubuk"].visible = h > 1.0
	s["simge"].self_modulate = Tema.IYI if bitti else Color(1, 1, 1, 0.18)
	s["ad"].add_theme_color_override("font_color", Tema.IYI if bitti else Tema.YAZI)
