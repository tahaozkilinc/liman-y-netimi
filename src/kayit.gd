class_name Kayit
extends RefCounted
## Otomatik ve yedekli kayit. Dosya: 4 bayt imza + 32 bayt sha256 + var_to_bytes icerigi.
## Once gecici dosyaya yazilir, geri okunup dogrulanir, sonra yer degistirir; yarim kalan yazma kaydi bozamaz.

const SURUM := 1
const IMZA := "LMN1"
const YEDEK_ARALIGI_SN := 300.0

static var kok := "user://"            ## testler degistirebilir
static var liman := "ana"             ## her limanin kaydi ayridir; ana limaninki eski adini korur
static var _yedek_an := -INF


static func _yol(ad: String) -> String:
	return kok + (ad if liman == "ana" else liman + "_" + ad)


static func adlar() -> Array:
	return [_yol("kayit.dat"), _yol("kayit_yedek1.dat"), _yol("kayit_yedek2.dat")]


## geri: oyuna henuz islenmemis sure (sn); sonraki aciliste hesaplanir.
static func yaz(sim: LimanSim, geri := 0.0) -> bool:
	var ic := var_to_bytes({"surum": SURUM, "sifir": true, "an": Time.get_unix_time_from_system() - geri, "sim": sim.kaydet()})
	var gec := _yol("kayit.tmp")
	var f := FileAccess.open(gec, FileAccess.WRITE)
	if f == null:
		return false
	f.store_buffer(IMZA.to_ascii_buffer())
	f.store_buffer(_ozet(ic))
	f.store_buffer(ic)
	var tamam := f.get_error() == OK
	f.close()
	if not tamam or _coz(gec).is_empty():
		return false
	var a := adlar()
	# yedekler 5 dakikada bir doner; hep son birkac saniyenin kopyasi olmasinlar
	var simdi := Time.get_ticks_msec() / 1000.0
	if FileAccess.file_exists(a[0]):
		if simdi - _yedek_an >= YEDEK_ARALIGI_SN or not FileAccess.file_exists(a[1]):
			_yedek_an = simdi
			if FileAccess.file_exists(a[1]):
				DirAccess.rename_absolute(a[1], a[2])
			DirAccess.rename_absolute(a[0], a[1])
	return DirAccess.rename_absolute(gec, a[0]) == OK


## {"sim", "an", "yedekten"} ya da kayit yoksa bos sozluk. Bozuk dosyalar .bozuk adiyla saklanir.
static func oku() -> Dictionary:
	var bozuk := false
	for y in adlar():
		if not FileAccess.file_exists(y):
			continue
		var d := _coz(y)
		if not d.is_empty():
			return {"sim": d["sim"], "an": d["an"], "yedekten": bozuk}
		bozuk = true
		DirAccess.rename_absolute(y, y + ".bozuk")
	return {"yedekten": true} if bozuk else {}


static func var_mi() -> bool:
	return adlar().any(func(y: String) -> bool: return FileAccess.file_exists(y))


## Baska bir limanin son kaydi (limanlar sayfasi icin); yoksa bos.
static func bak(id: String) -> Dictionary:
	var eski := liman
	liman = id
	var d := {}
	for y in adlar():
		if d.is_empty() and FileAccess.file_exists(y):
			d = _coz(y)
	liman = eski
	return d.get("sim", {})


## Ilk limandaki seviyeyle acilan limanlar. Bir kez acilan ya da kaydi olan liman bir daha kilitlenmez.
static func liman_acik(b: Dictionary) -> bool:
	if not b.has("kilit") or b["id"] in ortak_oku("limanlar").get("acik", []) or not bak(b["id"]).is_empty():
		return true
	return int(bak("ana").get("liman_seviyesi", 0)) >= int(b["kilit"]) or bonus_oku().values().any(func(x: Variant) -> bool: return int(x) > 0)


static func liman_ac(id: String) -> void:
	var a: Array = ortak_oku("limanlar").get("acik", [])
	if not id in a:
		ortak_yaz("limanlar", {"acik": a + [id]})


## Eskiden diger limanlar yuksek seviyeyle hazir geliyordu; artik hepsi sifirdan baslar.
## O kayitlar silinmez, .hazir adiyla kenara konur; liman acik kalir.
static func hazir_limanlari_kaldir(limanlar: Array) -> void:
	var eski := liman
	for b in limanlar:
		liman = b["id"]
		if liman == "ana":
			continue
		var hazir := adlar().filter(func(y: String) -> bool: return FileAccess.file_exists(y) and not _coz(y).has("sifir"))
		if not hazir.is_empty():
			liman_ac(liman)
			for y in hazir:
				DirAccess.rename_absolute(y, y + ".hazir")
	liman = eski


static func sil() -> void:
	for y in adlar() + [_yol("kayit.tmp")]:
		if FileAccess.file_exists(y):
			DirAccess.remove_absolute(y)
	_yedek_an = -INF


## Devredilen limanlardan kalan bonus; butun limanlarda gecerlidir, yeni oyunda silinmez.
static func bonus_oku() -> Dictionary:
	return ortak_oku("bonus")


static func bonus_yaz(b: Dictionary) -> bool:
	return ortak_yaz("bonus", b)


## Limanlar arasi ortak kucuk kayit (bonus, dukkan); bir yedegi vardir.
static func ortak_oku(dosya: String) -> Dictionary:
	for ad in [dosya + ".dat", dosya + "_yedek.dat"]:
		if FileAccess.file_exists(kok + ad):
			var d := _coz(kok + ad)
			if not d.is_empty():
				return d["sim"]
	return {}


static func ortak_yaz(dosya: String, b: Dictionary) -> bool:
	var ic := var_to_bytes({"surum": SURUM, "sim": b})
	var gec := kok + dosya + ".tmp"
	for ad in [dosya + "_yedek.dat", dosya + ".dat"]:
		var f := FileAccess.open(gec, FileAccess.WRITE)
		if f == null:
			return false
		f.store_buffer(IMZA.to_ascii_buffer())
		f.store_buffer(_ozet(ic))
		f.store_buffer(ic)
		f.close()
		if _coz(gec).is_empty() or DirAccess.rename_absolute(gec, kok + ad) != OK:
			return false
	return true


static func _ozet(b: PackedByteArray) -> PackedByteArray:
	var h := HashingContext.new()
	h.start(HashingContext.HASH_SHA256)
	h.update(b)
	return h.finish()


static func _coz(y: String) -> Dictionary:
	var b := FileAccess.get_file_as_bytes(y)
	if b.size() < 40 or b.slice(0, 4) != IMZA.to_ascii_buffer():
		return {}
	var ic := b.slice(36)
	if _ozet(ic) != b.slice(4, 36):
		return {}
	var d: Variant = bytes_to_var(ic)
	if not d is Dictionary or not d.has("sim") or int(d.get("surum", 0)) > SURUM:
		return {}
	return d
