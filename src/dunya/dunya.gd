class_name Dunya
extends Node3D
## 3D dunyayi kurar ve benzetim durumunu gorsellere yansitir.

const SABIT := ["bolge_dokme", "bolge_sivi", "bolge_konteyner", "bolge_demiryolu", "bolge_dogu", "bolge_insaat",
	"gemi_genel", "gemi_konteyner", "gemi_dogu", "dalgakiran", "kiyi", "tepeler", "tepe_agaclari",
	"sehir_bati", "sehir_guney", "sehir_guney2"]
const GOLGESIZ := ["tepeler", "tepe_agaclari", "sehir_guney", "sehir_guney2", "kiyi"]

var sim: LimanSim
var kamera: LimanKamera
var gemiler := {}          ## no -> GemiGorsel
var vinc: VincGorsel
var bant: BantGorsel
var silo: SiloGorsel
var cevre: Cevre
var gunes: DirectionalLight3D
var ortam: Environment

var _kamyonlar := {}
var _su: ShaderMaterial
var _su_kapak: MeshInstance3D
var _rihtim_isaret: Node3D
var _rihtim_m: StandardMaterial3D
var _secim: Node3D
var _secim_m: StandardMaterial3D
var _bariyer: Array[Node3D] = []
var _tarti: Label3D
var _yagmur_m: ShaderMaterial
var _yagmur_r: ColorRect
var _hat := ""
var _t := 0.0
var golge_acik := true


func kur(s: LimanSim) -> void:
	sim = s
	var h: Dictionary = Veri.harita
	_ortam_kur()
	for ad in SABIT:
		var a := Malzeme.aglar(ad)
		for k in a:
			Malzeme.ornek(a[k], self, null, not (ad in GOLGESIZ))
	_zemin_kur()
	_su_kur()
	_isiklar_kur()
	vinc = VincGorsel.new()
	add_child(vinc)
	vinc.kur(h, Veri.yukler["misir"])
	bant = BantGorsel.new()
	add_child(bant)
	bant.kur(h)
	silo = SiloGorsel.new()
	add_child(silo)
	silo.kur(h)
	cevre = Cevre.new()
	add_child(cevre)
	cevre.kur(h)
	kamera = LimanKamera.new()
	add_child(kamera)
	kamera.kur(h["kamera"])
	kamera.current = true
	_rihtim_kur(h["rihtimlar"][0])
	_kantar_kur()
	_yagmur_kur()
	sim.kepce_bosaldi.connect(vinc.tozlan)


# ------------------------------------------------------------------ kurulum
func _ortam_kur() -> void:
	ortam = Environment.new()
	ortam.background_mode = Environment.BG_COLOR
	ortam.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	ortam.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	ortam.fog_enabled = true
	ortam.fog_mode = Environment.FOG_MODE_DEPTH
	ortam.fog_sun_scatter = 0.0
	var we := WorldEnvironment.new()
	we.environment = ortam
	add_child(we)
	gunes = DirectionalLight3D.new()
	gunes.shadow_enabled = true
	gunes.light_specular = 0.45
	gunes.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	gunes.shadow_bias = 0.06
	gunes.shadow_normal_bias = 1.6
	gunes.shadow_blur = 1.2
	add_child(gunes)


func _zemin_kur() -> void:
	var m := Malzeme.golgeli("zemin")
	m.set_shader_parameter("detay", load("res://assets/dokular/zemin_detay.png"))
	m.set_shader_parameter("golge_harita", load("res://assets/dokular/zemin_golge.png"))
	var a: Array = Veri.uretim["golge_alani"]
	m.set_shader_parameter("golge_alani", Vector3(a[0], a[1], a[2]))
	Malzeme.ornek(Malzeme.aglar("zemin")["zemin"], self, m, false)
	# cizgi aralarindan sizinti olmasin diye ince alt zemin
	var alt := StandardMaterial3D.new()
	alt.albedo_color = Color(0.33, 0.31, 0.27)
	var p := PlaneMesh.new()
	p.size = Vector2(480, 146)
	var o := Malzeme.ornek(p, self, alt, false)
	o.position = Vector3(90, -0.12, 73)


