extends SceneTree
## Gemi bosaltilirken ikinci vinc kurulursa rihtim kilitlenmemeli. godot --headless --path . -s test/ikinci_vinc_testi.gd


func _process(_dt: float) -> bool:
	var veri: Node = root.get_node("Veri")
	var hata := 0
	for k in 60:
		var s: LimanSim = LimanSim.new(veri, k + 1)
		s.liman_seviyesi = 14
		s.gl.seviye["mudur"] = 1
		s.gl.seviye["vinc1"] = 5
		s.gl.seviye["silo"] = 3
		s._uygula()
		s.uzakta = true
		while s.rihtimdaki_gemi(0) == null or s.rihtimdaki_gemi(0).durum != Gemi.Durum.CALISMA:
			s.ilerlet(1.0)
		s.ilerlet(12.0 + k * 0.7)
		# yalniz orta ambarda ya da orta ve bir ucta mal kalmis
		var g := s.rihtimdaki_gemi(0)
		g.ambar[0] = 40.0 if k % 3 == 1 else 0.0
		g.ambar[2] = 40.0 if k % 3 == 2 else 0.0
		g.ambar[1] = maxf(g.ambar[1], 90.0)
		s.gl.seviye["vinc1b"] = 1
		s._uygula()
		s.ilerlet(500.0)
		if s.gemiler.has(g) and g.rihtim == 0:
			print("kilitlendi: %d, kalan %.0f, %s" % [k, g.kalan(), s.iskeleler[0].vincler.map(func(v: Vinc) -> Array: return [v.neden, v.hedef, v.z])])
			hata += 1
	print("ikinci vinc: ", "TAMAM" if hata == 0 else "HATA %d" % hata)
	quit(1 if hata else 0)
	return true
