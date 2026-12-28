extends SceneTree
## Konteyner sahasi denetimi: kutu sayisi korunur, yiginlar tasmaz, araclar ust uste binmez, isler tikanmaz, kayit aynen devam eder.
## godot --headless --path . -s test/konteyner_testi.gd   (ortam: TOHUM, DK, TAM=1 butun gelistirmeler, HIZLI=1)

var hata := 0


func _init() -> void:
	var o := func(ad: String, v: String) -> String: return OS.get_environment(ad) if OS.get_environment(ad) != "" else v
	var veri = load("res://src/veri.gd").new()
	var s := LimanSim.new(veri, int(o.call("TOHUM", "1")))
	var tam: bool = o.call("TAM", "0") == "1"
	s.liman_seviyesi = 28 if tam else 18
	for q in [["rihtim2", 1], ["vinc1", 8], ["vinc1b", 1], ["bant", 5], ["silo", 3], ["kamyon1", 7], ["kamyon2", 3], ["vinc2", 4], ["romorkor", 3], ["konteyner", 1]]:
		s.gl.seviye[q[0]] = q[1]
	if tam:
		for id in ["sts", "sts2", "istifci", "cekici", "saha", "soguk", "kapi"]:
			s.gl.seviye[id] = s.gl.tanim[id]["seviyeler"].size() - 1
	s._uygula()
	s.konteyner.hizli = o.call("HIZLI", "0") == "1"
	var say := {}
	s.bildirim.connect(func(a: String, _x: Array, _t: String) -> void: say[a] = int(say.get(a, 0)) + 1)
	var k := s.konteyner
	var sure := float(o.call("DK", "60")) * 60.0
	var gemi := {}
	var t := 0.0
	var gelen := {}
	var son_hareket := 0.0
	var son := 0
	var en_dolu := 0
	while t < sure:
		s.ilerlet(1.0 / 15.0)
		t += 1.0 / 15.0
		var g := s.bekleyen_gemi()
		if g and g.rihtim < 0:
			s.rihtim_ver(g, s.onerilen_rihtim(g))
		for q in s.gemiler:
			if q.konteyner():
				gemi[q.no] = [q.gecen, q.serbest, q.hareket_ilk, q.durum]
		if k.toplam_ithal + k.toplam_ihrac != son:
			son = k.toplam_ithal + k.toplam_ihrac
			son_hareket = t
		var r := s.rihtimdaki_gemi(2)
		if r == null or r.durum != Gemi.Durum.CALISMA:
			son_hareket = t
		elif t - son_hareket > 360.0:
			bek(false, "tikandi %.0f sn" % t)
			for l in [k.vincler, k.cekiciler, k.makine, k.tirlar]:
				for q in l:
					print("    ", q)
			for i in k.yigin.size():
				if k.kuru.has(i / 3) or k.soguk.has(i / 3):
					print("    yigin %d rez %d: %s" % [i, k.rez[i], k.yigin[i].map(func(q: Dictionary) -> String: return "%d%s%s %.0f" % [q["no"], "S" if q["sg"] else "", "I" if q["ih"] else "", q["cikis"] - s.zaman if q["cikis"] < 1e8 else 0.0])])
			break
		en_dolu = maxi(en_dolu, k.kutu_sayisi())
		_denet(k, t)
		if hata > 5:
			break
		if fmod(t, 7.0) < 0.05 and not k.yanlislar().is_empty():
			k.duzelt_iste()
	print("ithal %d ihrac %d, sahada %d (en cok %d / %d), gec tir %d, bozulan %d, bildirim %s" % [k.toplam_ithal, k.toplam_ihrac, k.kutu_sayisi(), en_dolu, k.kapasite(), k.gec_tir, k.bozulan, say])
	print("konteyner kasasi %.0f, dakikada %.0f; tahmini hareket %.1f sn" % [s.defter.get("konteyner", 0.0) + _gunler(s), (s.defter.get("konteyner", 0.0) + _gunler(s)) / sure * 60.0, k.hareket_sn()])
	var sat: float = s.defter.get("satis", 0.0)
	for q in s.gunler:
		sat += float(q["kalem"].get("satis", 0.0))
	print("dokme satis dakikada %.0f" % (sat / sure * 60.0))
	for no in gemi:
		print("  gemi %d: %.0f sn (serbest %.0f), %d hareket, %.1f sn/hareket" % [no, gemi[no][0], gemi[no][1], gemi[no][2], (gemi[no][0] - 45.0) / gemi[no][2]])
	bek(absf(s.kutle_hatasi()) < 0.5, "kutle hatasi %f" % s.kutle_hatasi())
	bek(k.toplam_ithal > 20 and k.toplam_ihrac > 5, "is yapilmadi")
	# kayit: ayni noktadan ayni sekilde devam etmeli
	var s2 := LimanSim.new(veri, 9)
	s2.yukle(bytes_to_var(var_to_bytes(s.kaydet())))
	for i in 15 * 240:
		s.ilerlet(1.0 / 15.0)
		s2.ilerlet(1.0 / 15.0)
	bek(var_to_str(s.konteyner.kaydet()) == var_to_str(s2.konteyner.kaydet()) and absf(s.para - s2.para) < 1.0, "kayittan devam farkli")
	print("konteyner: ", "TAMAM" if hata == 0 else "%d HATA" % hata)
	veri.free()
	quit(mini(hata, 1))


func _gunler(s: LimanSim) -> float:
	var t := 0.0
	for g in s.gunler:
		t += float(g["kalem"].get("konteyner", 0.0))
	return t


func bek(d: bool, m: String) -> void:
	if not d:
		hata += 1
		print("  HATA: ", m)


func _denet(k: KonteynerSahasi, t: float) -> void:
	var gor := {}
	for i in k.yigin.size():
		if k.yigin[i].size() + k.rez[i] > k.kat or k.rez[i] < 0:
			bek(false, "%.0f yigin %d tasti: %d + %d" % [t, i, k.yigin[i].size(), k.rez[i]])
		for q in k.yigin[i]:
			if gor.has(q["no"]):
				bek(false, "kutu iki yerde")
			gor[q["no"]] = true
	for l in [k.makine, k.cekiciler, k.vincler, k.tirlar]:
		for q in l:
			if not q["kutu"].is_empty():
				if gor.has(q["kutu"]["no"]):
					bek(false, "%.0f kutu iki yerde %d" % [t, q["kutu"]["no"]])
				gor[q["kutu"]["no"]] = true
	for i in k.cekiciler.size():
		for j in i:
			var d := fposmod(k.cekiciler[i]["s"] - k.cekiciler[j]["s"], k.halka.uzunluk)
			if minf(d, k.halka.uzunluk - d) < 16.0:
				bek(false, "%.0f cekiciler ust uste %.1f" % [t, d])
	for i in range(1, k.tirlar.size()):
		if k.tirlar[i - 1]["s"] - k.tirlar[i]["s"] < 16.0:
			bek(false, "%.0f tirlar ust uste" % t)
	if k.vincler.size() > 1 and absf(k.vincler[0]["x"] - k.vincler[1]["x"]) < 24.0:
		bek(false, "vincler yaklasti")
	for i in k.makine.size():
		for j in i:
			if (i - j) % 2 == 0 and absf(k.makine[i]["x"] - k.makine[j]["x"]) < 26.9:
				bek(false, "%.0f makineler ust uste %.1f" % [t, absf(k.makine[i]["x"] - k.makine[j]["x"])])
			for b in k.makine[i]["kilit"]:
				if k.makine[j]["kilit"].has(b):
					bek(false, "iki makine ayni bolmede")
