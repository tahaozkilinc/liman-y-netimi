extends Node
## Gercek dokunma olaylariyla oynanis denemesi. SENARYO ortam degiskeni: json listesi.
## Adimlar: {"bekle": sn} {"dokun": [x,y]} {"dugme": "metin"} {"gemi": 1} {"vinc": 1} {"rihtim": 1}
## {"geri": 1} {"olc": kare} {"surukle": [x0,y0,x1,y1]} {"kistir": [oran]} {"cek": "ad"} {"hizli": sim_sn} {"yazdir": 1}

var ana: Node


func _ready() -> void:
	if OS.get_environment("LIMAN") != "":
		Veri.liman_sec(OS.get_environment("LIMAN"))
	if OS.get_environment("MAGAZA") != "":
		# telefon tarafi varmis gibi: urun fiyatlari ve hazir reklam
		Dukkan.zorla = true
	ana = load("res://src/ana.tscn").instantiate()
	ana.kayitli = OS.get_environment("KAYIT") != ""
	add_child(ana)
	ana.sim.rng.seed = 5
	if Dukkan.zorla:
		ana.dukkan.durum = {"magaza": "hazir", "reklam": "hazir", "surec": "", "gizlilik": true, "fiyat": {}}
		for u in Veri.dukkan["urunler"]:
			ana.dukkan.durum["fiyat"][u["kod"]] = "49,99 TL"
	await get_tree().process_frame
	for a in JSON.parse_string(OS.get_environment("SENARYO")):
		await _adim(a)
	get_tree().quit()


## Beklerken cizim kapali: --fixed-fps ile calistirilir. GPU parcacigi eklenirse kaldirilmali.
func _bekle(sn: float) -> void:
	RenderingServer.render_loop_enabled = false
	await get_tree().create_timer(sn).timeout
	RenderingServer.render_loop_enabled = true


func _olay(no: int, p: Vector2, bas: bool) -> void:
	var o := InputEventScreenTouch.new()
	o.index = no
	o.pressed = bas
	o.position = get_viewport().get_screen_transform() * p
	Input.parse_input_event(o)


func _kay(no: int, p: Vector2, fark: Vector2) -> void:
	var o := InputEventScreenDrag.new()
	o.index = no
	o.position = get_viewport().get_screen_transform() * p
	o.relative = fark
	Input.parse_input_event(o)


func _dokun(p: Vector2) -> void:
	_olay(0, p, true)
	await get_tree().process_frame
	# yazilimla cizimde bir kare 450 ms'yi asabilir; dokunus uzun basis sayilmasin
	ana.dunya.kamera._bas_an = Time.get_ticks_msec() + 60000
	_olay(0, p, false)
	await get_tree().process_frame
	await get_tree().process_frame


func _dugme_bul(k: Node, m: String) -> Button:
	for n in k.find_children("*", "Button", true, false):
		if n.is_visible_in_tree() and n.text == m:
			return n
	return null


