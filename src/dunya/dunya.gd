class_name Dunya
extends Node3D
## 3D dunyayi kurar ve benzetim durumunu gorsellere yansitir.

const SABIT := ["bolge_dokme", "bolge_idare", "dalgakiran", "kiyi", "tepeler", "tepe_agaclari",
	"sehir_bati", "sehir_guney", "sehir_guney2"]
const GOLGESIZ := ["tepeler", "tepe_agaclari", "sehir_guney", "sehir_guney2", "kiyi"]

signal yapi_degisti

var sim: LimanSim
var kamera: LimanKamera
var gemiler := {}          ## no -> GemiGorsel
var vinc: VincGorsel
var vinc2: Vinc2Gorsel
var yukleyici: YukleyiciGorsel
var vinc_b: VincGorsel        ## 1. rihtimin ikinci vinci
var kont: KonteynerGorsel     ## konteyner terminali; kurulunca olusur
var sivi: SiviGorsel          ## sivi terminali
var derin: DerinGorsel        ## derin su rihtimi
var fabrika: FabrikaGorsel    ## yem fabrikasi
var yolcu: YolcuGorsel        ## yolcu terminali
var ray: DemiryoluGorsel      ## demiryolu istasyonu
var bant: BantGorsel
var silo: SiloGorsel
var cevre: Cevre
var gunes: DirectionalLight3D
var ortam: Environment

var _kademe := {}            ## "kapi_1" -> seviye gelince gorunen parca
var _kademe_hazir := false
var _calisma := {}           ## gelistirme -> suren calismanin gorseli
var _kok := {}               ## blok -> icindeki hareketli parcalarin dugumu; kendi yerine tasinmistir
var _kamyonlar := {}
var _su: ShaderMaterial
var _zemin_m: ShaderMaterial
var _zemin_ag: Dictionary
var _su_kapak := {}          ## rihtim -> deligi kapatan su
var _su_uc := {}
var _rihtim_isaret: Array[Node3D] = []
var _rihtim_m: StandardMaterial3D
var _bolge := {}            ## id -> {"bos": Node3D, "dolu": Node3D ya da null}
var _insaat := {}           ## id -> InsaatGorsel
var _ofis: MeshInstance3D
var _yapi_iz := ""
var _gelisim := {}          ## id -> gosterilen seviye
var _secim: Node3D
var _secim_m: StandardMaterial3D
var _bariyer: Array = [[], [], []]
var _bariyer_a: Array = [[], [], []]   ## acilma orani, 0 kapali, 1 acik
var _tarti: Array[Label3D] = []
var _yagmur_m: ShaderMaterial
var _yagmur_r: ColorRect
var _sis := 0.0
var _hat := ""
var _t := 0.0
var golge_acik := true
var _simsek := 0.0                ## 1: simsek yeni cakti, soner
var _simsek_t := 6.0

signal simsek_cakti
signal fisek_patladi


func kur(s: LimanSim) -> void:
	sim = s
	var h: Dictionary = Veri.harita
	for ad: String in h["bloklar"]:
		_kok[ad] = Node3D.new()
		_kok[ad].transform = Veri.blok_t(ad)
		add_child(_kok[ad])
	_ortam_kur()
	for ad in SABIT:
		var a := Malzeme.aglar(ad)
		for k in a:
			Malzeme.ornek(a[k], self, null, not (ad in GOLGESIZ))
	_zemin_kur()
	_su_kur()
	_isiklar_kur(self, "dokme")
	for b in h["bolgeler"]:
		if not b["acik"]:
			_bos_arsa_kur(b)
	_ofis = Malzeme.ornek(Malzeme.aglar("ekler")["ofis"], _kok["bati"])
	_ofis.position = Vector3(h["ekler"]["ofis"]["x"], 0, h["ekler"]["ofis"]["z"])
	vinc = VincGorsel.new()
	_kok["bati"].add_child(vinc)
	vinc.kur(h, Veri.yukler["misir"])
	bant = BantGorsel.new()
	_kok["bati"].add_child(bant)
	bant.kur(h)
	var ka := Malzeme.aglar("kademe")
	for ad: String in ka:
		var ky: Array = sim.gl.tanim[ad.get_slice("_", 0)]["yer"]
		_kademe[ad] = Malzeme.ornek(ka[ad], _kok[Veri.blok(ky[0], ky[2])])
		_kademe[ad].visible = false
	var tb := VincGorsel.pano_yap(_kademe["acente_1"])
	tb.text = Tema.buyuk(tr(sim.gl.tanim["acente"]["ad"]))
	tb.font_size = 52
	tb.modulate = Color(0.12, 0.30, 0.50)
	tb.position = Vector3(232, 12.9, 89.28)
	silo = SiloGorsel.new()
	_kok["bati"].add_child(silo)
	silo.kur(h)
	cevre = Cevre.new()
	add_child(cevre)
	cevre.kur(h)
	kamera = LimanKamera.new()
	add_child(kamera)
	kamera.kur(h["kamera"], bas_kamera())
	kamera.current = true
	_rihtim_kur(h["rihtimlar"])
	_kantar_kur(0, h["kamyon_yolu"], -38.0, _kok["bati"])
	_yagmur_kur()
	sim.kepce_bosaldi.connect(func(n: int, v: int) -> void:
		if n == 0:
			(vinc if v == 0 or vinc_b == null else vinc_b).tozlan()
		elif vinc2:
			vinc2.tozlan())
	_yapilar()


