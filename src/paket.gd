class_name Paket
extends Node
## Indirilen liman paketi. Paket yalniz model, doku ve veri tasir (kod tasimaz); boyutu ve sha256 ozeti
## uygulamanin icindeki data/limanlar.json ile birebir tutmazsa hic acilmaz. Indikten sonra internet gerekmez.

signal bitti(id: String, hata: String)

const KLASOR := "user://limanlar/"

static var _acik := {}          ## bu calismada baglanmis paketler

var id := ""
var _bilgi: Dictionary
var _istek: HTTPRequest


static func yol(b: Dictionary) -> String:
	return "%s%s-%s.pck" % [KLASOR, b["id"], str(b.get("sha256", "")).left(8)]


## Gelistirme ortaminda paket yerine proje klasoru kullanilabilir.
static func _yerel(b: Dictionary) -> bool:
	return OS.has_feature("editor") and FileAccess.file_exists("res://limanlar/%s/harita_uretim.json" % b["id"])


static func hazir(b: Dictionary) -> bool:
	if b["id"] == "ana" or _acik.has(b["id"]) or _yerel(b):
		return true
	return FileAccess.file_exists(yol(b)) and _boy(yol(b)) == int(b["boyut"])


static func _boy(y: String) -> int:
	var f := FileAccess.open(y, FileAccess.READ)
	return f.get_length() if f else -1


static func _dogru(y: String, b: Dictionary) -> bool:
	return _boy(y) == int(b["boyut"]) and str(b["sha256"]).length() == 64 and FileAccess.get_sha256(y) == b["sha256"]


static func yukle(b: Dictionary) -> bool:
	var ad: String = b["id"]
	if _acik.has(ad) or _yerel(b):
		return true
	if not _dogru(yol(b), b):
		sil(ad)
		return false
	if not ProjectSettings.load_resource_pack(yol(b), false):
		return false
	_acik[ad] = true
	return true


static func sil(ad: String) -> void:
	var d := DirAccess.open(KLASOR)
	if d:
		for f in d.get_files():
			if f.begins_with(ad + "-"):
				d.remove(f)


func indir(b: Dictionary, adres: String) -> void:
	_bilgi = b
	id = b["id"]
	DirAccess.make_dir_recursive_absolute(KLASOR)
	sil(id)
	_istek = HTTPRequest.new()
	_istek.use_threads = true
	_istek.download_file = yol(b) + ".tmp"
	_istek.download_chunk_size = 65536
	_istek.body_size_limit = int(b["boyut"]) + 1
	add_child(_istek)
	_istek.request_completed.connect(_geldi)
	if _istek.request(adres + id + ".pck") != OK:
		_son("LIMAN_HATA_BAG")


## 0-1 arasi ilerleme.
func oran() -> float:
	return clampf(_istek.get_downloaded_bytes() / maxf(1.0, float(_bilgi["boyut"])), 0.0, 1.0) if _istek else 0.0


func vazgec() -> void:
	if _istek:
		_istek.cancel_request()
	_son("")


func _geldi(sonuc: int, kod: int, _b: PackedStringArray, _g: PackedByteArray) -> void:
	var gec := yol(_bilgi) + ".tmp"
	if sonuc == HTTPRequest.RESULT_DOWNLOAD_FILE_CANT_OPEN or sonuc == HTTPRequest.RESULT_DOWNLOAD_FILE_WRITE_ERROR:
		_son("LIMAN_HATA_YER")
	elif sonuc != HTTPRequest.RESULT_SUCCESS or kod != 200:
		_son("LIMAN_HATA_BAG")
	elif not _dogru(gec, _bilgi) or DirAccess.rename_absolute(gec, yol(_bilgi)) != OK:
		_son("LIMAN_HATA_BOZUK")
	else:
		bitti.emit(id, "")
		queue_free()


func _son(hata: String) -> void:
	sil(id)
	bitti.emit(id, hata)
	queue_free()
