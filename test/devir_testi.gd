extends SceneTree
## Limani devretme: bonus yazilir, liman sifirlanir, bonus yeni limanda gecerli olur, bozuk bonus dosyasi yedekten okunur.
## godot --headless --path . -s test/devir_testi.gd

var hata := 0


func _initialize() -> void:
	_calis.call_deferred()


func _bak(ad: String, x: bool) -> void:
	print("  %s: %s" % [ad, "tamam" if x else "HATA"])
	hata += 0 if x else 1


func _bekle(n: int) -> void:
	for i in n:
		await process_frame


func _calis() -> void:
	var K: GDScript = load("res://src/kayit.gd")
	DirAccess.make_dir_recursive_absolute("user://devir")
	K.kok = "user://devir/"
	for f in DirAccess.get_files_at("user://devir"):
		DirAccess.remove_absolute("user://devir/" + f)
	change_scene_to_file("res://src/ana.tscn")
	await _bekle(5)
	var ana: Node = current_scene
	ana.sim.liman_seviyesi = 40
	_bak("seviye yetmeden devir yok", ana.sim.devir_puani() == 0)
	ana._devret("gelir")
	_bak("erken istek yok sayilir", K.bonus_oku().is_empty())
	ana.sim.liman_seviyesi = 49
	ana.sim.gl.seviye["derin"] = 1
	ana.sim._uygula()
	ana.sim.para = 9.0e8
	K.yaz(ana.sim)
	var p: int = ana.sim.devir_puani()
	_bak("puan var (%d)" % p, p > 0)
	ana._devret("gelir")
	await _bekle(6)
	ana = current_scene
	_bak("bonus yazildi", int(K.bonus_oku().get("gelir", 0)) == p)
	_bak("liman sifirlandi", ana.sim.liman_seviyesi == 1 and ana.sim.para < 200000.0)
	_bak("baslangic parasi bonuslu", ana.sim.para >= 60000.0)
	_bak("bonus gecerli", ana.sim.gelir_carpani() > 1.0 + 0.1 * p)
	_bak("liman secimi acik", ana.arayuz.limanlar.visible)
	var f := FileAccess.open("user://devir/bonus.dat", FileAccess.WRITE)
	f.store_string("bozuk")
	f.close()
	_bak("bozuk dosyada yedek", int(K.bonus_oku().get("gelir", 0)) == p)
	print("devir: ", "TAMAM" if hata == 0 else "HATA %d" % hata)
	quit(1 if hata else 0)