# ------------------------------------------------------------------ kurulum
func _ortam_kur() -> void:
	ortam = Environment.new()
	ortam.background_mode = Environment.BG_COLOR
	ortam.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	ortam.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	ortam.tonemap_white = 3.0
	ortam.tonemap_exposure = 0.92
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
	_zemin_m = m
	m.set_shader_parameter("detay", load("res://assets/dokular/zemin_detay.png"))
	m.set_shader_parameter("golge_harita", load(Veri.kaynak("res://assets/dokular/zemin_golge.png")))
	var a: Array = Veri.uretim["golge_alani"]
	m.set_shader_parameter("golge_alani", Vector3(a[0], a[1], a[2]))
	_zemin_ag = Malzeme.aglar("zemin")
	Malzeme.ornek(_zemin_ag["ana"], self, m, false)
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
	_su.set_shader_parameter("kiyi", load(Veri.kaynak("res://assets/dokular/kiyi.png")))
	var renk: Array = Veri.liman_bilgi.get("su", [])
	for i in renk.size():
		_su.set_shader_parameter(["derin", "orta", "sig"][i], Color(renk[i]))
	var a: Array = Veri.uretim["kiyi_alani"]
	_su.set_shader_parameter("kiyi_alani", Vector3(a[0], a[1], a[2]))
	# Bagli geminin acik ambarlarindan deniz gorunmesin diye su, rihtimlarda delikli kurulur;
	# delik gemi yokken ayri bir parcayla kapanir.
	var su := [Rect2(-2300, -2300, 4600, 2600)]
	for n: int in [Ihracat.RIHTIM, 0, 1]:
		var r: Dictionary = Veri.harita["rihtimlar"][n]
		var kok: Node3D = _kok[Veri.RIHTIM_BLOK[n]]
		var delik := Rect2(float(r["x"]) - 5.6, float(r["z"]) - 30.0, 11.2, 60.0)
		_su_kapak[n] = _su_parca(delik, kok)
		# kisa gemide ambarin onu ve arkasi suyla kapanir
		_su_uc[n] = [_su_parca(Rect2(delik.position, Vector2(delik.size.x, 1.0)), kok), _su_parca(Rect2(delik.position, Vector2(delik.size.x, 1.0)), kok)]
		var q := Veri.yer_alan([delik.position.x, delik.position.y, delik.end.x, delik.end.y], Veri.RIHTIM_BLOK[n])
		var d := Rect2(q[0], q[1], q[2] - q[0], q[3] - q[1])
		var yeni := []
		for p: Rect2 in su:
			if not p.intersects(d):
				yeni.append(p)
				continue
			for k: Rect2 in [Rect2(p.position, Vector2(d.position.x - p.position.x, p.size.y)), Rect2(d.end.x, p.position.y, p.end.x - d.end.x, p.size.y),
					Rect2(d.position.x, p.position.y, d.size.x, d.position.y - p.position.y), Rect2(d.position.x, d.end.y, d.size.x, p.end.y - d.end.y)]:
				if k.size.x > 0.01 and k.size.y > 0.01:
					yeni.append(k)
		su = yeni
	for p: Rect2 in su:
		_su_parca(p, self)


func _su_parca(r: Rect2, kok: Node3D) -> MeshInstance3D:
	r = r.grow(0.05)
	var p := PlaneMesh.new()
	p.size = r.size
	var o := Malzeme.ornek(p, kok, _su, false)
	o.position = Vector3(r.get_center().x, Veri.harita["su_y"], r.get_center().y)
	return o


## Bir bolgenin lambalari; kurulmamis bolgelerinki kendi dugumuyle birlikte gizlenir.
func _isiklar_kur(kok: Node3D, bolge: String) -> void:
	var u: Dictionary = Veri.uretim
	_isik_grubu(kok, u["lambalar"].get(bolge, []), 3.6, 19.0, Color(1.0, 0.70, 0.38), 0.9, 0.62)
	_isik_grubu(kok, u["projektorler"].get(bolge, []), 7.0, 62.0, Color(1.0, 0.82, 0.58), 0.95, 0.62)


func _isik_grubu(kok: Node3D, yerler: Array, hale: float, havuz: float, renk: Color, s1: float, s2: float) -> void:
	if yerler.is_empty():
		return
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
		kok.add_child(o)


# ------------------------------------------------------------------ arsalar ve kurulan yapilar
func _bos_arsa_kur(b: Dictionary) -> void:
	var id: String = b["id"]
	var k := Node3D.new()
	add_child(k)
	_bolge[id] = {"bos": k, "dolu": null, "zemin": null}
	if ResourceLoader.exists("res://assets/modeller/bos_%s.glb" % id):
		var a := Malzeme.aglar("bos_" + id)
		for ad in a:
			Malzeme.ornek(a[ad], k)
	if _zemin_ag.has(id + "_bos"):
		_bolge[id]["zemin"] = Malzeme.ornek(_zemin_ag[id + "_bos"], self, _zemin_m, false)
	_isiklar_kur(k, "bos_" + id)
	if b.has("tabela"):
		var yaw := deg_to_rad(h_yon())
		var on := Vector3(sin(yaw), 0, cos(yaw))
		for q in [[tr(b["ad"]), 0.5, 76, Color(1, 1, 1)], [tr("TABELA_ALT"), -0.75, 52, Color(1.0, 0.82, 0.35)]]:
			var l := Label3D.new()
			l.text = q[0]
			l.font = Tema.kalin()
			l.font_size = q[2]
			l.pixel_size = 0.0125
			l.outline_size = 0
			l.modulate = q[3]
			l.rotation.y = yaw
			l.position = Veri.blok_t(Veri.BOLGE_BLOK[id]) * Vector3(b["tabela"][0], 4.45 + q[1], b["tabela"][1]) + on * 0.42
			var en := Tema.kalin().get_string_size(q[0], HORIZONTAL_ALIGNMENT_LEFT, -1, q[2]).x * l.pixel_size
			if en > 8.2:
				l.pixel_size *= 8.2 / en
			l.double_sided = false
			k.add_child(l)


