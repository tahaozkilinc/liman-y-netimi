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
var uretim: Dictionary


func _init() -> void:
	yukle()


func yukle() -> void:
	harita = json_oku("res://data/harita.json")
	denge = json_oku("res://data/denge.json")
	ekipman = json_oku("res://data/ekipman.json")
	gemiler = json_oku("res://data/gemiler.json")
	hava = json_oku("res://data/hava.json")
	uretim = json_oku("res://assets/harita_uretim.json")
	gorevler = json_oku("res://data/gorevler.json")["adimlar"]
	gelistirmeler = json_oku("res://data/gelistirmeler.json")["liste"]
	seviyeler = json_oku("res://data/seviyeler.json")
	piyasa = json_oku("res://data/piyasa.json")
	sozlesmeler = json_oku("res://data/sozlesmeler.json")
	konteyner = json_oku("res://data/konteyner.json")
	sivi = json_oku("res://data/sivi.json")
	demiryolu = json_oku("res://data/demiryolu.json")
	yukler = {}
	for y in json_oku("res://data/yukler.json")["yukler"]:
		y["renk_c"] = Color(y["renk"])
		y["renk2_c"] = Color(y["renk2"])
		yukler[y["id"]] = y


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
