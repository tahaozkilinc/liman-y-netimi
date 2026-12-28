extends SceneTree
## Hikaye, yem fabrikasi ve yolcu terminali: metinler tam mi, butun bolumler sonuna geliyor mu, kayit ayni mi donuyor.
## Calistirma: godot --headless --path . -s test/hikaye_testi.gd

var hata := 0


func _de(k: bool, m: String) -> void:
	if not k:
		hata += 1
		print("HATA: ", m)


func _init() -> void:
	var veri: Object = load("res://src/veri.gd").new()
	_metin(veri)
	for lim in veri.hikaye["bolumler"]:
		for sec in 2:
			_oyna(veri, lim, sec)
	_yem(veri)
	print("HIKAYE TESTI: %s" % ("TAMAM" if hata == 0 else "%d HATA" % hata))
	quit(1 if hata else 0)


func _metin(veri: Object) -> void:
	var f := FileAccess.open("res://dil/metinler.csv", FileAccess.READ)
	var var_olan := {}
	while not f.eof_reached():
		var q := f.get_csv_line()
		if q.size() > 1:
			_de(q.size() == 6 and not Array(q).any(func(x: String) -> bool: return x.strip_edges() == ""), "eksik ceviri " + q[0])
			_de(not var_olan.has(q[0]), "iki kez " + q[0])
			var_olan[q[0]] = true
	var gerek := []
	for lim in veri.hikaye["bolumler"]:
		for b in veri.hikaye["bolumler"][lim]:
			var ek := ["B"]
			ek.append_array(["M0", "M1"] if b.has("son") else ["M"])
			if b.has("secim"):
				ek.append_array(["S0", "S1", "R0", "R1"])
			if b.has("gorev"):
				ek.append_array(["G", "K"])
				if b["gorev"].has("sure"):
					ek.append("Y")
			for e in ek:
				gerek.append(Hikaye.anahtar(b["id"], e))
			gerek.append(veri.hikaye["kisiler"][b["kisi"]])
			_de(ResourceLoader.exists("res://assets/portreler/%s.png" % b["kisi"]), "portre yok " + b["kisi"])
	for g in veri.gorevler:
		gerek.append(g["ad"])
	for a in veri.seviyeler["acilan"]:
		gerek.append(a[1])
	for g in veri.gelistirmeler:
		gerek.append(g["ad"])
		for e in g["etki"]:
			gerek.append(e[0] if e[1] != "acik" else "ETKI_ACIK_" + String(g["id"]).to_upper())
		if g.get("gerek", "") != "":
			gerek.append("GEREK_" + String(g["gerek"]).to_upper())
	for b in veri.harita["bolgeler"]:
		if b.has("gelistirme"):
			gerek.append(b["ad"])
			gerek.append("ACIKLAMA_" + String(b["gelistirme"]).to_upper())
	for i in 7:
		gerek.append("YD_%d" % i)
	for a in gerek:
		_de(var_olan.has(a), "metin yok " + a)


func _sim(veri: Object, lim: String) -> LimanSim:
	veri.liman = lim
	var s := LimanSim.new(veri, 5)
	return s


## Butun bolumler acilir, hep ayni secenek secilir, gorev sayaclari elle doldurulur ya da sure bitirilir.
func _oyna(veri: Object, lim: String, sec: int) -> void:
	var s := _sim(veri, lim)
	s.liman_seviyesi = 56
	s.para = 5.0e6
	var h := s.hikaye
	var ad := "%s/%d" % [lim, sec]
	for i in 40000:
		h.ilerlet(1.0, s)
		if i % 97 == 5:
			var d: Dictionary = str_to_var(var_to_str(h.kaydet()))
			h = Hikaye.new()
			h.kur(veri.hikaye, lim)
			h.yukle(d)
			s.hikaye = h
			_de(var_to_str(h.kaydet()) == var_to_str(d), "kayit degisti " + ad)
		if not h.sunu.is_empty():
			var p := s.para
			var sc: bool = h.sunu["secimli"]
			h.cevap(sec if sc else -1, s)
			_de(s.para >= 0.0 or p < 0.0, "para eksiye dustu")
		elif not h.gorev.is_empty() and h.kalan() < 0.0 or sec == 0 and not h.gorev.is_empty() and h.gorev["t"] > 50.0:
			var g: Dictionary = h.bolum(h.gorev["id"])["gorev"]
			s.gorev.olay(g["olay"], 1.0)
			if float(g["hedef"]) > 100.0:
				s.gorev.olay(g["olay"], 100.0)
		if h.sira >= h.liste.size() and h.gorev.is_empty() and h.sunu.is_empty():
			break
	_de(h.sira == h.liste.size() and h.gorev.is_empty(), "bitmedi %s sira %d" % [ad, h.sira])
	for q in h.gecmis:
		var b := h.bolum(q[0])
		_de(int(q[1]) == (sec if b.has("secim") else -1), "secim %s %s" % [ad, q])
		if b.has("gorev") and int(b["gorev"].get("secim", q[1])) == int(q[1]):
			_de(q[2] == ("Y" if b["gorev"].has("sure") and sec == 1 else "K"), "sonuc %s %s" % [ad, q])
		_de(h.okunan(h.gecmis.find(q)).length() > 5, "okunan")
	print("%s: %d bolum, soz %d, itibar %.0f" % [ad, h.gecmis.size(), int(h.iz.get("soz", 0)), s.itibar])
	if lim == "ana":
		_de((int(h.iz.get("soz", 0)) >= 5) == (sec == 0), "son secimi")