## Kurulmus bolgenin yapilarini ilk gerektiginde yukler.
func _dolu_kur(id: String) -> void:
	var k := Node3D.new()
	add_child(k)
	var a := Malzeme.aglar("bolge_" + id)
	for ad in a:
		Malzeme.ornek(a[ad], k)
	if _zemin_ag.has(id + "_dolu"):
		Malzeme.ornek(_zemin_ag[id + "_dolu"], k, _zemin_m, false)
	_isiklar_kur(k, id)
	_bolge[id]["dolu"] = k
	# sabit modeller yerinde kaydedilmistir; hareketli parcalar bloguyla tasinir
	k = _kok[Veri.BOLGE_BLOK[id]]
	if id == "sivi":
		sivi = SiviGorsel.new()
		k.add_child(sivi)
		sivi.kur(sim)
		_kantar_kur(2, Veri.harita["kamyon_yolu_3"], -121.0, k)
	elif id == "demiryolu":
		ray = DemiryoluGorsel.new()
		k.add_child(ray)
		ray.kur(sim)
	elif id == "derin_su":
		derin = DerinGorsel.new()
		k.add_child(derin)
		derin.kur(sim)
	elif id == "kuzey":
		fabrika = FabrikaGorsel.new()
		k.add_child(fabrika)
		fabrika.kur(sim)
	elif id == "ihracat":
		yukleyici = YukleyiciGorsel.new()
		k.add_child(yukleyici)
		yukleyici.kur(Veri.harita)
	elif id == "yolcu":
		yolcu = YolcuGorsel.new()
		k.add_child(yolcu)
		yolcu.kur(sim)
	elif id == "rihtim2":
		vinc2 = Vinc2Gorsel.new()
		k.add_child(vinc2)
		vinc2.kur(Veri.harita, Veri.yukler["misir"])
		_kantar_kur(1, Veri.harita["kamyon_yolu_2"], 240.6, k)
	elif id == "konteyner":
		Malzeme.ornek(_zemin_ag["konteyner_ek"], k, _zemin_m, false).position.y = 0.06
		kont = KonteynerGorsel.new()
		k.add_child(kont)
		kont.kur(sim)
		for u in ["sts", "istifci", "cekici", "kapi"]:
			kont.gelisim(u, sim.gl.gorunum(u) if u != "kapi" else mini(sim.gl.seviye[u], 1), sim.gl.seviye[u], false)


## Benzetimdeki kurulu/insaat durumunu sahneye yansitir; degisiklik yoksa hicbir sey yapmaz.
func _yapilar() -> void:
	var iz := "%s|%s%s%s%s%s%s%s%s|%d|%d" % [sim.gl.insaat.keys(), sim.ihracat.acik, sim.iskeleler[1].acik, sim.konteyner.acik, sim.sivi.acik, sim.demiryolu.acik, sim.derin.acik, sim.fabrika.acik, sim.yolcu.acik, sim.silolar.size() + 10 * sim.hatlar[0].agiz, sim.gl.seviye["mudur"]]
	if iz == _yapi_iz:
		return
	_yapi_iz = iz
	var acik := {"dokme": true, "ihracat": sim.ihracat.acik, "rihtim2": sim.iskeleler[1].acik, "konteyner": sim.konteyner.acik, "sivi": sim.sivi.acik, "demiryolu": sim.demiryolu.acik, "derin_su": sim.derin.acik, "kuzey": sim.fabrika.acik, "yolcu": sim.yolcu.acik}
	for b in Veri.harita["bolgeler"]:
		var id: String = b["id"]
		if not _bolge.has(id):
			continue
		var a: bool = acik.get(id, false)
		if a and _bolge[id]["dolu"] == null:
			_dolu_kur(id)
		_bolge[id]["bos"].visible = not a and not sim.gl.insaat.has(b.get("gelistirme", id))
		if _bolge[id]["zemin"]:
			_bolge[id]["zemin"].visible = not a
	_ofis.visible = sim.gl.seviye["mudur"] > 0
	for id in _insaat.keys():
		if not sim.gl.insaat.has(id):
			_insaat[id].queue_free()
			_insaat.erase(id)
	for id in sim.gl.insaat:
		if _insaat.has(id) or not InsaatGorsel.var_mi(id) or (not id in ["silo", "tank"] and sim.gl.seviye[id] > 0):
			continue
		var g := InsaatGorsel.new()
		var blok := "guney"
		for b in Veri.harita["bolgeler"]:
			if b.get("gelistirme", "") == id:
				blok = Veri.BOLGE_BLOK[b["id"]]
		if id in ["silo", "vinc1b", "mudur", "dolum", "tank"]:
			blok = "bati"
		_kok[blok].add_child(g)
		g.kur(id, sim)
		_insaat[id] = g
	cevre.bolge_acik(acik)
	_kurulu_haritasi(acik)
	yapi_degisti.emit()