func _su_kur() -> void:
	_su = Malzeme.golgeli("su")
	_su.set_shader_parameter("doku", load("res://assets/dokular/su_doku.png"))
	_su.set_shader_parameter("kiyi", load("res://assets/dokular/kiyi.png"))
	var a: Array = Veri.uretim["kiyi_alani"]
	_su.set_shader_parameter("kiyi_alani", Vector3(a[0], a[1], a[2]))
	# Bagli geminin acik ambarlarindan deniz gorunmesin diye su, rihtimda delikli kurulur;
	# delik gemi yokken ayri bir parcayla kapanir.
	var r: Dictionary = Veri.harita["rihtimlar"][0]
	var delik := Rect2(r["x"] - 5.6, r["z"] - 30.0, 11.2, 60.0)
	var dis := Rect2(-2000, -2300, 4200, 2600)
	_su_parca(Rect2(dis.position, Vector2(delik.position.x - dis.position.x, dis.size.y)))
	_su_parca(Rect2(delik.end.x, dis.position.y, dis.end.x - delik.end.x, dis.size.y))
	_su_parca(Rect2(delik.position.x, dis.position.y, delik.size.x, delik.position.y - dis.position.y))
	_su_parca(Rect2(delik.position.x, delik.end.y, delik.size.x, dis.end.y - delik.end.y))
	_su_kapak = _su_parca(delik)


func _su_parca(r: Rect2) -> MeshInstance3D:
	r = r.grow(0.05)
	var p := PlaneMesh.new()
	p.size = r.size
	var o := Malzeme.ornek(p, self, _su, false)
	o.position = Vector3(r.get_center().x, Veri.harita["su_y"], r.get_center().y)
	return o


func _isiklar_kur() -> void:
	var u: Dictionary = Veri.uretim
	_isik_grubu(u["lambalar"], 3.6, 19.0, Color(1.0, 0.70, 0.38), 0.9, 0.62)
	_isik_grubu(u["projektorler"], 7.0, 62.0, Color(1.0, 0.82, 0.58), 0.95, 0.62)


func _isik_grubu(yerler: Array, hale: float, havuz: float, renk: Color, s1: float, s2: float) -> void:
	for tur in 2:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		var q := QuadMesh.new()
		q.size = Vector2(1, 1)
		mm.mesh = q
		mm.instance_count = yerler.size()
		for i in yerler.size():
			var y: Array = yerler[i]
			var t := Transform3D(Basis().scaled(Vector3.ONE * hale), Vector3(y[0], y[1], y[2]))
			if tur == 1:
				t = Transform3D(Basis(Vector3.RIGHT, -PI / 2).scaled(Vector3.ONE * havuz), Vector3(y[0], 0.10, y[2]))
			mm.set_instance_transform(i, t)
		var o := MultiMeshInstance3D.new()
		o.multimesh = mm
		var m := Malzeme.golgeli("isik")
		m.set_shader_parameter("hale", load("res://assets/dokular/hale.png"))
		m.set_shader_parameter("tabela", tur == 0)
		m.set_shader_parameter("renk", renk)
		m.set_shader_parameter("siddet", s1 if tur == 0 else s2)
		o.material_override = m
		o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		o.add_to_group("gece_isigi")
		add_child(o)


