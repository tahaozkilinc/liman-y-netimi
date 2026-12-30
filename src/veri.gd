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
var tasinmis := false               ## bloklar ana limandakinden baska yerde mi
var _blok_t := {}                   ## blok -> Transform3D

## Bolgenin ait oldugu yerlesim blogu
const BOLGE_BLOK := {"dokme": "bati", "ihracat": "bati", "kuzey": "bati", "sivi": "bati", "rihtim2": "dogu", "derin_su": "derin", "yolcu": "yolcu", "konteyner": "guney", "demiryolu": "guney"}
const RIHTIM_BLOK := ["bati", "dogu", "guney", "bati", "derin", "bati"]


func _init() -> void:
	yukle()


func yukle() -> void:
	var l := json_oku("res://data/limanlar.json")
	limanlar = l["limanlar"]
	paket_adres = l["adres"]
	liman_bilgi = liman_tanim(liman)
	harita = json_oku("res://data/harita.json")
	if FileAccess.file_exists("res://data/liman_%s.json" % liman):
		_ustune(harita, json_oku("res://data/liman_%s.json" % liman))
	_blok_t.clear()
	tasinmis = harita.has("yerlesim")
	for ad: String in harita["bloklar"]:
		var y: Array = harita.get("yerlesim", {}).get(ad, [0, 0, 0])
		_blok_t[ad] = Transform3D(Basis(Vector3.UP, deg_to_rad(y[2])), Vector3(y[0], 0, y[1]))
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
	_kural(harita.get("kural", {}))
	var c: Dictionary = liman_bilgi.get("fiyat", {})
	for id in c:
		yukler[id]["gelir_ton"] = float(yukler[id]["gelir_ton"]) * float(c[id])


## Limanin kendine ozgu kurallari (data/liman_<id>.json, kural): hava, olay, denge gibi dosyalarin ustune yazar;
## gelistirmeler {id: {ek: seviye kaymasi, c: maliyet carpani, gerek}}, gorevler {id: [seviye, odul carpani]}, acilan {seviye: [simge, metin]}.
func _kural(k: Dictionary) -> void:
	for ad: String in ["hava", "olaylar", "denge", "yolcu", "sivi", "demiryolu"]:
		if k.has(ad):
			_ustune(get(ad), k[ad])
	for g: Dictionary in gelistirmeler:
		var d: Dictionary = k.get("gelistirmeler", {}).get(g["id"], {})
		for s: Dictionary in g["seviyeler"].slice(1) if not d.is_empty() else []:
			s["sv"] = int(s["sv"]) + int(d.get("ek", 0))
			s["maliyet"] = float(s["maliyet"]) * float(d.get("c", 1.0))
		if d.has("gerek"):
			g["gerek"] = d["gerek"]
	for g: Dictionary in gorevler:
		if k.get("gorevler", {}).has(g["id"]):
			var d: Array = k["gorevler"][g["id"]]
			g["sv"] = d[0]
			g["odul"] = float(g["odul"]) * float(d[1])
	for sv: String in k.get("acilan", {}):
		seviyeler["acilan"][int(sv) - 1] = k["acilan"][sv]


## Bu limanda yagan sey: yagmur, kar ya da kum.
func yagis() -> String:
	return harita.get("kural", {}).get("yagis", "yagmur")


## Yagmur metninin bu limandaki karsiligi (…_KAR, …_KUM).
func yagis_metni(k: String) -> String:
	return "%s_%s" % [k, yagis().to_upper()] if "YAGMUR" in k and yagis() != "yagmur" else k


## Benzetim ana limanin koordinatlariyla calisir; noktanin ait oldugu blok (data/harita.json, bloklar).
func blok(x: float, z: float) -> String:
	if tasinmis:
		for ad: String in harita["bloklar"]:
			if not ad.begins_with("_"):
				for q: Array in harita["bloklar"][ad]["yer"]:
					if x >= q[0] and x <= q[2] and z >= q[1] and z <= q[3]:
						return ad
	return "guney"


func blok_t(ad: String) -> Transform3D:
	return _blok_t[ad]


## Benzetimdeki noktanin bu limandaki gercek yeri.
func yer(v: Vector3) -> Vector3:
	return _blok_t[blok(v.x, v.z)] * v if tasinmis else v


## [x0, z0, x1, z1] dikdortgeninin gercek yeri; bloklar 90 derecenin katlariyla doner.
func yer_alan(r: Array, ad: String) -> Array:
	var a: Vector3 = _blok_t[ad] * Vector3(r[0], 0, r[1])
	var b: Vector3 = _blok_t[ad] * Vector3(r[2], 0, r[3])
	return [minf(a.x, b.x), minf(a.z, b.z), maxf(a.x, b.x), maxf(a.z, b.z)]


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