## Gelistirme seviyelerini gorunume yansitir; oyun sirasinda alinanlar kutlanir.
func _gelisimler() -> void:
	# seviye seviye eklenen kucuk yapilar: <gelistirme>_<seviye>
	for ad: String in _kademe:
		var o: MeshInstance3D = _kademe[ad]
		var gor: bool = sim.gl.seviye[ad.get_slice("_", 0)] >= int(ad.get_slice("_", 1))
		if gor and not o.visible and _kademe_hazir:
			var kt := create_tween()
			o.scale = Vector3(1, 0.02, 1)
			kt.tween_property(o, "scale:y", 1.0, 0.9).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		o.visible = gor
	_kademe_hazir = true
	if sim.iskeleler[0].vincler.size() > 1 and vinc_b == null:
		vinc_b = VincGorsel.new()
		vinc_b.no = 1
		_kok["bati"].add_child(vinc_b)
		vinc_b.kur(Veri.harita, Veri.yukler["misir"])
		_gelisim.erase("vinc1")
	for id in ["ihracat", "vinc1", "bant", "vinc2", "romorkor", "refakat", "sts", "istifci", "cekici", "kapi", "pompa", "boru", "kamyon3", "lokomotif", "istasyon", "dvinc", "fhat", "fpaket", "ysalon", "ycarsi"]:
		var sv: int = sim.gl.seviye[id]
		if _gelisim.get(id, -1) == sv or (id == "vinc2" and vinc2 == null) or (kont == null and id in ["sts", "istifci", "cekici", "kapi"]) \
				or (sivi == null and id in ["pompa", "boru", "kamyon3"]) or (ray == null and id in ["lokomotif", "istasyon"]) or (id == "dvinc" and derin == null) or (id in ["fhat", "fpaket"] and fabrika == null) or (id in ["ysalon", "ycarsi"] and yolcu == null):
			continue
		var yeni: bool = _gelisim.has(id)
		_gelisim[id] = sv
		var k := sim.gl.gorunum(id) if id != "kapi" else mini(sv, 1)
		match id:
			"ihracat":
				if yeni and yukleyici:
					VincGorsel.kutla(yukleyici, yukleyici.position + Vector3(4, 10, 0), 16.0)
			"vinc1":
				for v in [vinc, vinc_b]:
					if v:
						v.gelisim(k, sv + 1)
						if yeni:
							VincGorsel.kutla(v, v.position + Vector3(-8, 20, 0), 26.0)
			"vinc2":
				vinc2.gelisim(k, sv + 1)
				if yeni:
					VincGorsel.kutla(vinc2.get_child(0), vinc2.merkez() + Vector3(0, 14, 0), 18.0)
			"bant":
				bant.gelisim(k)
				if yeni:
					VincGorsel.kutla(self, Vector3(-20, 10, -176), 36.0)
			"romorkor":
				cevre.filo.gelisim(k, sv)
			"refakat":
				cevre.filo.refakat(sv > 0)
				if yeni and sv > 0:
					VincGorsel.kutla(cevre.filo.tek[3]["n"], cevre.filo.tek[3]["n"].position + Vector3(0, 6, 0), 12.0, true)
			"sts", "istifci", "cekici", "kapi":
				kont.gelisim(id, k, sv, yeni)
			"pompa", "boru", "kamyon3":
				sivi.gelisim(id, k, sv, yeni)
			"dvinc":
				derin.gelisim(k, sv + 1, yeni)
			"fhat", "fpaket":
				fabrika.gelisim(id, k, yeni)
			"ysalon", "ycarsi":
				yolcu.gelisim(id, k, yeni)
			"lokomotif", "istasyon":
				ray.gelisim(id, k, sv, yeni)


## Sahnesi olmayan butun gelistirmelerde calisma halkasi ve kivilcimlar.
func _calismalar(dt: float) -> void:
	for id in sim.gl.insaat:
		if not _calisma.has(id) and not _insaat.has(id):
			var y: Array = sim.gl.tanim[id]["yer"]
			var c := CalismaGorsel.new()
			add_child(c)
			c.kur(Veri.yer(Vector3(y[0], 0, y[2])), clampf(float(y[3]) * 0.045, 6.0, 13.0))
			_calisma[id] = c
	for id in _calisma.keys():
		if not is_instance_valid(_calisma[id]):
			_calisma.erase(id)
			continue
		if not sim.gl.insaat.has(id) and _calisma[id]._biten < 0.0:
			_calisma[id].bitir()
		_calisma[id].guncelle(dt)


## Buyuk bir tesis acilinca ustunde birkac havai fisek patlar.
func havai_fisek(yer: Vector3) -> void:
	for i in 6:
		get_tree().create_timer(0.2 + i * 0.45).timeout.connect(func() -> void:
			var r: Color = Konfeti.RENK[i % Konfeti.RENK.size()]
			var p := VincGorsel.isilti_yap(r, 56, 3.6)
			p.one_shot = true
			p.explosiveness = 1.0
			p.lifetime = 1.7
			p.emission_sphere_radius = 0.4
			p.direction = Vector3.UP
			p.spread = 180.0
			p.initial_velocity_min = 17.0
			p.initial_velocity_max = 25.0
			p.damping_min = 9.0
			p.damping_max = 12.0
			p.gravity = Vector3(0, -7, 0)
			add_child(p)
			p.position = yer + Vector3(randf_range(-30, 30), randf_range(22, 42), randf_range(-24, 24))
			p.emitting = true
			fisek_patladi.emit()
			get_tree().create_timer(2.2).timeout.connect(p.queue_free))


