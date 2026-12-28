extends Node
## Ekran goruntusu alma araci. Ortam degiskeni PLAN: json listesi
## [{"sim": sn, "x":..,"z":..,"y":..,"uz":..,"saat":..,"ad":"dosya","adim":[...]}]

func _ready() -> void:
	var plan: Array = JSON.parse_string(OS.get_environment("PLAN"))
	if OS.get_environment("LIMAN") != "":
		print("liman ", OS.get_environment("LIMAN"), " ", Veri.liman_sec(OS.get_environment("LIMAN")))
	var ana: Node = load("res://src/ana.tscn").instantiate()
	ana.kayitli = false
	add_child(ana)
	ana.set_process(false)
	ana.arayuz.fps_goster = false
	var s: LimanSim = ana.sim
	s.rng.seed = 5
	for p in plan:
		if p.has("gizle"):
			ana.arayuz.visible = not p["gizle"]
		if p.has("hava"):
			s.hava = p["hava"]
			s.hava_sure = 9999.0
		if p.has("sv"):
			s.liman_seviyesi = int(p["sv"])
			s.xp = Veri.seviyeler["xp"][s.liman_seviyesi - 1]
		if p.has("para"):
			s.para = p["para"]
		for id in p.get("kur", {}):
			s.gl.seviye[id] = int(p["kur"][id])
			s._uygula()
		for id in p.get("insaat", {}):
			s.gl.insaat[id] = {"t": 60.0 * float(p["insaat"][id]), "sure": 60.0}
		if p.get("bitir_gorev", false):
			for g in s.gorev.liste.slice(0, 13):
				s.gorev.biten[g["id"]] = -99.0
		var t: float = p.get("sim", 0.0)
		while t > 0.0:
			s.ilerlet(1.0 / 20.0)
			t -= 1.0 / 20.0
			if p.get("oto", true):
				var bg := s.bekleyen_gemi()
				if bg and bg.rihtim < 0:
					s.rihtim_ver(bg, s.onerilen_rihtim(bg))
		if p.has("gun_kapat"):
			ana.arayuz.pencere.kapat()
		if p.has("yanlis"):
			var ko := s.konteyner
			ko.yigin[int(ko.kuru.keys()[3]) * 3 + 1] = [ko._kutu(s, true, false)]
			ko.surum += 1
		if p.has("sizinti"):
			s.sivi.sizinti = {"t": 20.0, "yer": int(p["sizinti"]), "ton": 6.0}
		if p.has("vana"):
			s.sivi.vana = {"t": 5.0, "tank": int(p["vana"]), "ton": 12.0}
		if p.has("kgemi"):
			for g in s.gemiler:
				if g.konteyner():
					ana.arayuz.gemi_sec(g)
		if p.has("saat"):
			var gun: float = Veri.denge["gun_suresi_sn"]
			var hedef := fposmod(float(p["saat"]) - s.gun_saati(), 24.0)
			s.zaman += hedef / 24.0 * gun
		var k: LimanKamera = ana.dunya.kamera
		if p.has("birak"):
			k.birak()
		if p.has("x"):
			k.birak()
			k.hedef = Vector3(p["x"], p.get("y", 0.0), p["z"])
			k.uzaklik = p["uz"]
			k.takip = func() -> Vector3: return Vector3(p["x"], p.get("y", 0.0), p["z"])
		for a in p.get("yap", []):
			ana.arayuz.callv(a[0], a.slice(1))
		# bekleme kareleri cizilmez; yalniz son kareler cizilir
		for i in int(p.get("kare", 30)):
			RenderingServer.render_loop_enabled = i >= int(p.get("kare", 30)) - 5
			s.ilerlet(1.0 / 30.0)
			ana.dunya.guncelle(1.0 / 30.0, 1.0 / 30.0)
			if ana.arayuz and ana.arayuz.has_method("guncelle"):
				ana.arayuz.guncelle(1.0 / 30.0)
			if i < int(p.get("kare", 30)) - 3:
				continue
			await get_tree().process_frame
		if p.has("ton"):
			ana.dunya.ortam.tonemap_mode = int(p["ton"])
			ana.dunya.ortam.tonemap_white = float(p.get("beyaz", 1.0))
			ana.dunya.ortam.tonemap_exposure = float(p.get("poz", 1.0))
			await get_tree().process_frame
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(OS.get_environment("CIKTI") + "/" + p["ad"] + ".png")
		print(p["ad"], " cizim=", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), " ucgen=", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
	get_tree().quit()