func _adim(a: Dictionary) -> void:
	var k: LimanKamera = ana.dunya.kamera
	if a.has("adres"):
		Veri.paket_adres = a["adres"]
	if a.has("bekle"):
		await _bekle(a["bekle"])
	if a.has("dokun"):
		await _dokun(Vector2(a["dokun"][0], a["dokun"][1]))
	if a.has("dugme"):
		var b := _dugme_bul(ana, a["dugme"])
		if b == null:
			print("HATA dugme yok: ", a["dugme"])
		else:
			await _dokun(b.get_global_rect().get_center())
	if a.has("gemi"):
		var g: GemiGorsel = ana.dunya.gemiler.values()[0]
		await _dokun(k.unproject_position(g.to_global(Vector3(0, 6, 25))))
	if a.has("vinc"):
		await _dokun(k.unproject_position(ana.dunya.vinc.position + Vector3(-12, 14, 0)))
	if a.has("silo"):
		await _dokun(k.unproject_position(Vector3(-92, 22, -170)))
	if a.has("bolge"):
		await _dokun(k.unproject_position(Vector3(100, 0, 40)))
	if a.has("rihtim"):
		await _dokun(k.unproject_position(ana.dunya.rihtim_yeri(int(a["rihtim"]) - 1)))
	if a.has("surukle"):
		var s: Array = a["surukle"]
		var p := Vector2(s[0], s[1])
		var f := (Vector2(s[2], s[3]) - p) / 12.0
		_olay(0, p, true)
		for i in 12:
			await get_tree().process_frame
			p += f
			_kay(0, p, f)
		await get_tree().process_frame
		_olay(0, p, false)
	if a.has("kistir"):
		var m := get_viewport().get_visible_rect().size * 0.5
		var r := 200.0
		_olay(0, m - Vector2(r, 0), true)
		_olay(1, m + Vector2(r, 0), true)
		for i in 12:
			await get_tree().process_frame
			r *= pow(float(a["kistir"][0]), 1.0 / 12.0)
			_kay(0, m - Vector2(r, 0), Vector2.ZERO)
			_kay(1, m + Vector2(r, 0), Vector2.ZERO)
		await get_tree().process_frame
		_olay(0, m, false)
		_olay(1, m, false)
	if a.has("durum"):
		var d: Dictionary = a["durum"]
		var sm: LimanSim = ana.sim
		sm.liman_seviyesi = int(d["sv"])
		sm.xp = Veri.seviyeler["xp"][sm.liman_seviyesi - 1]
		sm.para = d["para"]
		for id in d.get("kur", {}):
			sm.gl.seviye[id] = int(d["kur"][id])
		sm._uygula()
		for g in sm.gorev.liste.slice(0, int(d.get("gorev", 0))):
			sm.gorev.biten[g["id"]] = -99.0
	if a.has("kadar"):
		# [rihtim, durum, ilerleme]: o rihtimdaki gemi bu ana gelene kadar oynat, sonra gemiye bak
		var q: Array = a["kadar"]
		var bul := func() -> Gemi:
			for g: Gemi in ana.sim.gemiler:
				if g.rihtim == int(q[0]) and (g.durum > int(q[1]) or (g.durum == int(q[1]) and (g.oran() if g.durum == Gemi.Durum.CALISMA else g.ilerleme()) >= float(q[2]))):
					return g
			return null
		var n := 0
		RenderingServer.render_loop_enabled = false
		while bul.call() == null and n < 60 * int(a.get("azami", 400)):
			await get_tree().process_frame
			n += 1
		RenderingServer.render_loop_enabled = true
		var g: Gemi = bul.call()
		print("kadar ", q, " ", n / 60, " sn ", g.ad if g else "YOK")
		if g:
			var y: Vector3 = ana.dunya.gemiler[g.no].position
			ana.dunya.kamera.birak()
			k.odakla(Vector3(y.x, 0, y.z), float(a.get("uzak", 260)), 0.05)
			await _bekle(0.3)
	if a.has("hiz"):
		ana.hiz = float(a["hiz"])
	if a.has("olay"):
		ana.sim.olaylar.aktif = {}
		ana.sim.olaylar.baslat(a["olay"], ana.sim)
	if a.has("ihracat"):
		# siparis kabul edilmis, mal hazir: [yuk, ton]
		var ii: Ihracat = ana.sim.ihracat
		ana.sim.silolar[0] = {"yuk": a["ihracat"][0], "ton": 600.0, "kalite": 1.0}
		ana.sim.silolar[1] = {"yuk": a["ihracat"][0], "ton": 600.0, "kalite": 1.0}
		ii.siparis = {"yuk": a["ihracat"][0], "ton": float(a["ihracat"][1]), "fiyat": 72.0, "t": 0.0, "asama": a["ihracat"][2] if a["ihracat"].size() > 2 else "hazir", "gemi": ""}
	if a.has("dev_gemi"):
		var dg: Gemi = ana.sim._dev_uret({"yuk": "cevher", "ton": 9000})
		ana.sim.rihtim_ver(dg, 4)
	if a.has("gun"):
		ana._gun_bak()
	if a.has("bitsin"):
		for q in ana.sim.hedef.gunluk:
			q["bas"] = -1.0e9
	if a.has("fisek"):
		ana.dunya.havai_fisek(Vector3(a["fisek"][0], 0, a["fisek"][1]))
	if a.has("kic"):
		# gemiyi kic tarafindan izle: baca dumani
		var gg: GemiGorsel = ana.dunya.gemiler.values()[0]
		var y := gg.to_global(Vector3(0, 10, -30))
		k.odakla(y, float(a["kic"]), 0.1)
	if a.has("simsek"):
		ana.sim.olaylar.firtina = true
		ana.dunya._simsek_t = 0.0
	if a.has("insaat"):
		ana.sim.gelistir(a["insaat"])
	if a.has("sizinti"):
		ana.sim.sivi.sizinti = {"t": 5.0, "yer": int(a["sizinti"]), "ton": 6.0}
	if a.has("vana"):
		ana.sim.sivi.vana = {"t": 2.0, "tank": int(a["vana"]), "ton": 12.0}
	if a.has("dunya"):
		await _dokun(k.unproject_position(Vector3(a["dunya"][0], a["dunya"][1], a["dunya"][2])))
	if a.has("sis"):
		ana.sim.olaylar.sis = a["sis"]
	if a.has("kutu_gemisi"):
		ana.sim.kutu_gemisi = int(a["kutu_gemisi"])
	if a.has("goz"):
		# arayuzsuz serbest kamera: [goz x, y, z, bakilan x, y, z]
		ana.arayuz.visible = false
		var sk := Camera3D.new()
		ana.add_child(sk)
		sk.far = 3000.0
		sk.fov = float(a.get("fov", 50.0))
		sk.look_at_from_position(Vector3(a["goz"][0], a["goz"][1], a["goz"][2]), Vector3(a["goz"][3], a["goz"][4], a["goz"][5]))
		sk.current = true
	if a.has("bak"):
		k.odakla(Vector3(a["bak"][0], 0, a["bak"][1]), a["bak"][2], 0.1)
	if a.has("bolge2"):
		await _dokun(k.unproject_position(Vector3(262, 0, -20)))
	if a.has("vinc2"):
		await _dokun(k.unproject_position(ana.dunya.vinc_yeri(1) + Vector3(0, 12, 0)))
	if a.has("saat"):
		ana.sim.zaman += fposmod(float(a["saat"]) - ana.sim.gun_saati(), 24.0) / 24.0 * float(Veri.denge["gun_suresi_sn"])
	if a.has("hava"):
		ana.sim.hava_degistir(a["hava"])
	if a.has("gemi_no"):
		ana.sim._gemi_no = int(a["gemi_no"])
	if a.has("uzakta"):
		ana._kapaliyken(float(a["uzakta"]))
	if a.has("cagir"):
		if a["cagir"] is Array:
			ana.arayuz.callv(a["cagir"][0], a["cagir"].slice(1))
		else:
			ana.arayuz.call(a["cagir"])
	if a.has("hikaye"):
		var hk: Hikaye = ana.sim.hikaye
		ana.arayuz.pencere._secmeli = false
		ana.arayuz.pencere._bitince = Callable()
		ana.arayuz.pencere.kapat()
		hk.sunu = {}
		hk.gorev = {}
		hk.sira = int(a["hikaye"])
		hk._ara = 0.0
	if a.has("hcevap"):
		ana.arayuz.pencere._secmeli = false
		var hc: Callable = ana.arayuz.pencere._bitince
		ana.arayuz.pencere._bitince = Callable()
		ana.arayuz.pencere.kapat()
		hc.call(int(a["hcevap"]))
	if a.has("acil"):
		var ap: Vector2 = ana.arayuz.etiket.acil[0][0].get_center()
		await _dokun(ap)
	if a.has("hizli"):
		ana.sim.ilerlet(float(a["hizli"]))
	if a.has("olc"):
		# kare basina betik suresi (ms): benzetim, dunya, arayuz
		var t := [0, 0, 0]
		ana.set_process(false)
		for i in int(a["olc"]):
			var z := [Time.get_ticks_usec()]
			ana.sim.ilerlet(1.0 / 30.0)
			z.append(Time.get_ticks_usec())
			ana.dunya.guncelle(1.0 / 30.0, 1.0 / 30.0)
			z.append(Time.get_ticks_usec())
			ana.arayuz.guncelle(1.0 / 30.0)
			z.append(Time.get_ticks_usec())
			for j in 3:
				t[j] += z[j + 1] - z[j]
		ana.set_process(true)
		await RenderingServer.frame_post_draw
		print("cizim: %d ucgen, %d cagri" % [Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)])
		print("betik ms/kare: benzetim %.3f, dunya %.3f, arayuz %.3f" % [t[0] / 1000.0 / a["olc"], t[1] / 1000.0 / a["olc"], t[2] / 1000.0 / a["olc"]])
	if a.has("geri"):
		print("geri -> ", ana.arayuz.geri(), " kart=", ana.arayuz.kart.tur, " ayar=", ana.arayuz._ayar.visible)
	if a.has("yazdir"):
		var g := []
		for q in ana.sim.gemiler:
			g.append(Gemi.Durum.keys()[q.durum])
		print("durum: sayfa=%s sv=%d gel=%s insaat=%s tut=%s soz=%s pencere=%s" % [ana.arayuz.sayfa(), ana.sim.liman_seviyesi, ana.sim.gl.seviye, ana.sim.gl.insaat.keys(), ana.sim.piyasa.tut, ana.sim.sozlesme.aktif.get("tip", "-"), ana.arayuz.pencere.visible])
		print("durum: kart=%s gemiler=%s kamera=(%.0f,%.0f) uz=%.0f hiz=%s biten=%s para=%.0f" % [ana.arayuz.kart.tur, g, k.hedef.x, k.hedef.z, k.uzaklik, ana.hiz, ana.sim.gorev.biten.keys(), ana.sim.para])
	if a.has("cek"):
		for i in 4:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(OS.get_environment("CIKTI") + "/" + a["cek"] + ".png")
