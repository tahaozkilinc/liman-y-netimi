extends SceneTree
## Magaza ve odullu reklam denetimi: telefon tarafinin dosyalari taklit edilir.
## godot --headless --path . -s test/dukkan_testi.gd

const KOK := "user://dukkan_denemesi/"
var hata := 0
var D: GDScript
var K: GDScript
var veri: Node
var odul := []
var urun := []
var hatalar := []
var kayit_calisir := true


func bak(ad: String, k: bool) -> void:
	print("  %s %s" % ["tamam" if k else "HATA ", ad])
	hata += 0 if k else 1


func istekler() -> Array:
	var l := []
	var d := DirAccess.open(KOK)
	for f in d.get_files():
		if f.begins_with("dukkan_istek_"):
			l.append(JSON.parse_string(FileAccess.get_file_as_string(KOK + f)))
			d.remove(f)
	l.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["no"] < b["no"])
	return l


func yaz(d: Dictionary) -> void:
	var f := FileAccess.open(KOK + "dukkan_durum.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(d))


func magaza(ek := {}) -> Dictionary:
	var d := {"magaza": "hazir", "fiyat": {}, "surec": "", "hata": [], "islemler": [], "reklam": "hazir", "sonuc": [], "gizlilik": false}
	for u in veri.dukkan["urunler"]:
		d["fiyat"][u["kod"]] = "49,99 TL"
	d.merge(ek, true)
	return d


func ac(s: LimanSim) -> Node:
	var m: Node = D.new()
	m.kur(s, func() -> bool: return kayit_calisir and K.yaz(s))
	m.odul_verildi.connect(func(t: String, x: float) -> void: odul.append([t, x]))
	m.urun_verildi.connect(func(i: String, x: float) -> void: urun.append([i, x]))
	m.olmadi.connect(func(n: String) -> void: hatalar.append(n))
	return m


func _process(_dt: float) -> bool:
	veri = root.get_node("Veri")
	D = load("res://src/dukkan.gd")
	K = load("res://src/kayit.gd")
	DirAccess.make_dir_recursive_absolute(KOK)
	for f in DirAccess.get_files_at(KOK):
		DirAccess.remove_absolute(KOK + f)
	K.kok = KOK
	D.kok = KOK
	var s := LimanSim.new(veri, 1)
	bak("baska platformda kapali", not D.destek())
	D.zorla = true
	s.ilerlet(60.0)
	var m := ac(s)
	var l := istekler()
	bak("acilista urun sorar", l.size() == 1 and l[0]["ne"] == "basla" and l[0]["kodlar"].size() == 4)
	m.guncelle(1.0)
	bak("dusuk seviyede reklam kitapligi baslamaz", istekler().is_empty())
	s.liman_seviyesi = 6
	m.guncelle(1.0)
	l = istekler()
	bak("seviye gelince reklam hazirlanir", l.size() == 1 and l[0]["ne"] == "reklam_hazirla")
	bak("internet yokken dugme yok", not m.odul_var("sponsor") and m.fiyat(m.urun("kasa1")) == "")
	m.al("kasa1")
	bak("fiyat gelmeden satin alinamaz", istekler().is_empty())
	yaz(magaza())
	m.guncelle(1.0)
	bak("reklam hazir: dugme var", m.odul_var("sponsor") and not m.odul_var("usta") and not m.odul_var("kapali"))

	print("odullu reklam")
	var p0 := s.para
	var ort := s.ortalama_dk()
	var x: float = m.odul_degeri("sponsor")
	m.odul_iste("sponsor")
	l = istekler()
	bak("reklam istenir, oyun durur", l.size() == 1 and l[0]["ne"] == "reklam_goster" and m.gosteriliyor and s.para == p0)
	m.odul_iste("sponsor")
	bak("ikinci istek gitmez", istekler().is_empty())
	yaz(magaza({"reklam": "gosteriliyor"}))
	for i in 40:
		m.guncelle(1.0)
	bak("uzun reklamda bekler", m.gosteriliyor)
	yaz(magaza({"sonuc": [l[0]["no"], "vazgecti"]}))
	m.guncelle(1.0)
	bak("vazgecince odul yok, hak durur", not m.gosteriliyor and s.para == p0 and m.kalan("sponsor") == 4 and hatalar == ["reklam_vazgecti"])
	for i in 4:
		m.odul_iste("sponsor")
		l = istekler()
		yaz(magaza({"sonuc": [l[0]["no"], "odul"]}))
		m.guncelle(1.0)
		m.guncelle(1.0)
	bak("dort odul tam yatti", absf(s.para - p0 - x * 4.0) < 1.0 and odul.size() == 4)
	bak("gunluk sinir", m.kalan("sponsor") == 0 and not m.odul_var("sponsor"))
	bak("kazanc ortalamasi degismedi", absf(s.ortalama_dk() - ort) < 0.01)
	m.kapali_tutar = 1000.0
	var p1 := s.para
	m.odul_iste("kapali")
	l = istekler()
	m.kapali_tutar = 9999.0
	yaz(magaza({"sonuc": [l[0]["no"], "odul"]}))
	m.guncelle(1.0)
	bak("kapaliyken eki dugmedeki tutar kadar, bir kez", absf(s.para - p1 - 500.0) < 0.5 and not m.odul_var("kapali"))
	s.para += 1.0e6
	s.gelistir("silo")
	s.ekip.zeka["satis"] = 1
	var insaat := s.gl.insaat.size()
	if insaat > 0:
		m.odul_iste("usta")
		l = istekler()
		yaz(magaza({"sonuc": [l[0]["no"], "odul"]}))
		m.guncelle(1.0)
	bak("usta ekip insaati bitirir (%d insaat)" % insaat, insaat > 0 and s.gl.insaat.is_empty())
	m.kapali_tutar = 1000.0
	m.odul_iste("kapali")
	for i in 12:
		m.guncelle(1.0)
	bak("reklam acilmazsa oyun takilmaz", not m.gosteriliyor and hatalar.back() == "reklam_hata")
	istekler()

	print("satin alma")
	p0 = s.para
	x = m.tutar(m.urun("kasa1"))
	m.al("kasa1")
	l = istekler()
	bak("istek gider", l.size() == 1 and l[0]["ne"] == "al" and l[0]["kod"] == m.urun("kasa1")["kod"] and m.mesgul())
	m.al("kasa2")
	bak("islem surerken ikincisi baslamaz", istekler().is_empty())
	var is1 := {"id": "T1", "kod": m.urun("kasa1")["kod"]}
	kayit_calisir = false
	yaz(magaza({"islemler": [is1]}))
	m.guncelle(1.0)
	bak("kayit yazilamazsa onaylanmaz", istekler().is_empty())
	# uygulama kapanip acilir: eski kayit yuklenir, islem yeniden gelir
	kayit_calisir = true
	K.yaz(s)
	var s2 := LimanSim.new(veri, 1)
	s2.yukle(K.oku()["sim"])
	m.free()
	m = ac(s2)
	istekler()
	p1 = s2.para
	yaz(magaza({"islemler": [is1]}))
	m.guncelle(1.0)
	l = istekler()
	bak("para bir kez yatar, sonra onaylanir", s2.para == p1 and absf(p1 - p0 - x) < 1.0 and l.back()["ne"] == "onay" and l.back()["idler"] == ["T1"])
	m.free()
	m = ac(s2)
	istekler()
	x = m.tutar(m.urun("kasa3"))
	yaz(magaza({"islemler": [is1, {"id": "T2", "kod": m.urun("kasa3")["kod"]}, {"id": "T9", "kod": "bilinmeyen"}]}))
	m.guncelle(1.0)
	l = istekler()
	bak("eski islem yeniden para vermez, yenisi verir", absf(s2.para - p1 - x) < 1.0 and l.back()["idler"] == ["T1", "T2"])
	# baska limana gecilse de ayni islem iki kez islenmez
	var s3 := LimanSim.new(veri, 2)
	m.free()
	m = ac(s3)
	istekler()
	p1 = s3.para
	yaz(magaza({"islemler": [is1]}))
	m.guncelle(1.0)
	bak("baska limanda da bir kez", s3.para == p1 and istekler()[0]["idler"] == ["T1"])
	yaz(magaza({"islemler": [{"id": "R1", "kod": m.urun("reklamsiz")["kod"]}]}))
	m.guncelle(1.0)
	bak("reklamsiz paket", m.reklamsiz() and istekler()[0]["idler"] == ["R1"])
	K.sil()
	m.free()
	m = ac(LimanSim.new(veri, 3))
	m.sim.ilerlet(1.0)
	m.sim.liman_seviyesi = 6
	istekler()
	bak("yeni oyunda paket durur", m.reklamsiz())
	m.guncelle(1.0)
	bak("reklamsizda reklam kitapligi hic baslamaz", istekler().is_empty())
	m._k["say"] = {}
	p1 = m.sim.para
	m.odul_iste("sponsor")
	bak("reklamsizda odul internetsiz hemen gelir", m.sim.para > p1 and istekler().is_empty())
	var f := FileAccess.open(KOK + "dukkan.dat", FileAccess.WRITE)
	f.store_string("bozuk")
	f.close()
	m.free()
	m = ac(LimanSim.new(veri, 3))
	bak("bozuk dosyada yedekten okunur", m.reklamsiz())
	m.free()
	for q in DirAccess.get_files_at(KOK):
		DirAccess.remove_absolute(KOK + q)
	print("dukkan: ", "TAMAM" if hata == 0 else "%d HATA" % hata)
	quit(hata)
	return true
