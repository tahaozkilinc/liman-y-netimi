extends SceneTree
## Indirme denemesi: gercek uygulama paketiyle (limanlar olmadan) sunucudan indirir, dogrular, limani acar.
## godot --headless --main-pack cikti/oyun.pck -s <tam yol>/test/paket_testi.gd   (ADRES: sunucu)

var _hata := 0


func _initialize() -> void:
	_calis.call_deferred()


func _bak(ad: String, k: bool) -> void:
	print("  ", "tamam " if k else "HATA  ", ad)
	_hata += 0 if k else 1


func _indir(veri: Node, b: Dictionary, adres: String) -> String:
	var p: Node = load("res://src/paket.gd").new()
	root.add_child(p)
	var son := ["?"]
	p.bitti.connect(func(_i: String, h: String) -> void: son[0] = h)
	p.indir(b, adres)
	while son[0] == "?":
		await process_frame
	return son[0]


func _calis() -> void:
	var veri: Node = root.get_node("Veri")
	var P: Script = load("res://src/paket.gd")
	var adres := OS.get_environment("ADRES")
	for b in veri.limanlar.slice(1):
		var id: String = b["id"]
		P.sil(id)
		_bak(id + " inmeden once acilmiyor", not P.hazir(b) and not veri.liman_sec(id) and veri.liman == "ana")
		_bak(id + " baglanti yoksa hata", await _indir(veri, b, "http://127.0.0.1:9/") == "LIMAN_HATA_BAG")
		var c: Dictionary = b.duplicate()
		c["sha256"] = "0".repeat(64)
		_bak(id + " bozuk dosya reddediliyor", await _indir(veri, c, adres) == "LIMAN_HATA_BOZUK" and not P.hazir(c))
		_bak(id + " iniyor", await _indir(veri, b, adres) == "" and P.hazir(b))
		_bak(id + " aciliyor", veri.liman_sec(id) and veri.liman == id)
		for ad in ["zemin", "sehir_guney", "sehir_guney2", "sehir_bati", "tepeler", "tepe_agaclari", "kiyi", "dalgakiran", "bolge_dokme", "bolge_idare", "bolge_rihtim2", "bos_sivi", "ekler", "silolar"]:
			var y: String = veri.kaynak("res://assets/modeller/%s.glb" % ad)
			if not y.contains(id) or load(y) == null:
				_bak(id + " model " + ad, false)
		for ad in ["mini", "mini_dolu", "zemin_golge", "kiyi"]:
			var y: String = veri.kaynak("res://assets/dokular/%s.png" % ad)
			if not y.contains(id) or load(y) == null:
				_bak(id + " doku " + ad, false)
		var ana: Node = load("res://src/ana.tscn").instantiate()
		ana.kayitli = false
		root.add_child(ana)
		for i in 60:
			await process_frame
		_bak(id + " oyun kuruldu, seviye %d, para %d" % [ana.sim.liman_seviyesi, ana.sim.para], ana.sim.liman_seviyesi == int(b["basla"]["seviye"]))
		ana.free()
	print("paket: ", "TAMAM" if _hata == 0 else "%d HATA" % _hata)
	quit(_hata)
