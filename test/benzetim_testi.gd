extends SceneTree
## Ekransiz testler. godot --headless --path . -s test/benzetim_testi.gd   (ortam: BOLUM=surec|kayit|dosya, TOHUM)

var hata := 0
var veri


func bek(k: bool, m: String) -> void:
	if not k:
		hata += 1
		print("HATA: ", m)


func _init() -> void:
	veri = load("res://src/veri.gd").new()
	var b := OS.get_environment("BOLUM")
	if b in ["", "surec"]:
		surec()
	if b in ["", "kayit"]:
		kayit()
	if b in ["", "dosya"]:
		dosya()
	if b in ["", "yeni"]:
		yeni()
	print("%s: %s" % [b if b != "" else "hepsi", "TAMAM" if hata == 0 else "%d HATA" % hata])
	veri.free()
	quit(1 if hata else 0)


func buyuk(tohum: int, cift := true) -> LimanSim:
	var s := LimanSim.new(veri, tohum)
	s.liman_seviyesi = 12
	s.xp = veri.seviyeler["xp"][11]
	for q in [["rihtim2", 1], ["silo", 2], ["dolum", 1], ["vinc1", 4], ["kamyon1", 4], ["bant", 3], ["mudur", 2], ["vinc2", 1]]:
		s.gl.seviye[q[0]] = q[1]
	s.gl.seviye["vinc1b"] = 1 if cift else 0
	s._uygula()
	return s


## Uzun calisma: kutle korunur, gemiler biter, kamyonlar ust uste binmez, kasa eksiye dusmez.
func surec() -> void:
	for tohum in ([int(OS.get_environment("TOHUM"))] if OS.get_environment("TOHUM") != "" else [1, 7]):
		for b in 2:
			var s := buyuk(tohum) if b else LimanSim.new(veri, tohum)
			s.yagmurda_devam = tohum == 7
			var rih := [0, 0]
			var cift_is := 0
			for i in int(2400 * 15):
				s.ilerlet(1.0 / 15.0)
				if i % 30 == 0:
					var g := s.bekleyen_gemi()
					if g and g.rihtim < 0:
						s.rihtim_ver(g, 0 if b == 0 else s.onerilen_rihtim(g))
					if i % 3000 == 0:
						s.tut("misir", i % 6000 == 0)
					if s.sozlesme.aktif.is_empty() and not s.sozlesme.teklifler.is_empty():
						s.sozlesme_imzala(s.rng.randi() % 3)
					for n in 2:
						if s.rihtimdaki_gemi(n):
							rih[n] += 1
					for h in s.hatlar:
						for j in range(1, h.kamyonlar.size()):
							bek(h.kamyonlar[j - 1].s - h.kamyonlar[j].s > 11.0, "kamyonlar cakisti hat %d" % h.no)
					var vl := s.iskeleler[0].vincler
					if vl.size() > 1 and i > 3000:
						bek(vl[0].z - vl[1].z > 24.0, "vincler cakisti %f" % (vl[0].z - vl[1].z))
						if vl[1].kepce > 0.0:
							cift_is += 1
					bek(s.para >= 0.0, "kasa eksi")
					bek(absf(s.kutle_hatasi()) < 0.05, "kutle hatasi %f" % s.kutle_hatasi())
					if hata > 5:
						return
			bek(s.biten_gemi >= (6 if b else 4), "az gemi: %d" % s.biten_gemi)
			print("tohum %d %s: gemi %d, ton %.0f, para %.0f, seviye %d, rihtim doluluk %s, 2. vinc %d" % [tohum, "gelismis" if b else "bas", s.biten_gemi, s.toplam_ton, s.para, s.liman_seviyesi, rih, cift_is])


