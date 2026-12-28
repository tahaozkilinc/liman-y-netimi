extends SceneTree
## Sivi terminali ve demiryolu denetimi: kutle korunur, tanklar tasmaz, isler tikanmaz, hemzemin gecitte arac kalmaz, kayit aynen devam eder.
## godot --headless --path . -s test/sivi_testi.gd   (ortam: TOHUM, DK, TAM=1 butun gelistirmeler, TARZ=iyi|ilgisiz|hizli)

var hata := 0


func _init() -> void:
	var o := func(ad: String, v: String) -> String: return OS.get_environment(ad) if OS.get_environment(ad) != "" else v
	var veri = load("res://src/veri.gd").new()
	var s := LimanSim.new(veri, int(o.call("TOHUM", "1")))
	var tam: bool = o.call("TAM", "0") == "1"
	var tarz: String = o.call("TARZ", "iyi")
	s.liman_seviyesi = 42 if tam else 34
	for g in s.gl.liste:
		for i in g["seviyeler"].size():
			if i > 0 and int(g["seviyeler"][i]["sv"]) <= (99 if tam else 29):
				s.gl.seviye[g["id"]] = i
	s.gl.seviye["sivi"] = 1
	s.gl.seviye["demiryolu"] = 1
	s._uygula()
	s.sivi.titiz = tarz != "hizli"
	var say := {}
	s.bildirim.connect(func(a: String, _x: Array, _t: String) -> void: say[a] = int(say.get(a, 0)) + 1)
	var sure := float(o.call("DK", "60")) * 60.0
	var t := 0.0
	var tk := s.sivi
	var d := s.demiryolu
	var son_is := 0.0
	var son_ton := 0.0
	var nedenler := {}
	var gemi := {}
	var tren_t := 0.0
	var tren_no := {}
	while t < sure:
		s.ilerlet(1.0 / 15.0)
		t += 1.0 / 15.0
		if int(t * 15.0) % 45 == 0:
			var g := s.bekleyen_gemi()
			if g and g.rihtim < 0:
				s.rihtim_ver(g, s.onerilen_rihtim(g))
			s.konteyner.duzelt_iste()
			if tarz != "ilgisiz":
				if not tk.vana.is_empty() and tk.vana["t"] > 8.0:
					tk.vana_kapat(s)
				if not tk.sizinti.is_empty() and tk.sizinti["t"] > 10.0:
					tk.onar(s)
		var r := s.rihtimdaki_gemi(3)
		if r and r.durum == Gemi.Durum.CALISMA:
			nedenler[tk.neden] = float(nedenler.get(tk.neden, 0.0)) + 1.0 / 15.0
			gemi[r.no] = [r.yuk, r.toplam(), r.gecen, r.serbest]
			if tk.toplam != son_ton:
				son_ton = tk.toplam
				son_is = t
			elif t - son_is > 200.0:
				bek(false, "pompa tikandi %.0f sn: %s %s" % [t, tk.neden, tk.tanklar])
				break
		else:
			son_is = t
		var bos := true
		for a in d.katar:
			var k: Dictionary = d.katar[a]
			if k["durum"] > 0:
				if tren_no.get(a, [0])[0] != k["no"]:
					tren_no[a] = [k["no"], t]
				elif t - tren_no[a][1] > 700.0:
					bek(false, "tren tikandi %s %s tirlar %s vinc %s" % [a, k, s.konteyner.tirlar, d.vinc])
					hata = 9
			# tren gecitteyken ustunde arac olmamali
			for i in 2:
				var gc: Dictionary = d._h["gecit"][i]
				if k["durum"] > 0 and k["x"] > gc["x"] - gc["yari"] and k["x"] - d.boy(k) < gc["x"] + gc["yari"] and s.hatlar[int(gc["hat"])].gecitte():
					bek(false, "gecitte arac %.1f" % t)
		for q in tk.tanklar:
			bek(q["ton"] <= tk.kap() + 0.01 and q["ton"] >= 0.0 and q["kalite"] > 0.0 and q["kalite"] <= 1.0001, "tank %s" % q)
		if hata > 5:
			break
	print("gemi: ")
	for no in gemi:
		print("  %d %s %.0f t: %.0f / %.0f sn" % [no, gemi[no][0], gemi[no][1], gemi[no][2], gemi[no][3]])
	print("pompa durumu ", nedenler)
	print("pompalanan %.0f, tanklarda %.0f / %.0f, dokulen %.0f, karisan %.0f, asinma %.2f" % [tk.toplam, tk.ton(), tk.kapasite(), tk.dokulen, tk.kirlenen, tk.asinma])
	print("tren %d, vagon %d, ray vinci %d kutu; bildirim %s" % [d.toplam_tren, d.toplam_vagon, d.vinc["tasinan"], say])
	var top := {}
	for g in s.gunler + [{"kalem": s.defter}]:
		for k in g["kalem"]:
			top[k] = float(top.get(k, 0.0)) + g["kalem"][k]
	for k in top:
		top[k] = int(top[k] / (sure / 720.0))
	print("oyun gunu basina: ", top)
	bek(absf(s.kutle_hatasi()) < 1.0, "kutle hatasi %f" % s.kutle_hatasi())
	bek(tk.toplam > 1000.0 and d.toplam_tren > 1 and d.vinc["tasinan"] > 3, "is yapilmadi")
	var s2 := LimanSim.new(veri, 9)
	s2.yukle(bytes_to_var(var_to_bytes(s.kaydet())))
	for i in 15 * 300:
		s.ilerlet(1.0 / 15.0)
		s2.ilerlet(1.0 / 15.0)
	bek(var_to_str(s.sivi.kaydet()) == var_to_str(s2.sivi.kaydet()) and var_to_str(s.demiryolu.kaydet()) == var_to_str(s2.demiryolu.kaydet()) and absf(s.para - s2.para) < 1.0, "kayittan devam farkli")
	print("sivi: ", "TAMAM" if hata == 0 else "%d HATA" % hata)
	veri.free()
	quit(mini(hata, 1))


func bek(a: bool, m: String) -> void:
	if not a:
		hata += 1
		print("  HATA ", m)