## Fabrika tahili yeme cevirir; kutle korunur, ihracat ve tutulan mal eksilmez. Yolcu gemisi tam tur atar.
func _yem(veri: Object) -> void:
	var s := _sim(veri, "ana")
	s.liman_seviyesi = 56
	s.xp = 1.0e12
	s.xp_ekle(0.0)
	s.para = 1.0e9
	for id in ["fabrika", "yolcu"]:
		_de(s.gelistir(id), "kurulamadi " + id + " " + s.gelistirme_durumu(id))
	for i in 400:
		s.ilerlet(1.0)
	_de(s.fabrika.acik and s.yolcu.acik, "acilmadi")
	s.silolar[0] = {"yuk": "misir", "ton": 400.0, "kalite": 1.0}
	s.piyasa.tut["misir"] = true
	s.piyasa.tut["yem"] = true
	for y in ["soya", "aycicegi"]:
		s.piyasa.tut[y] = true
	var t0 := s.fabrika.toplam
	for i in 60:
		s.fabrika.ilerlet(1.0, s)
	_de(is_equal_approx(s.fabrika.toplam, t0), "tutulan mal islendi")
	s.piyasa.tut["misir"] = false
	var m := s.silo_toplam() + s.fabrika.stok
	for i in 60:
		s.fabrika.ilerlet(1.0, s)
	_de(s.fabrika.toplam > t0 + 50.0, "yem uretilmedi")
	_de(absf(s.silo_toplam() + s.fabrika.stok - m) < 0.01, "kutle kaydi %.3f" % (s.silo_toplam() + s.fabrika.stok - m))
	var turlu := false
	for i in 1500:
		s.yolcu.ilerlet(1.0, s)
		if s.yolcu.durum == YolcuTerminali.INIYOR and not turlu:
			turlu = s.yolcu.tur_duzenle(s)
			var d: Dictionary = str_to_var(var_to_str(s.yolcu.kaydet()))
			s.yolcu.yukle(d)
	_de(turlu and s.yolcu.toplam_gemi >= 3, "yolcu gemisi %d tur %s" % [s.yolcu.toplam_gemi, turlu])
	print("yem %.0f t, yolcu gemisi %d, yolcu %.0f" % [s.fabrika.toplam, s.yolcu.toplam_gemi, s.yolcu.toplam_kisi])
	# tam kayit dongusu
	var d := s.kaydet()
	var s2 := _sim(veri, "ana")
	s2.yukle(bytes_to_var(var_to_bytes(d)))
	var d2 := s2.kaydet()
	for k in d:
		_de(var_to_str(d2.get(k)) == var_to_str(d[k]), "kayit alani farkli: %s | %s | %s" % [k, var_to_str(d[k]).left(300), var_to_str(d2.get(k)).left(300)])
	# hikayesiz eski kayit da acilir
	for k in ["hikaye", "fabrika", "yolcu"]:
		d.erase(k)
	var s3 := _sim(veri, "ana")
	s3.yukle(str_to_var(var_to_str(d)))
	s3.ilerlet(5.0)
	_de(not s3.hikaye.sunu.is_empty(), "eski kayitta hikaye baslamadi")