## Kaydedip acinca oyun birebir ayni surmeli.
func kayit() -> void:
	for tohum in [3, 11, 19]:
		var a := buyuk(tohum)
		for i in int((300 + tohum * 23) * 15):
			a.ilerlet(1.0 / 15.0)
		a.sozlesme_imzala(1)
		a.para += 1.0e6
		a.liman_seviyesi = 14
		a.xp = veri.seviyeler["xp"][13]
		bek(a.gelistir("silo"), "silo alinamadi")
		a.ilerlet(5.0)
		var d: Dictionary = bytes_to_var(var_to_bytes(a.kaydet()))
		var b := LimanSim.new(veri, 999)
		b.yukle(d)
		bek(absf(b.kutle_hatasi()) < 0.05, "acilista kutle hatasi")
		for i in int(400 * 15):
			a.ilerlet(1.0 / 15.0)
			b.ilerlet(1.0 / 15.0)
		bek(is_equal_approx(a.para, b.para), "para farkli: %f %f" % [a.para, b.para])
		bek(is_equal_approx(a.toplam_ton, b.toplam_ton), "ton farkli")
		bek(a.silolar.size() == b.silolar.size() and a.silolar.size() == 5, "silo sayisi %d %d" % [a.silolar.size(), b.silolar.size()])
		bek(a.gemiler.size() == b.gemiler.size() and a.biten_gemi == b.biten_gemi, "gemi farkli")
		bek(a.liman_seviyesi == b.liman_seviyesi and is_equal_approx(a.xp, b.xp), "xp farkli")
		print("tohum %d: para %.0f = %.0f" % [tohum, a.para, b.para])


func boz(y: String) -> void:
	var b := FileAccess.get_file_as_bytes(y)
	b[b.size() / 2] = b[b.size() / 2] ^ 0xFF
	var f := FileAccess.open(y, FileAccess.WRITE)
	f.store_buffer(b)
	f.close()


func dosya() -> void:
	DirAccess.make_dir_recursive_absolute("user://deneme")
	Kayit.kok = "user://deneme/"
	Kayit.sil()
	bek(Kayit.oku().is_empty(), "bos kayit bos donmeli")
	var s := LimanSim.new(veri, 5)
	for i in 4:
		s.para = 1000.0 + i
		bek(Kayit.yaz(s), "yazilamadi")
		if i == 1:
			Kayit._yedek_an = -INF
	var a := Kayit.adlar()
	for y in a:
		bek(FileAccess.file_exists(y), "yok: " + y)
	print("kayit boyu: ", FileAccess.get_file_as_bytes(a[0]).size(), " bayt")
	var k := Kayit.oku()
	bek(k["sim"]["para"] == 1003.0 and not k["yedekten"], "son kayit okunmali")
	boz(a[0])
	k = Kayit.oku()
	bek(k.get("yedekten", false) and k.has("sim") and k["sim"]["para"] < 1003.0, "bozukta yedek acilmali")
	bek(FileAccess.file_exists(a[0] + ".bozuk"), "bozuk dosya saklanmali")
	bek(Kayit.yaz(s), "yedekten sonra yazma")
	# yarim yazilmis dosya
	var f := FileAccess.open(a[0], FileAccess.WRITE)
	f.store_buffer("LMN1".to_ascii_buffer())
	f.close()
	bek(Kayit.oku().has("sim"), "yarim dosyada yedek acilmali")
	for y in a:
		if FileAccess.file_exists(y):
			boz(y)
	k = Kayit.oku()
	bek(k.get("yedekten", false) and not k.has("sim"), "hepsi bozukken bastan baslamali")
	# cevrimdisi gelir
	bek(s.cevrimdisi(120.0).is_empty(), "2 dk icin gelir olmamali")
	bek(s.cevrimdisi(-5000.0).is_empty(), "saat geri alininca gelir olmamali")
	var t8: float = s.cevrimdisi(8.0 * 3600.0)["tutar"]
	bek(is_equal_approx(s.cevrimdisi(40.0 * 3600.0)["tutar"], t8) and t8 > 0.0, "8 saat siniri")
	for q in DirAccess.get_files_at("user://deneme"):
		DirAccess.remove_absolute("user://deneme/" + q)