## Zemin golgesinde hangi yapilarin var sayilacagi: kucuk bir maske dokusu.
func _kurulu_haritasi(acik: Dictionary) -> void:
	var n := 180
	var a: Array = Veri.uretim["golge_alani"]
	var im := Image.create(n, n, false, Image.FORMAT_L8)
	im.fill(Color.WHITE)
	var boya := func(r: Array, pay: float) -> void:
		var x0 := int(floorf((r[0] - pay - a[0]) / a[2] * n))
		var z0 := int(floorf((r[1] - pay - a[1]) / a[2] * n))
		var x1 := int(ceilf((r[2] + pay - a[0]) / a[2] * n))
		var z1 := int(ceilf((r[3] + pay - a[1]) / a[2] * n))
		im.fill_rect(Rect2i(x0, z0, x1 - x0, z1 - z0), Color.BLACK)
	for b in Veri.harita["bolgeler"]:
		if not acik.get(b["id"], false) and not sim.gl.insaat.has(b.get("gelistirme", "")):
			for r in b["alan"]:
				boya.call(Veri.yer_alan(r, Veri.BOLGE_BLOK[b["id"]]), 6.0)
	var s: Dictionary = Veri.harita["silo"]
	var sa: Array = Veri.harita["ekler"]["silo_alani"]
	var k := sim.silolar.size()
	if k < int(s["sutun"]):
		boya.call(Veri.yer_alan([sa[0], sa[1], SiloGorsel.silo_x(Veri.harita, k) + s["ara"] * 0.5, sa[3]], "bati"), 0.0)
	if sim.hatlar[0].agiz < 2:
		boya.call(Veri.yer_alan(Veri.harita["ekler"]["agiz_1"]["alan"], "bati"), 0.0)
	if sim.gl.seviye["mudur"] < 1:
		boya.call(Veri.yer_alan(Veri.harita["ekler"]["ofis"]["alan"], "bati"), 0.0)
	_zemin_m.set_shader_parameter("kurulu", ImageTexture.create_from_image(im))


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


func _rihtim_kur(rl: Array) -> void:
	_rihtim_m = _parlak(Color(0.30, 0.78, 1.0, 0.95))
	var im := _parlak(Color(0.25, 0.7, 1.0, 0.16))
	for r in rl:
		var bt := Veri.blok_t(Veri.RIHTIM_BLOK[_rihtim_isaret.size()])
		var k := _kose_isareti(r["en"], r["boy"], 11, 0.9, _rihtim_m)
		add_child(k)
		k.position = bt * Vector3(r["x"] + r["isaret_dx"], Veri.harita["su_y"] + 0.5, r["z"])
		k.rotation.y = deg_to_rad(r["yaw"]) + bt.basis.get_euler().y
		var ic := PlaneMesh.new()
		ic.size = Vector2(r["en"], r["boy"])
		var o := Malzeme.ornek(ic, k, im, false)
		o.position.y = -0.1
		k.visible = false
		_rihtim_isaret.append(k)
	_secim_m = _parlak(Color(0.32, 0.80, 1.0, 0.9))
	_secim = _kose_isareti(21, 106, 10, 0.7, _secim_m)
	_secim.visible = false
	add_child(_secim)


func _kantar_kur(no: int, k: Dictionary, kulube_x: float, kok: Node3D) -> void:
	for i in 2:
		var b := Malzeme.ornek(Malzeme.aglar("bariyer")["bariyer"], kok)
		if k.has("bariyer"):
			var q: Array = k["bariyer"][i]
			b.position = Vector3(q[0], 1.15, q[1])
			b.rotation.y = q[2]
		else:
			var y: Array = k["kantar_giris" if i == 0 else "kantar_cikis"]
			b.position = Vector3(y[0] + (2.3 if i == 0 else -2.3), 1.15, y[1] + (-9.4 if i == 0 else 9.4))
			b.rotation.y = PI if i == 0 else 0.0
		# ayak yerde kalir, yalniz kol kalkar
		var d := Malzeme.ornek(Malzeme.aglar("bariyer")["direk"], kok)
		d.position = b.position
		d.rotation.y = b.rotation.y
		_bariyer[no].append(b)
		_bariyer_a[no].append(0.0)
	var t := Label3D.new()
	t.font = Tema.kalin()
	t.font_size = 80
	t.pixel_size = 0.0125
	t.modulate = Color(0.45, 1.0, 0.5)
	t.outline_size = 0
	t.position = Vector3(kulube_x, 4.8, k["kantar_cikis"][1] + 3.8)
	t.text = "0,0 t"
	kok.add_child(t)
	_tarti.append(t)


