extends SceneTree
## Uygulama paketinde bastan sona oyun: butun gelistirmeler canli kurulur, her sayfa ve kart acilir, hikaye oynanir.
## Yayindan once disa aktarilan paketle calistirilir (kaynak klasoru eksik dosyayi gizler):
## godot --headless --main-pack cikti/oyun.pck -s <tam yol>/test/kurulum_testi.gd   (DIL, TOHUM, LIMAN)  Ciktida ERROR olmamali.

func _initialize() -> void:
	_calis.call_deferred()


func _calis() -> void:
	seed(int(OS.get_environment("TOHUM")))
	if OS.get_environment("LIMAN") != "":
		root.get_node("Veri").liman_sec(OS.get_environment("LIMAN"))
	var ana: Node = load("res://src/ana.tscn").instantiate()
	ana.kayitli = false
	root.add_child(ana)
	await process_frame
	var a: Node = ana.arayuz
	var s: Object = ana.sim
	a.menu_kapat()
	var kurulan := 0
	var hik := 0
	for sv in range(1, 61):
		s.liman_seviyesi = maxi(s.liman_seviyesi, sv)
		s.para = 5.0e9
		for tur in 2:
			for q in s.gl.liste:
				if s.gelistir(q["id"]):
					kurulan += 1
			for i in 4:
				s.ilerlet(6.0)
				await process_frame
				if a.pencere.hikayede():
					var b: Callable = a.pencere._bitince
					a.pencere._secmeli = false
					a.pencere._bitince = Callable()
					a.pencere.kapat()
					if b.is_valid():
						b.call(randi() % 2)
					hik += 1
		if sv % 3 == 0:
			for ad in a.sayfalar:
				a.sayfa_ac(ad)
				await process_frame
				await process_frame
			a.sayfa_kapat()
			for t in ["fabrika", "yolcu", "derin", "saha", "sivi"]:
				a._ac(t, 0 if t == "sivi" else null)
				await process_frame
				a.takip()
				await process_frame
				a.sec_birak()
			for g in s.gemiler.duplicate():
				a.gemi_sec(g)
				await process_frame
	print("kurulum: %d kademe, %d hikaye, sahne %d, kalan %s" % [kurulan, hik, s.hikaye.sira, s.gl.liste.filter(func(q: Dictionary) -> bool: return s.gelistirme_durumu(q["id"]) != "bitti").map(func(q: Dictionary) -> String: return q["id"] + ":" + s.gelistirme_durumu(q["id"]))])
	quit()
