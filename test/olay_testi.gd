extends SceneTree
## Butun liman olaylari iki secimle de baslayip temiz bitmeli: duran bir sey kalmamali, metinler bes dilde olmali.
## godot --headless --path . -s test/olay_testi.gd   (ortam: TOHUM)

var hata := 0


func _init() -> void:
	var veri = load("res://src/veri.gd").new()
	var tohum := int(OS.get_environment("TOHUM")) if OS.get_environment("TOHUM") != "" else 1
	var s := LimanSim.new(veri, tohum)
	s.liman_seviyesi = 44
	for id in s.gl.tanim:
		s.gl.seviye[id] = s.gl.tanim[id]["seviyeler"].size() - 1
	s._uygula()
	s.para = 1.0e9
	var anahtar := {}
	for l in FileAccess.get_file_as_string("res://dil/metinler.csv").split("\n"):
		anahtar[l.get_slice(",", 0)] = true
	var gorulen := {}
	s.bildirim.connect(func(a: String, _x: Array, _t: String) -> void: gorulen[a] = true)
	var o := s.olaylar
	var bas := {}
	for t in o._d["turler"]:
		for e in ["OLAY_%s", "OLAY_%s_A", "OLAY_%s_S", "OLAY_%s_0", "OLAY_%s_1"]:
			bek(anahtar.has(e % t.to_upper()) or (t == "firsat" and e.ends_with("S")), "metin yok " + e % t.to_upper())
	for i in 15 * 400:
		_adim(s)
	for tur in ["ortalama"] + o._d["turler"].keys() + o._d["turler"].keys():
		if tur == "ortalama":
			continue
		var secim := int(bas.get(tur, 0))
		# kosulu saglanana kadar bekle
		var n := 0
		o._bekle = 1.0e9
		while (not o.aktif.is_empty() or not o._olur(tur, s)) and n < 15 * 1500:
			_adim(s)
			o._bekle = 1.0e9
			n += 1
		if n >= 15 * 1500:
			print("  %s: kosul olusmadi" % tur)
			bek(false, tur + " hic olusmadi")
			continue
		o.baslat(tur, s)
		bek(o.karar_bekliyor(), tur + " baslamadi")
		for i in 15 * 5:
			_adim(s)
		if not o.bozuk.is_empty():
			var yer: String = o.bozuk.keys()[0]
			if yer.begins_with("mak"):
				var m: Dictionary = s.konteyner.makine[int(yer.trim_prefix("mak"))]
				var once := [m["x"], m["z"], m["yaw"]]
				for i in 30:
					_adim(s)
				bek(once == [m["x"], m["z"], m["yaw"]], "bozuk makine yurudu")
			if yer.begins_with("cek"):
				for c in s.konteyner.cekiciler:
					if c["no"] == int(yer.trim_prefix("cek")):
						bek(c["v"] < 0.1, "bozuk cekici yuruyor")
		o.karar(secim, s)
		n = 0
		while not o.aktif.is_empty() and n < 15 * 200:
			_adim(s)
			o._bekle = 1.0e9
			n += 1
		bek(o.aktif.is_empty(), tur + " bitmedi")
		bek(o.bozuk.is_empty() and not o.sis and not o.firtina and o.tempo == 1.0, tur + " iz birakti")
		bas[tur] = secim + 1
		var s2 := LimanSim.new(veri, 9)
		s2.yukle(bytes_to_var(var_to_bytes(s.kaydet())))
	for a in gorulen:
		bek(anahtar.has(a), "bildirim metni yok " + a)
	bek(absf(s.kutle_hatasi()) < 0.6, "kutle hatasi %f" % s.kutle_hatasi())
	print("olaylar: %s, bildirim turu %d, %s" % [bas, gorulen.size(), "TAMAM" if hata == 0 else "%d HATA" % hata])
	veri.free()
	quit(mini(hata, 1))


func _adim(s: LimanSim) -> void:
	s.ilerlet(1.0 / 15.0)
	var g := s.bekleyen_gemi()
	if g and g.rihtim < 0:
		s.rihtim_ver(g, s.onerilen_rihtim(g))
	if not s.ihracat.siparis.is_empty() and s.ihracat.siparis["asama"] == "teklif":
		s.ihracat.kabul(s)


func bek(d: bool, m: String) -> void:
	if not d:
		hata += 1
		printerr("HATA: ", m)
