extends SceneTree
## Liman kilitleri: seviye yetmeden kapali, yetince acik; acilan ya da kaydi olan liman kilitlenmez.
## Calistirma: godot --headless --path . -s test/kilit_testi.gd

var hata := 0


func _bek(x: bool, m: String) -> void:
	if not x:
		print("HATA: ", m)
		hata += 1


func _process(_dt: float) -> bool:
	var v: Node = root.get_node("Veri")
	Kayit.kok = "user://kilit_testi/"
	DirAccess.make_dir_recursive_absolute(Kayit.kok)
	var temizle := func() -> void:
		for f in DirAccess.get_files_at(Kayit.kok):
			DirAccess.remove_absolute(Kayit.kok + f)
	var kaydet := func(liman: String, sv: int) -> void:
		var s := LimanSim.new(v, 1)
		s.liman_seviyesi = sv
		Kayit.liman = liman
		Kayit.yaz(s)
		Kayit.liman = "ana"
	var acik := func() -> Array:
		return v.limanlar.filter(func(b: Dictionary) -> bool: return Kayit.liman_acik(b)).map(func(b: Dictionary) -> String: return b["id"])
	temizle.call()
	_bek(acik.call() == ["ana"], "bos oyunda yalniz ilk liman acik: %s" % [acik.call()])
	var beklenen := {11: 1, 12: 2, 19: 2, 20: 3, 27: 3, 28: 4}
	for sv: int in beklenen:
		kaydet.call("ana", sv)
		_bek(acik.call().size() == beklenen[sv], "seviye %d: %s" % [sv, acik.call()])
	# yeni oyuna baslayinca acilmis liman acik kalir
	Kayit.liman_ac("mercan")
	kaydet.call("ana", 1)
	_bek("mercan" in acik.call() and not "fiyort" in acik.call(), "acilan liman kilitlendi: %s" % [acik.call()])
	# eski surumde baslanmis liman kilitlenmez
	kaydet.call("fiyort", 17)
	_bek("fiyort" in acik.call(), "kayitli liman kilitlendi")
	temizle.call()
	print("kilit: ", "TAMAM" if hata == 0 else "%d HATA" % hata)
	return true
