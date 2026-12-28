extends Node
## Veri dosyalarini yukler. Butun sayilar ve dengeler res://data altindadir.

var harita: Dictionary
var denge: Dictionary
var ekipman: Dictionary
var gemiler: Dictionary
var yukler: Dictionary
var hava: Dictionary
var gorevler: Array
var gelistirmeler: Array
var seviyeler: Dictionary
var piyasa: Dictionary
var sozlesmeler: Dictionary
var konteyner: Dictionary
var sivi: Dictionary
var demiryolu: Dictionary
var derin: Dictionary
var fabrika: Dictionary
var yolcu: Dictionary
var hikaye: Dictionary
var olaylar: Dictionary
var ihracat: Dictionary
var ekip: Dictionary
var hedefler: Dictionary
var dukkan: Dictionary
var uretim: Dictionary
var limanlar: Array = []            ## data/limanlar.json
var paket_adres := ""
var liman := "ana"                  ## oynanan liman
var liman_bilgi: Dictionary


func _init() -> void:
	yukle()


func yukle() -> void:
	var l := json_oku("res://data/limanlar.json")
	limanlar = l["limanlar"]
	paket_adres = l["adres"]
	liman_bilgi = liman_tanim(liman)
	harita = json_oku("res://data/harita.json")
	_ustune(harita, liman_bilgi.get("harita", {}))
	denge = json_oku("res://data/denge.json")
	ekipman = json_oku("res://data/ekipman.json")
	gemiler = json_oku("res://data/gemiler.json")
	hava = json_oku("res://data/hava.json")
	uretim = json_oku(kaynak("res://assets/harita_uretim.json"))
	gorevler = json_oku("res://data/gorevler.json")["adimlar"]
	gelistirmeler = json_oku("res://data/gelistirmeler.json")["liste"]
	seviyeler = json_oku("res://data/seviyeler.json")
	piyasa = json_oku("res://data/piyasa.json")
	sozlesmeler = json_oku("res://data/sozlesmeler.json")
	konteyner = json_oku("res://data/konteyner.json")
	sivi = json_oku("res://data/sivi.json")
	derin = json_oku("res://data/derin.json")
	fabrika = json_oku("res://data/fabrika.json")
	yolcu = json_oku("res://data/yolcu.json")
	hikaye = json_oku("res://data/hikaye.json")
	ihracat = json_oku("res://data/ihracat.json")
	olaylar = json_oku("res://data/olaylar.json")
	ekip = json_oku("res://data/ekip.json")
	hedefler = json_oku("res://data/hedefler.json")
	dukkan = json_oku("res://data/dukkan.json")
	demiryolu = json_oku("res://data/demiryolu.json")
	yukler = {}
	for y in json_oku("res://data/yukler.json")["yukler"]:
		y["renk_c"] = Color(y["renk"])
		y["renk2_c"] = Color(y["renk2"])
		yukler[y["id"]] = y
	var c: Dictionary = liman_bilgi.get("fiyat", {})
	for id in c:
		yukler[id]["gelir_ton"] = float(yukler[id]["gelir_ton"]) * float(c[id])


func liman_tanim(id: String) -> Dictionary:
	for q in limanlar:
		if q["id"] == id:
			return q
	return limanlar[0]


## Limani degistirir; paketi yoksa ya da bozuksa ana limanda kalir. Sahne yeniden kurulmadan once cagrilir.
func liman_sec(id: String) -> bool:
	var tamam := id == "ana" or Paket.yukle(liman_tanim(id))
	liman = id if tamam else "ana"
	yukle()
	return tamam


## Ortak bir varligin bu limandaki karsiligi varsa onun yolu.
func kaynak(yol: String) -> String:
	if liman != "ana":
		var y := yol.replace("res://assets/", "res://limanlar/%s/" % liman)
		if ResourceLoader.exists(y) or FileAccess.file_exists(y):
			return y
	return yol


static func _ustune(a: Dictionary, b: Dictionary) -> void:
	for k in b:
		if b[k] is Dictionary and a.get(k) is Dictionary and not (k as String).begins_with("baslangic"):
			_ustune(a[k], b[k])
		else:
			a[k] = b[k]


static func json_oku(yol: String) -> Dictionary:
	var m := FileAccess.get_file_as_string(yol)
	if m.is_empty():
		push_error("Veri dosyasi okunamadi: " + yol)
		return {}
	var j := JSON.new()
	if j.parse(m) != OK:
		push_error("%s satir %d: %s" % [yol, j.get_error_line(), j.get_error_message()])
		return {}
	return j.data