## Sabir, itibar, satis kaydi, kapaliyken ilerleme ve eski kayit.
func yeni() -> void:
	# rihtim verilmeyen gemi uyarir, kizar, yukuyle gider; kutle ve itibar tutar
	var s := LimanSim.new(veri, 4)
	var olan := {}
	s.bildirim.connect(func(a: String, _g: Array, _t: String) -> void: olan[a] = int(olan.get(a, 0)) + 1)
	var satis := []
	s.satildi.connect(func(q: Dictionary) -> void: satis.append(q))
	for i in int(1500 * 15):
		s.ilerlet(1.0 / 15.0)
		var g := s.bekleyen_gemi()
		if g and g.rihtim < 0 and g.no <= 2:
			s.rihtim_ver(g, 0)
	bek(s.kacan_gemi >= 2, "gemi kacmali: %d" % s.kacan_gemi)
	bek(olan.get("BILDIRIM_SABIR_1", 0) >= 2 and olan.get("BILDIRIM_SABIR_2", 0) >= 2, "sabir uyarilari %s" % olan)
	bek(absf(s.kutle_hatasi()) < 0.05, "kacan gemide kutle %f" % s.kutle_hatasi())
	bek(s.itibar < 60.0, "itibar dusmeli")
	# satis kaydi: tutar = ton x fiyat x kalite; defterle ayni toplam
	var t := 0.0
	for q in satis:
		bek(absf(q["tutar"] - q["ton"] * q["fiyat"] * q["kalite"]) <= 0.5, "satis tutari")
		t += q["tutar"]
	var d := 0.0
	for g in s.gunler:
		d += g["kalem"].get("satis", 0.0)
		var y := 0.0
		for k in g["satis"]:
			y += g["satis"][k]["tutar"]
		bek(absf(y - g["kalem"].get("satis", 0.0)) < 1.0, "gunluk satis dokumu")
	bek(absf(t - d - s.defter.get("satis", 0.0)) < 1.0, "satis toplami %f %f" % [t, d])
	print("kacan %d, itibar %.0f, satis %d" % [s.kacan_gemi, s.itibar, satis.size()])
	# sozlesme gemisi kacarsa sozlesme yine kapanir
	s = LimanSim.new(veri, 8)
	s.liman_seviyesi = 3
	s.xp = veri.seviyeler["xp"][2]
	s._gemi_no = 5
	s.ilerlet(1.0)
	bek(s.sozlesme_imzala(0), "imza")
	for i in int(4000 * 15):
		s.ilerlet(1.0 / 15.0)
		if s.sozlesme.aktif.is_empty():
			break
	bek(s.sozlesme.aktif.is_empty() and s.kacan_gemi >= 2, "kacan gemilerle sozlesme bitmeli")
	# kapaliyken ilerleme: kopya ile gercek ayni; demirdeki gemi sabirsizlanmaz; insaat surer
	s = buyuk(6)
	s.mudur_acik = false
	for i in int(200 * 15):
		s.ilerlet(1.0 / 15.0)
	s.para = 5.0e6
	s.liman_seviyesi = 17
	bek(s.gelistir("silo"), "silo")
	var b := LimanSim.new(veri, 1)
	b.yukle(bytes_to_var(var_to_bytes(s.kaydet())))
	var z := Time.get_ticks_msec()
	s.uzakta_ilerle(100.0)
	print("100 sn uzakta: %d ms" % (Time.get_ticks_msec() - z))
	b.uzakta = true
	b.ilerlet(100.0)
	bek(is_equal_approx(s.para, b.para) and is_equal_approx(s.toplam_ton, b.toplam_ton), "kopya farkli")
	bek(s.gl.insaat.is_empty() and s.silolar.size() == 5, "insaat bitmeli")
	var kac := s.kacan_gemi
	var r := s.uzakta_ilerle(9.0 * 3600.0)
	bek(s.kacan_gemi == kac and r["tutar"] > 0.0 and r["sn"] == 8.0 * 3600.0, "uzakta %s" % r)
	# eski kayit: yeni alanlar yok, bant boyu farkli
	var e := buyuk(9, false)
	e.ilerlet(300.0)
	var k := e.kaydet()
	for a in ["itibar", "kacan_gemi", "satislar", "satis_gun", "gemi_gun"]:
		k.erase(a)
	for g in k["gemiler"]:
		for a in ["sabir", "sabir_ilk", "uyari", "kacti"]:
			g.erase(a)
	for i in k["iskeleler"]:
		i.erase("v2")
	k["gelistirme"]["seviye"].erase("vinc1b")
	k["bant"] = k["bant"].slice(0, 80)
	k["bant_islak"] = k["bant_islak"].slice(0, 80)
	k = bytes_to_var(var_to_bytes(k))
	var f := LimanSim.new(veri, 2)
	f.yukle(k)
	bek(f.itibar == float(veri.denge["itibar"]["ilk"]), "itibar baslangici %.1f" % f.itibar)
	f.para = 1.0e6
	f.liman_seviyesi = 17
	bek(f.gelistir("vinc1b"), "2. vinc")
	for i in int(600 * 15):
		f.ilerlet(1.0 / 15.0)
	bek(f.iskeleler[0].vincler.size() == 2 and f.iskeleler[0].vincler[1].tasinan > 100.0, "2. vinc calismali")