static func _parlak(renk: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = renk
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.disable_fog = true
	return m


## Referanstaki mavi kose isaretleri.
func _kose_isareti(en: float, boy: float, kol: float, kal: float, m: Material) -> Node3D:
	var k := Node3D.new()
	for sx in [1, -1]:
		for sz in [1, -1]:
			for e in 2:
				var b := BoxMesh.new()
				b.size = Vector3(kol, 0.3, kal) if e == 0 else Vector3(kal, 0.3, kol)
				var o := Malzeme.ornek(b, k, m, false)
				o.position = Vector3(sx * (en / 2 - (kol / 2 if e == 0 else 0.0)), 0, sz * (boy / 2 - (kol / 2 if e == 1 else 0.0)))
	return k


func _rihtim_kur(r: Dictionary) -> void:
	_rihtim_m = _parlak(Color(0.30, 0.78, 1.0, 0.95))
	_rihtim_isaret = _kose_isareti(r["en"], r["boy"], 11, 0.9, _rihtim_m)
	add_child(_rihtim_isaret)
	_rihtim_isaret.position = Vector3(r["x"] + 1.2, Veri.harita["su_y"] + 0.5, r["z"])
	var ic := PlaneMesh.new()
	ic.size = Vector2(r["en"], r["boy"])
	var im := _parlak(Color(0.25, 0.7, 1.0, 0.16))
	var o := Malzeme.ornek(ic, _rihtim_isaret, im, false)
	o.position.y = -0.1
	_rihtim_isaret.visible = false
	_secim_m = _parlak(Color(0.32, 0.80, 1.0, 0.9))
	_secim = _kose_isareti(21, 106, 10, 0.7, _secim_m)
	_secim.visible = false
	add_child(_secim)


func _kantar_kur() -> void:
	var k: Dictionary = Veri.harita["kamyon_yolu"]
	for i in 2:
		var b := Malzeme.ornek(Malzeme.aglar("bariyer")["bariyer"], self)
		if i == 0:
			b.position = Vector3(-31.7, 1.15, k["kantar_giris_z"] - 9.4)
			b.rotation.y = PI
		else:
			b.position = Vector3(-44.3, 1.15, k["kantar_cikis_z"] + 9.4)
		_bariyer.append(b)
	_tarti = Label3D.new()
	_tarti.font = load("res://assets/fontlar/RobotoCondensed-Bold.ttf")
	_tarti.font_size = 80
	_tarti.pixel_size = 0.0125
	_tarti.modulate = Color(0.45, 1.0, 0.5)
	_tarti.outline_size = 0
	_tarti.position = Vector3(-38, 4.8, k["kantar_cikis_z"] + 3.6 + 0.2)
	_tarti.text = "0,0 t"
	add_child(_tarti)


func _yagmur_kur() -> void:
	var c := CanvasLayer.new()
	c.layer = 0
	add_child(c)
	_yagmur_r = ColorRect.new()
	_yagmur_r.set_anchors_preset(Control.PRESET_FULL_RECT)
	_yagmur_r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_yagmur_m = Malzeme.golgeli("yagmur")
	_yagmur_r.material = _yagmur_m
	_yagmur_r.visible = false
	c.add_child(_yagmur_r)


# ------------------------------------------------------------------ kare guncelleme
func guncelle(dt: float, sim_dt: float) -> void:
	_t += dt
	for g in sim.gemiler:
		if not gemiler.has(g.no):
			var y := GemiGorsel.new()
			add_child(y)
			y.kur(g, Veri.harita, Veri.yukler[g.yuk])
			gemiler[g.no] = y
	for no in gemiler.keys():
		var y: GemiGorsel = gemiler[no]
		if y.gemi.durum == Gemi.Durum.GITTI:
			y.queue_free()
			gemiler.erase(no)
		else:
			y.guncelle(dt, sim_dt)
	var rg := sim.rihtimdaki_gemi()
	var gg: GemiGorsel = gemiler.get(rg.no) if rg else null
	_su_kapak.visible = rg == null or not rg.rihtimda()
	if rg:
		vinc.boya(rg.yuk, Veri.yukler[rg.yuk])
	if sim.hat_yuk != "" and sim.hat_yuk != _hat:
		_hat = sim.hat_yuk
		bant.boya(Veri.yukler[_hat])
	if sim_dt > 0.0:
		vinc.guncelle(sim.vinc, gg, sim, sim_dt)
	bant.guncelle(sim, vinc.position.z)
	silo.guncelle(sim, sim_dt)
	cevre.guncelle(sim, gemiler, dt, sim_dt)
	_kamyon_guncelle(sim_dt)
	_hava_guncelle(dt)
	_isaret_guncelle()


func _kamyon_guncelle(dt: float) -> void:
	var var_olan := {}
	var giris_acik := false
	var cikis_acik := false
	for k in sim.kamyonlar:
		var_olan[k.no] = true
		if not _kamyonlar.has(k.no):
			var y := KamyonGorsel.new()
			add_child(y)
			y.kur(k)
			_kamyonlar[k.no] = y
		_kamyonlar[k.no].guncelle(sim.yol)
		if k.durum == Kamyon.Durum.DOLUMA and k.s < sim._s_tarti1 + 24.0:
			giris_acik = true
		elif k.durum == Kamyon.Durum.GIDIYOR and k.s < sim._s_tarti2 + 24.0:
			cikis_acik = true
		if k.durum == Kamyon.Durum.TARTI_DOLU:
			_tarti.text = ("%.1f t" % (k.ton * minf(k.t / 0.7, 1.0))).replace(".", ",")
	for no in _kamyonlar.keys():
		if not var_olan.has(no):
			_kamyonlar[no].queue_free()
			_kamyonlar.erase(no)
	for i in 2:
		var a := deg_to_rad(78.0) if (giris_acik if i == 0 else cikis_acik) else 0.0
		_bariyer[i].rotation.z = lerpf(_bariyer[i].rotation.z, a, 1.0 - exp(-dt * 6.0))


func _hava_guncelle(dt: float) -> void:
	var s := sim.gun_saati()
	var g: Array = Veri.hava["gun"]
	var i := 0
	while i < g.size() - 2 and s >= g[i + 1]["saat"]:
		i += 1
	var a: Dictionary = g[i]
	var b: Dictionary = g[i + 1]
	var u := clampf((s - a["saat"]) / (b["saat"] - a["saat"]), 0.0, 1.0)
	var bul := sim.bulut
	var gri := Color(0.62, 0.68, 0.73)
	var gr: Color = Color(a["gunes"]).lerp(Color(b["gunes"]), u)
	var gc := lerpf(a["guc"], b["guc"], u)
	var gok: Color = Color(a["gok"]).lerp(Color(b["gok"]), u)
	var sis: Color = Color(a["sis"]).lerp(Color(b["sis"]), u)
	var gece := lerpf(a["gece"], b["gece"], u)
	gece = clampf(gece + bul * 0.22 * (1.0 - gece), 0.0, 1.0)
	gunes.light_color = gr.lerp(gri, bul * 0.6)
	gunes.light_energy = gc * lerpf(1.0, 0.42, bul)
	var kap := gri * gok.get_luminance() * 1.35
	ortam.ambient_light_color = gok.lerp(kap, bul * 0.8)
	ortam.ambient_light_energy = lerpf(a["ortam"], b["ortam"], u) * lerpf(1.0, 1.15, bul)
	sis = sis.lerp(kap, bul * 0.7)
	ortam.background_color = sis
	ortam.fog_light_color = sis
	ortam.fog_depth_begin = kamera.uzaklik * 1.02 + 60.0
	ortam.fog_depth_end = kamera.uzaklik * 1.6 + lerpf(1150.0, 620.0, sim.yagmur)
	ortam.fog_depth_curve = 1.0
	ortam.fog_density = lerpf(0.75, 0.95, sim.yagmur)
	# gunes yolu: sabah sag-arka, aksam sol; gece ay
	var gunduz := clampf((s - 5.6) / (20.6 - 5.6), 0.0, 1.0)
	var az := lerpf(-155.0, -20.0, gunduz)
	var yuk := 22.0 + 40.0 * sin(gunduz * PI)
	if s < 5.6 or s > 20.6:
		az = -110.0
		yuk = 48.0
	gunes.rotation = Vector3(deg_to_rad(-yuk), deg_to_rad(az), 0)
	gunes.directional_shadow_max_distance = kamera.uzaklik * 1.45 + 60.0
	RenderingServer.global_shader_parameter_set("gece", gece)
	RenderingServer.global_shader_parameter_set("islak", sim.yagmur)
	RenderingServer.global_shader_parameter_set("gun_isigi", (gr * gc * 0.8 + gok * 0.35).clamp())
	RenderingServer.global_shader_parameter_set("gok_rengi", gok.lerp(kap, bul))
	_su.set_shader_parameter("yagmur", sim.yagmur)
	_su.set_shader_parameter("ruzgar", sim.ruzgar)
	_yagmur_r.visible = sim.yagmur > 0.02
	if _yagmur_r.visible:
		var b2 := get_viewport().get_visible_rect().size
		_yagmur_m.set_shader_parameter("guc", sim.yagmur)
		_yagmur_m.set_shader_parameter("oran", b2.x / b2.y)
	for n in get_tree().get_nodes_in_group("gece_isigi"):
		n.visible = gece > 0.25


func _isaret_guncelle() -> void:
	if _rihtim_isaret.visible:
		_rihtim_m.albedo_color.a = 0.65 + 0.35 * sin(_t * 5.0)
		_rihtim_isaret.scale = Vector3.ONE * (1.0 + 0.02 * sin(_t * 5.0))


func rihtim_goster(ac: bool) -> void:
	_rihtim_isaret.visible = ac


func rihtim_acik() -> bool:
	return _rihtim_isaret.visible


func rihtim_yeri() -> Vector3:
	return _rihtim_isaret.position


func kamyon_gorsel(no: int) -> KamyonGorsel:
	return _kamyonlar.get(no)


func secim_goster(g: GemiGorsel) -> void:
	_secim.visible = g != null
	if g:
		_secim.position = Vector3(g.position.x, Veri.harita["su_y"] + 0.45, g.position.z)
		_secim.rotation.y = g.rotation.y


## Ekran noktasina en yakin secilebilir nesne: {tur, ...} ya da bos.
func sec(ekran: Vector2) -> Dictionary:
	var o := kamera.project_ray_origin(ekran)
	var d := kamera.project_ray_normal(ekran)
	var aday: Array = []
	if _rihtim_isaret.visible:
		aday.append([_rihtim_isaret.position, _rihtim_isaret.position + Vector3(0, 4, 0), 26.0, {"tur": "rihtim", "no": 0}, 0.5])
	for g in gemiler.values():
		var gv := g as GemiGorsel
		aday.append([gv.to_global(Vector3(0, 6, -42)), gv.to_global(Vector3(0, 5, 44)), 11.0, {"tur": "gemi", "gemi": gv.gemi}, 1.0])
	var vz := vinc.position.z
	aday.append([Vector3(-20, 24, vz), Vector3(6, 27, vz), 9.0, {"tur": "vinc"}, 0.9])
	aday.append([Vector3(-12, 5, vz), Vector3(-12, 20, vz), 8.0, {"tur": "vinc"}, 0.9])
	aday.append([Vector3(-6, 44, vz), Vector3(-6, 28, vz), 6.0, {"tur": "vinc"}, 0.9])
	var kp := vinc.kepce_yeri()
	aday.append([kp, kp + Vector3(0, 3, 0), 5.0, {"tur": "vinc"}, 0.6])
	var s: Dictionary = Veri.harita["silo"]
	aday.append([Vector3(s["x"] - 28, 16, s["z"]), Vector3(s["x"] + 34, 16, s["z"]), 17.0, {"tur": "silo"}, 1.1])
	for k in _kamyonlar.values():
		var kg := k as KamyonGorsel
		aday.append([kg.position + Vector3(0, 2, 0), kg._dorse.to_global(Vector3(0, 2, -7)), 4.5, {"tur": "kamyon", "kamyon": kg.kamyon}, 0.8])
	var iyi := {}
	var puan := 1.0
	for a in aday:
		var q := Geometry3D.get_closest_points_between_segments(o, o + d * 3000.0, a[0], a[1])
		var p: float = q[0].distance_to(q[1]) / a[2]
		if p < 1.0 and p * a[4] < puan:
			puan = p * a[4]
			iyi = a[3]
	if iyi.is_empty():
		var z := kamera.zemin_noktasi(ekran)
		for b in Veri.harita["bolgeler"]:
			if not b["acik"] and Vector2(z.x - b["x"], z.z - b["z"]).length() < float(b["yaricap"]):
				return {"tur": "bolge", "bolge": b}
	return iyi


func kalite(golge: bool, olcek: float) -> void:
	golge_acik = golge
	gunes.shadow_enabled = golge
	get_viewport().scaling_3d_scale = olcek
