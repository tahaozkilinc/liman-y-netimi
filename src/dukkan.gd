class_name Dukkan
extends Node
## Magaza ve istege bagli odullu reklamlar. Zorla reklam yoktur; oyun bunlarsiz da eksiksiz calisir.
## Telefon kodu (araclar/ios/magaza.mm) ile dosya uzerinden konusulur:
##   dukkan_istek_N.json   oyun yazar: {"no", "ne": basla | al | geri_yukle | onay | reklam_hazirla | reklam_goster | gizlilik, ...}
##   dukkan_durum.json     telefon yazar: {"magaza", "fiyat": {kod: metin}, "surec", "hata": [sira, neden], "islemler": [{"id", "kod"}],
##                         "reklam", "sonuc": [istek no, odul | vazgecti | hata], "gizlilik"}
## Satin alma ancak oyun kaydina yazildiktan sonra onaylanir; yarim kalan islem sonraki aciliste yeniden gelir.

signal odul_verildi(tur: String, tutar: float)
signal urun_verildi(id: String, tutar: float)
signal olmadi(neden: String)
signal degisti

const ISTEK := "dukkan_istek_%d.json"
const DURUM := "dukkan_durum.json"
const BEKLE_SN := 8.0

static var kok := "user://"
static var zorla := false             ## denetim: telefon olmadan calisir

var sim: LimanSim
var kaydet: Callable                  ## oyunu kaydeder, basariyi dondurur
var kapali_tutar := 0.0               ## son donuste kapaliyken kazanilan para (ek odul bundan hesaplanir)
var durum := {}
var gosteriliyor := false             ## reklam ekranda: oyun durur, ses kesilir

var _k := {"reklamsiz": false, "gun": 0, "say": {}, "islem": [], "beklenen": {}}
static var _no := 0                   ## sahne yenilense de artar: telefon kodu ayni kalir
var _metin := ""
var _t := 0.0
var _iste_no := -1
var _iste_tur := ""
var _iste_t := 0.0
var _iste_x := 0.0
static var _hata_no := 0
var _hazirla := false


static func destek() -> bool:
	return zorla or (Veri.dukkan.get("acik", false) and OS.get_name() == "iOS")


func kur(s: LimanSim, kaydedici: Callable) -> void:
	sim = s
	kaydet = kaydedici
	_k.merge(Kayit.ortak_oku("dukkan"), true)
	if not destek():
		return
	# onceki calismadan kalan istek ve durum gecersizdir
	var d := DirAccess.open(kok)
	if d:
		for f in d.get_files():
			if f.begins_with("dukkan_istek_") or f == DURUM:
				d.remove(f)
	_gonder({"ne": "basla", "kodlar": Veri.dukkan["urunler"].map(func(u: Dictionary) -> String: return u["kod"])})


func reklamsiz() -> bool:
	return _k["reklamsiz"]


func _gonder(q: Dictionary) -> int:
	_no += 1
	q["no"] = _no
	var ad := kok + ISTEK % _no
	var f := FileAccess.open(ad + ".tmp", FileAccess.WRITE)
	if f == null:
		return -1
	f.store_string(JSON.stringify(q))
	f.close()
	DirAccess.rename_absolute(ad + ".tmp", ad)
	return _no


func _yaz() -> bool:
	return Kayit.ortak_yaz("dukkan", _k)


# ------------------------------------------------------------------ odullu reklam
func _gun_bak() -> void:
	var g := int(Bildirimler.yerel_an() / 86400.0)
	if g != int(_k["gun"]):
		_k["gun"] = g
		_k["say"] = {}


func kalan(tur: String) -> int:
	_gun_bak()
	return maxi(0, int(Veri.dukkan["odullu"][tur]["gunluk"]) - int(_k["say"].get(tur, 0)))


## Odulun simdi verecegi sey: para tutari ya da kisalacak sure (sn). 0: ise yaramaz.
func odul_degeri(tur: String) -> float:
	var o: Dictionary = Veri.dukkan["odullu"][tur]
	match tur:
		"sponsor":
			return _yuvarla(maxf(sim.ortalama_dk() * float(o["dk"]), float(o["en_az"])))
		"kapali":
			return roundf(kapali_tutar * float(o["oran"]))
		"usta":
			var t := 0.0
			for l in [sim.gl.insaat, sim.ekip.egitim]:
				for id in l:
					t = maxf(t, float(l[id]["sure"]) - float(l[id]["t"]))
			return t
	return 0.0


## Reklam dugmesi gosterilsin mi: hak var, ise yarar ve reklam hazir (ya da reklamsiz paket alinmis).
func odul_var(tur: String) -> bool:
	return destek() and not gosteriliyor and sim.liman_seviyesi >= int(Veri.dukkan["acilis_sv"]) and kalan(tur) > 0 \
		and odul_degeri(tur) >= 1.0 and (reklamsiz() or durum.get("reklam", "") == "hazir")


func odul_iste(tur: String) -> void:
	if not odul_var(tur):
		return
	if reklamsiz():
		_odul_ver(tur, odul_degeri(tur))
		return
	_iste_tur = tur
	_iste_t = 0.0
	_iste_x = odul_degeri(tur)          # dugmede yazan tutar reklam sirasinda degismez
	gosteriliyor = true
	_iste_no = _gonder({"ne": "reklam_goster"})
	degisti.emit()