func _yagmur_kur() -> void:
	var c := CanvasLayer.new()
	c.layer = 0
	add_child(c)
	_yagmur_r = ColorRect.new()
	_yagmur_r.set_anchors_preset(Control.PRESET_FULL_RECT)
	_yagmur_r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_yagmur_m = Malzeme.golgeli("yagmur")
	_yagmur_m.set_shader_parameter("tur", {"kar": 1, "kum": 2}.get(Veri.yagis(), 0))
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
			y.saha = sim.konteyner
			y.kur(g, Veri.harita, Veri.yukler[g.yuk])
			gemiler[g.no] = y
	for no in gemiler.keys():
		var y: GemiGorsel = gemiler[no]
		if y.gemi.durum == Gemi.Durum.GITTI:
			y.queue_free()
			gemiler.erase(no)
		else:
			y.guncelle(dt, sim_dt)
	_yapilar()
	_gelisimler()
	for id in _insaat:
		_insaat[id].guncelle(sim.gl.ilerleme(id), sim_dt)
	_calismalar(dt)
	for n: int in _su_kapak:
		var rg := sim.rihtimdaki_gemi(n)
		var gg: GemiGorsel = gemiler.get(rg.no) if rg else null
		_su_kapak[n].visible = rg == null or not rg.rihtimda()
		var bos: float = 30.0 - [7.6, 17.6, 30.0][rg.ambar_say() - 1] if rg else 0.0
		for j in 2:
			var u: MeshInstance3D = _su_uc[n][j]
			u.visible = not _su_kapak[n].visible and bos > 0.1
			if u.visible:
				u.scale.z = bos
				u.position.z = float(Veri.harita["rihtimlar"][n]["z"]) + (30.0 - bos * 0.5) * (1.0 if j == 0 else -1.0)
		if n >= sim.iskeleler.size():
			continue
		var isk := sim.iskeleler[n]
		var v: Variant = vinc if n == 0 else vinc2
		if v == null:
			continue
		for w in ([v, vinc_b] if n == 0 and vinc_b else [v]):
			if isk.hat_yuk != "" and isk.kepcede() <= 0.0:
				w.boya(isk.hat_yuk, Veri.yukler[isk.hat_yuk])
			elif rg:
				w.boya(rg.yuk, Veri.yukler[rg.yuk])
			if sim_dt > 0.0:
				w.guncelle(isk, gg, sim_dt)
	var hy := sim.iskeleler[0].hat_yuk
	if yukleyici:
		var ig := sim.rihtimdaki_gemi(Ihracat.RIHTIM)
		if ig:
			yukleyici.boya(ig.yuk)
		yukleyici.guncelle(sim.ihracat, gemiler.get(ig.no) if ig else null, sim_dt)
	if hy != "" and hy != _hat:
		_hat = hy
		bant.boya(Veri.yukler[_hat])
	bant.guncelle(sim, vinc.position.z, vinc_b.position.z if vinc_b else 0.0)
	silo.guncelle(sim, sim_dt)
	cevre.guncelle(sim, gemiler, dt, sim_dt)
	_kamyon_guncelle(sim_dt)
	if kont:
		kont.guncelle(sim_dt)
	if sivi:
		sivi.guncelle(gemiler.get(sim.rihtimdaki_gemi(3).no) if sim.rihtimdaki_gemi(3) else null, sim_dt)
	if derin:
		derin.guncelle(gemiler.get(sim.rihtimdaki_gemi(4).no) if sim.rihtimdaki_gemi(4) else null, sim_dt)
	if ray:
		ray.guncelle(sim_dt)
	if fabrika:
		fabrika.guncelle(sim_dt)
	if yolcu:
		yolcu.guncelle(sim_dt)
	_hava_guncelle(dt)
	_isaret_guncelle()


func _kamyon_guncelle(dt: float) -> void:
	var var_olan := {}
	for h in sim.hatlar:
		var acik := [false, false]
		for k in h.kamyonlar:
			var_olan[k.no] = true
			if not _kamyonlar.has(k.no):
				var y := KamyonGorsel.new()
				add_child(y)
				y.kur(k, sim.gl.gorunum("kamyon%d" % (h.no + 1)), h.no == 2)
				_kamyonlar[k.no] = y
			_kamyonlar[k.no].guncelle(h.yol)
			if k.durum == Kamyon.Durum.DOLUMA and k.s < h.s_tarti1 + 24.0:
				acik[0] = true
			elif k.durum == Kamyon.Durum.GIDIYOR and k.s < h.s_tarti2 + 24.0:
				acik[1] = true
			if k.durum == Kamyon.Durum.TARTI_DOLU and h.no < _tarti.size():
				_tarti[h.no].text = Tema.sayi(k.ton * minf(k.t / 0.7, 1.0), 1) + " t"
		for i in _bariyer[h.no].size():
			var a: float = move_toward(_bariyer_a[h.no][i], 1.0 if acik[i] else 0.0, dt / 0.9)
			_bariyer_a[h.no][i] = a
			_bariyer[h.no][i].rotation.z = deg_to_rad(84.0) * smoothstep(0.0, 1.0, a)
	for no in _kamyonlar.keys():
		if not var_olan.has(no):
			_kamyonlar[no].queue_free()
			_kamyonlar.erase(no)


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
	# firtinada arada bir, tek ve yumusak bir parlama
	_simsek = move_toward(_simsek, 0.0, dt * 2.2)
	if sim.olaylar.firtina:
		_simsek_t -= dt
		if _simsek_t <= 0.0:
			_simsek_t = randf_range(9.0, 20.0)
			_simsek = 1.0
			simsek_cakti.emit()
	if _simsek > 0.0:
		var pr := _simsek * _simsek
		ortam.ambient_light_energy += pr * 0.7
		ortam.ambient_light_color = ortam.ambient_light_color.lerp(Color(0.80, 0.88, 1.0), pr * 0.6)
		sis = sis.lerp(Color(0.72, 0.80, 0.95), pr * 0.45)
	_sis = move_toward(_sis, 1.0 if sim.olaylar.sis else 0.0, dt * 0.35)
	sis = sis.lerp(kap * 1.08, _sis * 0.85)
	if Veri.yagis() == "kum":
		sis = sis.lerp(Color(0.80, 0.62, 0.40) * lerpf(1.0, 0.35, gece), sim.yagmur * 0.8)
	ortam.background_color = sis
	ortam.fog_light_color = sis
	ortam.fog_depth_begin = lerpf(kamera.uzaklik * 1.02 + 60.0, kamera.uzaklik * 0.6, _sis)
	ortam.fog_depth_end = lerpf(kamera.uzaklik * 1.6 + lerpf(1150.0, 620.0, sim.yagmur), kamera.uzaklik * 1.35 + 90.0, _sis)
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
	var su_yagis := sim.yagmur if Veri.yagis() == "yagmur" else 0.0
	RenderingServer.global_shader_parameter_set("islak", su_yagis)
	RenderingServer.global_shader_parameter_set("gun_isigi", (gr * gc * 0.8 + gok * 0.35).clamp())
	RenderingServer.global_shader_parameter_set("gok_rengi", gok.lerp(kap, bul))
	_su.set_shader_parameter("yagmur", su_yagis)
	_su.set_shader_parameter("gunes_yon", gunes.basis.z)
	var pr2 := gunes.light_color * gunes.light_energy
	_su.set_shader_parameter("gunes_renk", Vector3(pr2.r, pr2.g, pr2.b))
	_su.set_shader_parameter("ruzgar", sim.ruzgar)
	_yagmur_r.visible = sim.yagmur > 0.02
	if _yagmur_r.visible:
		var b2 := get_viewport().get_visible_rect().size
		_yagmur_m.set_shader_parameter("guc", sim.yagmur)
		_yagmur_m.set_shader_parameter("oran", b2.x / b2.y)
	for n in get_tree().get_nodes_in_group("gece_isigi"):
		n.visible = gece > 0.25


