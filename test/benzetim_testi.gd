extends SceneTree
## Ekransiz benzetim denetimi: godot --headless --path . -s test/benzetim_testi.gd
## Kutle korunumu, tikanma ve gelir kontrolu. Gemileri otomatik yanastirir.

const GUN := 12


func _init() -> void:
	var veri = load("res://src/veri.gd").new()
	var hata := 0
	# TOHUM verilirse yalniz o tohum kosar (paralel calistirmak icin)
	var t := OS.get_environment("TOHUM")
	for tohum in ([int(t)] if t != "" else [1, 7, 42]):
		var s := LimanSim.new(veri, tohum)
		s.yagmurda_devam = tohum == 7
		var dt := 1.0 / 30.0
		var son_ilerleme := 0.0
		var son_ton := 0.0
		var azami_tikanma := 0.0
		var azami_hata := 0.0
		var azami_kamyon := 0
		var yagis := 0.0
		var min_aralik := INF
		var n := int(GUN * float(veri.denge["gun_suresi_sn"]) / dt)
		for i in n:
			s.ilerlet(dt)
			if i % 15 == 0:
				s.rihtim_ver(s.bekleyen_gemi())
				azami_hata = maxf(azami_hata, absf(s.kutle_hatasi()))
				azami_kamyon = maxi(azami_kamyon, s.kamyonlar.size())
				for k in range(1, s.kamyonlar.size()):
					min_aralik = minf(min_aralik, s.kamyonlar[k - 1].s - s.kamyonlar[k].s)
			if s.yagiyor():
				yagis += dt
			if s.toplam_ton + s.satilan_ton > son_ton:
				son_ton = s.toplam_ton + s.satilan_ton
				son_ilerleme = s.zaman
			azami_tikanma = maxf(azami_tikanma, s.zaman - son_ilerleme)
		print("tohum %d: %d gun, %d gemi, bosaltilan %.0f t, satilan %.0f t, para %.0f, silo %.0f t" % [tohum, GUN, s.biten_gemi, s.toplam_ton, s.satilan_ton, s.para, s.silo_toplam()])
		print("   en uzun duraklama %.0f sn, yagisli sure %%%.0f, azami kamyon %d, en yakin takip %.1f m, kutle hatasi %.4f t" % [azami_tikanma, 100.0 * yagis / s.zaman, azami_kamyon, min_aralik, azami_hata])
		if azami_hata > 0.5 or azami_tikanma > 200.0 or s.biten_gemi < GUN or min_aralik < 14.0:
			hata += 1
	veri.free()
	print("SONUC: ", "GECTI" if hata == 0 else "KALDI")
	quit(hata)
