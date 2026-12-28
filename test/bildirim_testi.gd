extends SceneTree
## Telefon bildirimi planinin denetimi. godot --headless --path . -s test/bildirim_testi.gd


func _process(_dt: float) -> bool:
	var veri: Node = root.get_node("Veri")
	var hata := 0
	for x in [[1, 60.0], [1, 400.0], [7, 900.0]]:
		var s: RefCounted = load("res://src/sim/liman_sim.gd").new(veri, x[0])
		s.uzakta = true
		s.ilerlet(x[1])
		if x[1] > 800.0:
			s.liman_seviyesi = 17
			s.para = 9.0e6
			s.gelistir("vinc1b")
			s.gl.seviye["mudur"] = 2
			s.ekip.egit("satis", s)
			s.hedef.gun_ayarla(20000, s)
		elif x[1] > 300.0 and s.bekleyen_gemi():
			s.rihtim_ver(s.bekleyen_gemi(), 0)
		var once: float = s.para
		var z := Time.get_ticks_msec()
		var p: Array = load("res://src/bildirimler.gd").planla(s)
		print("%d ms" % (Time.get_ticks_msec() - z))
		var son := 0.0
		for q in p:
			print("  %6.0f sn  %s" % [q["sn"], q["metin"]])
			if q["sn"] < son + 45.0 or "{" in q["metin"] or "TB_" in q["metin"]:
				hata += 1
			son = q["sn"]
		# her saatte calan bildirim gunduz calmali
		for saat in 24:
			for q in load("res://src/bildirimler.gd").planla(s, 20000.0 * 86400.0 + saat * 3600.0) if saat % 8 == 0 else []:
				if q["tur"] in ["gunluk", "hafta", "don_1", "don_3", "don_7"]:
					var h := fmod(saat + q["sn"] / 3600.0, 24.0)
					if h < 9.9 or h > 20.6:
						print("gece bildirimi: ", q["metin"], " saat ", h)
						hata += 1
		if x[1] > 800.0 and not ["egitim", "gunluk", "hafta", "don_7"].all(func(t: String) -> bool: return p.any(func(q: Dictionary) -> bool: return q["tur"] == t)):
			print("eksik bildirim turu")
			hata += 1
		if p.is_empty() or s.para != once:
			hata += 1
	print("bildirim: ", "TAMAM" if hata == 0 else "HATA %d" % hata)
	quit(1 if hata else 0)
	return true