func _isaret_guncelle() -> void:
	_rihtim_m.albedo_color.a = 0.65 + 0.35 * sin(_t * 5.0)
	for k in _rihtim_isaret:
		k.scale = Vector3.ONE * (1.0 + 0.02 * sin(_t * 5.0))


func rihtim_goster(n: int, ac: bool) -> void:
	_rihtim_isaret[n].visible = ac


func rihtim_acik(n: int) -> bool:
	return _rihtim_isaret[n].visible


func rihtim_yeri(n: int) -> Vector3:
	return _rihtim_isaret[n].position


func h_yon() -> float:
	return Veri.harita["kamera"]["yon"]


func bas_kamera() -> Dictionary:
	return Veri.harita["kamera"]["baslangic_4" if sim.sivi.acik else ("baslangic_3" if sim.konteyner.acik else ("baslangic_2" if sim.iskeleler[1].acik else "baslangic"))]


## Bozulan arac ya da tesisin yeri (Olaylar.bozuk anahtari).
func bozuk_yeri(ne: String) -> Vector3:
	return Veri.yer(_bozuk(ne))


func _bozuk(ne: String) -> Vector3:
	if ne.begins_with("mak"):
		var m: Dictionary = sim.konteyner.makine[int(ne.trim_prefix("mak"))]
		return Vector3(m["x"], 0, m["z"])
	if ne.begins_with("cek"):
		for c in sim.konteyner.cekiciler:
			if c["no"] == int(ne.trim_prefix("cek")):
				var y := sim.konteyner.halka.konum(c["s"])
				return Vector3(y.x, 0, y.y)
	if ne == "tren":
		for id in sim.demiryolu.katar:
			var t: Dictionary = sim.demiryolu.katar[id]
			if t["durum"] == 2:
				return Vector3(t["x"], 0, float(Veri.harita["demiryolu"]["ray_z"][id]))
	if ne == "kantar":
		var h := sim.hatlar[0]
		var y := h.yol.konum(h.s_tarti1)
		return Vector3(y.x, 0, y.y)
	return Vector3(2, 0, -150)


func vinc_yeri(n: int) -> Vector3:
	if n == 2 and kont:
		return kont.vinc_yeri()
	if n == 3:
		return Veri.yer(Vector3(-140, 0, -112))
	if n == 4 and derin:
		return Veri.blok_t("derin") * derin.vinc_yeri()
	if n == Ihracat.RIHTIM and yukleyici:
		return yukleyici.global_position
	return vinc.global_position if n == 0 or vinc2 == null else Veri.blok_t("dogu") * vinc2.merkez()


func insaat_gorsel(id: String) -> InsaatGorsel:
	return _insaat.get(id)


func kamyon_gorsel(no: int) -> KamyonGorsel:
	return _kamyonlar.get(no)


func secim_goster(g: GemiGorsel) -> void:
	_secim.visible = g != null
	if g:
		_secim.position = Vector3(g.position.x, Veri.harita["su_y"] + 0.45, g.position.z)
		_secim.rotation.y = g.rotation.y
		_secim.scale = Vector3(g.yari.x / 8.4, 1, g.yari.y / 49.0)