func _odul_ver(tur: String, x: float) -> void:
	_gun_bak()
	_k["say"][tur] = int(_k["say"].get(tur, 0)) + 1
	match tur:
		"sponsor":
			sim.destek_ekle(x)
		"kapali":
			sim.destek_ekle(x)
			kapali_tutar = 0.0
		"usta":
			sim.isleri_bitir()
	_yaz()
	kaydet.call()
	odul_verildi.emit(tur, x)
	degisti.emit()


# ------------------------------------------------------------------ satin alma
func urun(id: String) -> Dictionary:
	for u in Veri.dukkan["urunler"]:
		if u["id"] == id or u["kod"] == id:
			return u
	return {}


## Para paketinin su an verecegi tutar.
func tutar(u: Dictionary) -> float:
	return _yuvarla(maxf(sim.ortalama_dk() * 60.0 * float(u["saat"]), float(u["en_az"]))) if u.has("saat") else 0.0


func fiyat(u: Dictionary) -> String:
	return durum.get("fiyat", {}).get(u["kod"], "")


func mesgul() -> bool:
	return str(durum.get("surec", "")) != ""


func al(id: String) -> void:
	var u := urun(id)
	if u.is_empty() or fiyat(u) == "" or mesgul() or (id == "reklamsiz" and reklamsiz()):
		return
	if u.has("saat"):
		# ekranda gorulen tutar odeme uzasa da korunur
		_k["beklenen"][id] = maxf(tutar(u), float(_k["beklenen"].get(id, 0.0)))
		_yaz()
	durum["surec"] = u["kod"]
	_gonder({"ne": "al", "kod": u["kod"]})
	degisti.emit()


func geri_yukle() -> void:
	if not mesgul():
		durum["surec"] = "geri"
		_gonder({"ne": "geri_yukle"})
		degisti.emit()


func gizlilik_ac() -> void:
	_gonder({"ne": "gizlilik"})


func _islemler(l: Array) -> void:
	var onay := []
	for q in l:
		var id := str(q["id"])
		var u := urun(str(q["kod"]))
		if u.is_empty():
			continue
		if u["id"] == "reklamsiz":
			var yeni := not reklamsiz()
			_k["reklamsiz"] = true
			if not _yaz():
				continue
			onay.append(id)
			if yeni:
				urun_verildi.emit("reklamsiz", 0.0)
			continue
		if not id in _k["islem"] and not id in sim.alinan_islem:
			var x := maxf(tutar(u), float(_k["beklenen"].get(u["id"], 0.0)))
			sim.destek_ekle(x, id)
			urun_verildi.emit(u["id"], x)
		# para ve islem numarasi ayni kayit dosyasina birlikte yazilir; yazilamazsa onaylanmaz, yeniden denenir
		if not id in _k["islem"]:
			if not kaydet.call():
				continue
			_k["islem"].append(id)
			_k["islem"] = _k["islem"].slice(-300)
			_k["beklenen"].erase(u["id"])
			if not _yaz():
				_k["islem"].erase(id)
				continue
		onay.append(id)
	if not onay.is_empty():
		_gonder({"ne": "onay", "idler": onay})
	degisti.emit()


# ------------------------------------------------------------------
func guncelle(dt: float) -> void:
	if not destek():
		return
	if not _hazirla and not reklamsiz() and sim.liman_seviyesi >= int(Veri.dukkan["acilis_sv"]):
		_hazirla = true
		_gonder({"ne": "reklam_hazirla"})
	if gosteriliyor:
		_iste_t += dt
	_t += dt
	if _t < 0.3:
		return
	_t = 0.0
	_oku()
	if gosteriliyor and _iste_t > BEKLE_SN and durum.get("reklam", "") != "gosteriliyor":
		_reklam_bitti("hata")


func _oku() -> void:
	if not FileAccess.file_exists(kok + DURUM):
		return
	var m := FileAccess.get_file_as_string(kok + DURUM)
	if m == "" or m == _metin:
		return
	var d: Variant = JSON.parse_string(m)
	if not d is Dictionary:
		return
	_metin = m
	durum = d
	var s: Array = d.get("sonuc", [])
	if gosteriliyor and s.size() == 2 and int(s[0]) == _iste_no:
		_reklam_bitti(s[1])
	var h: Array = d.get("hata", [])
	if h.size() == 2 and int(h[0]) > _hata_no:
		_hata_no = int(h[0])
		olmadi.emit(str(h[1]))
	if not d.get("islemler", []).is_empty():
		_islemler(d["islemler"])
	degisti.emit()


func _reklam_bitti(sonuc: String) -> void:
	gosteriliyor = false
	_iste_no = -1
	if sonuc == "odul":
		_odul_ver(_iste_tur, _iste_x)
	else:
		olmadi.emit("reklam_" + sonuc)
	degisti.emit()


## Okunakli tutar: ilk uc basamak kalir.
static func _yuvarla(x: float) -> float:
	var b := pow(10.0, maxf(floorf(log(maxf(x, 1.0)) / log(10.0)) - 2.0, 0.0))
	return roundf(x / b) * b