## Ekran noktasina en yakin secilebilir nesne: {tur, ...} ya da bos.
func sec(ekran: Vector2) -> Dictionary:
	var o := kamera.project_ray_origin(ekran)
	var d := kamera.project_ray_normal(ekran)
	var aday: Array = []
	for i in _rihtim_isaret.size():
		var ri := _rihtim_isaret[i]
		if ri.visible:
			aday.append([ri.to_global(Vector3(0, 0, -34)), ri.to_global(Vector3(0, 0, 34)), 17.0, {"tur": "rihtim", "no": i}, 0.5])
	for g in gemiler.values():
		var gv := g as GemiGorsel
		aday.append([gv.to_global(Vector3(0, 6, 7.0 - gv.yari.y)), gv.to_global(Vector3(0, 5, gv.yari.y - 5.0)), 11.0, {"tur": "gemi", "gemi": gv.gemi}, 1.0])
	# buradan sonrasi benzetim koordinatlariyladir
	var gercek := aday.size()
	var dunyada := []
	for w in ([vinc, vinc_b] if vinc_b else [vinc]):
		var vz: float = w.position.z
		var vx: float = w.position.x
		aday.append([Vector3(vx - 20, 24, vz), Vector3(vx + 6, 27, vz), 9.0, {"tur": "vinc", "no": 0}, 0.9])
		aday.append([Vector3(vx - 12, 5, vz), Vector3(vx - 12, 20, vz), 8.0, {"tur": "vinc", "no": 0}, 0.9])
		aday.append([Vector3(vx - 6, 44, vz), Vector3(vx - 6, 28, vz), 6.0, {"tur": "vinc", "no": 0}, 0.9])
	var kp := vinc.kepce_yeri()
	dunyada.append([kp, kp + Vector3(0, 3, 0), 5.0, {"tur": "vinc", "no": 0}, 0.6])
	if vinc2:
		var v2 := vinc2.merkez()
		aday.append([v2 + Vector3(0, 4, 0), v2 + Vector3(0, 26, 0), 8.0, {"tur": "vinc", "no": 1}, 0.9])
		aday.append([Vector3(236, 4, -68), Vector3(236, 12, -68), 6.0, {"tur": "vinc", "no": 1}, 0.9])
		var k2 := vinc2.kepce_yeri()
		dunyada.append([k2, k2 + Vector3(0, 3, 0), 5.0, {"tur": "vinc", "no": 1}, 0.6])
	if kont:
		for v in sim.konteyner.vincler:
			var vx: float = v["x"]
			aday.append([Vector3(vx, 28, -26), Vector3(vx, 31, 26), 8.0, {"tur": "vinc", "no": 2}, 0.9])
			aday.append([Vector3(vx, 6, 13), Vector3(vx, 26, 13), 8.0, {"tur": "vinc", "no": 2}, 0.9])
		var hk: Dictionary = Veri.harita["konteyner"]
		aday.append([Vector3(22, 3, hk["sira_z"][1]), Vector3(178, 3, hk["sira_z"][1]), 12.0, {"tur": "saha"}, 1.1])
		for m in sim.konteyner.makine:
			aday.append([Vector3(m["x"], 2, m["z"]), Vector3(m["x"], 6, m["z"]), 7.0, {"tur": "saha"}, 0.8])
	if sivi:
		var st: Dictionary = Veri.harita["sivi"]
		for i in sim.sivi.tanklar.size():
			var tk: Array = st["tank"][i]
			aday.append([Vector3(tk[0], 2, tk[1]), Vector3(tk[0], 10, tk[1]), 9.0, {"tur": "sivi", "no": i}, 0.9])
		aday.append([Vector3(st["kol_x"], 3, st["kol_z"][0]), Vector3(st["kol_x"], 14, st["kol_z"][2]), 7.0, {"tur": "sivi", "no": -1}, 0.8])
		aday.append([SiviGorsel.POMPA, SiviGorsel.POMPA + Vector3(0, 4, 0), 8.0, {"tur": "sivi", "no": -1}, 0.8])
		if not sim.sivi.sizinti.is_empty():
			var sy: Array = st["sizinti"][sim.sivi.sizinti["yer"]]
			aday.append([Vector3(sy[0], 0, sy[2]), Vector3(sy[0], 6, sy[2]), 9.0, {"tur": "sivi", "no": -1}, 0.4])
	if derin:
		for n in derin.vincler():
			var vz: float = n.position.z
			aday.append([Vector3(180, 31, vz), Vector3(230, 31, vz), 8.0, {"tur": "vinc", "no": 4}, 0.9])
			aday.append([Vector3(210, 5, vz), Vector3(210, 26, vz), 8.0, {"tur": "vinc", "no": 4}, 0.9])
		aday.append([Vector3(262, 4, -250), Vector3(262, 4, -190), 24.0, {"tur": "derin"}, 1.1])
	if fabrika:
		aday.append([Vector3(-108, 6, -218), Vector3(-60, 8, -224), 17.0, {"tur": "fabrika"}, 1.1])
	if yolcu:
		aday.append([Vector3(376, 4, -274), Vector3(376, 4, -250), 14.0, {"tur": "yolcu"}, 1.0])
		aday.append([Vector3(366, 2, -300), Vector3(366, 2, -440), 7.0, {"tur": "yolcu"}, 1.1])
		if yolcu.gemi.visible:
			dunyada.append([yolcu.gemi.to_global(Vector3(0, 10, -55)), yolcu.gemi.to_global(Vector3(0, 8, 55)), 13.0, {"tur": "yolcu"}, 0.9])
	if ray:
		for t in ["kutu", "sivi"]:
			var kt: Dictionary = sim.demiryolu.katar[t]
			var rz: float = Veri.harita["demiryolu"]["ray_z"][t]
			var dx: float = Veri.harita["demiryolu"]["dur"][t]
			var bas: float = kt["x"] if kt["durum"] > 0 else dx
			aday.append([Vector3(bas - sim.demiryolu.boy(kt), 3, rz), Vector3(bas, 3, rz), 5.0, {"tur": "tren", "id": t}, 0.8])
		var rv := sim.demiryolu.vinc
		aday.append([Vector3(rv["x"], 17, 92), Vector3(rv["x"], 17, 122), 7.0, {"tur": "tren", "id": "kutu"}, 0.8])
	if _ofis.visible:
		aday.append([_ofis.position + Vector3(0, 2, 0), _ofis.position + Vector3(0, 9, 0), 8.0, {"tur": "yapi", "id": "mudur"}, 1.0])
	var s: Dictionary = Veri.harita["silo"]
	aday.append([Vector3(s["x"] - 28, 16, s["z"]), Vector3(s["x"] + 34, 16, s["z"]), 17.0, {"tur": "silo"}, 1.1])
	if Veri.tasinmis:
		for a in aday.slice(gercek):
			var bt := Veri.blok_t(Veri.blok(a[0].x, a[0].z))
			a[0] = bt * a[0]
			a[1] = bt * a[1]
	aday.append_array(dunyada)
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
			if b["acik"] or not b.has("gelistirme") or sim.bolge_acik(b["id"]):
				continue
			for r in b["alan"]:
				r = Veri.yer_alan(r, Veri.BOLGE_BLOK[b["id"]])
				if z.x > r[0] and z.x < r[2] and z.z > r[1] and z.z < r[3]:
					return {"tur": "bolge", "bolge": b}
	return iyi


func kalite(golge: bool, olcek: float, ince := true) -> void:
	RenderingServer.global_shader_parameter_set("ince", 1.0 if ince else 0.0)
	golge_acik = golge
	gunes.shadow_enabled = golge
	get_viewport().scaling_3d_scale = olcek
