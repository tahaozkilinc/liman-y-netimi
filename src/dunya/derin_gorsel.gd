class_name DerinGorsel
extends Node3D
## Derin su rihtiminin hareketli gorunumu: iki dev vinc, bantlar, yigma makinesi, acik yiginlar, sulama.

const ARABA_Y := 29.9
const UST := 25.0
const HUNI_Y := 19.5
const DENIZ_X := 14.5            ## kepcenin gemi ustundeki yeri (vinc yerel ekseninde)
const HUNI_X := -14.5

var sim: LimanSim
var _d: DerinSu
var _h: Dictionary
var _vinc: Array = []
var _yigin: Array = []
var _bant: Array = []            ## [malzeme, hareket]
var _istif: Node3D
var _istif_z := -220.0
var _akan: MeshInstance3D
var _akan_m: ShaderMaterial
var _toz: CPUParticles3D
var _su: Array[CPUParticles3D] = []
var _kutle := PackedFloat32Array()
var _kayma := Vector2.ZERO
var _t := 0.0


func kur(s: LimanSim) -> void:
	sim = s
	_d = s.derin
	_h = Veri.harita["derin"]
	var a := Malzeme.aglar("derin")
	var v := Malzeme.aglar("vinc")
	for i in 2:
		var n := Node3D.new()
		add_child(n)
		n.position = Vector3(_h["kenar_x"], 0, _d.vincler[i]["z"])
		n.rotation.y = PI
		var g := Malzeme.ornek(a["govde_0"], n)
		var pano := VincGorsel.pano_yap(n)
		var araba := Malzeme.ornek(v["araba"], n)
		araba.position.y = ARABA_Y
		var kep := Node3D.new()
		n.add_child(kep)
		Malzeme.ornek(v["kepce_ust"], kep)
		var yarim := []
		for k in 2:
			yarim.append(Malzeme.ornek(v["kepce_yarim"], kep))
		var m := Malzeme.mal(Veri.yukler["komur"])
		var yuk := Malzeme.ornek(Malzeme.aglar("yukler")["kepce"], kep, m)
		yuk.position.y = -0.7
		var ip := BoxMesh.new()
		ip.size = Vector3(0.14, 1, 0.14)
		var im := StandardMaterial3D.new()
		im.albedo_color = Color(0.12, 0.12, 0.13)
		var halat := []
		for k in 4:
			halat.append(Malzeme.ornek(ip, n, im, false))
		var toz := VincGorsel.toz_yap(Color(0.6, 0.58, 0.55, 0.3), 22, 5.0)
		n.add_child(toz)
		toz.position = Vector3(HUNI_X, 15.5, 0)
		_vinc.append({"n": n, "g": g, "pano": pano, "araba": araba, "kep": kep, "yarim": yarim, "m": m, "yuk": yuk, "halat": halat,
			"x": 0.0, "y": UST, "ac": 0.0, "toz": toz, "bosalt": false})
	_istif = Malzeme.ornek(a["istif"], self)
	_istif.position = Vector3(_h["istif_x"], 0, _istif_z)
	for q in _h["yigin"]:
		var m := Malzeme.mal(Veri.yukler["komur"])
		var o := Malzeme.ornek(a["yigin"], self, m)
		o.position = Vector3(q[0], 0.05, q[1])
		_yigin.append({"o": o, "m": m, "h": 0.0})
	_kutle.resize(96)
	_serit(Vector3(_h["bunker_x"], 3.0, -177.5), Vector3(_h["bunker_x"], 3.0, -262.0), 0)
	_serit(Vector3(_h["istif_x"], 1.95, -262.0), Vector3(_h["istif_x"], 1.95, -178.0), 0)
	_serit(Vector3(_h["bant_x"], 2.05, -258.0), Vector3(_h["bant_x"], 2.05, -224.0), 1)
	_serit(Vector3(_h["bant_x"], 2.05, -182.0), Vector3(_h["bant_x"], 2.05, -216.0), 1)
	_serit(Vector3(294.0, 7.2, -220), Vector3(306, 16.4, -220), 1)
	_serit(Vector3(306, 16.4, -220), Vector3(383, 17.8, -220), 1)
	_akan_m = Malzeme.golgeli("akan")
	_akan_m.set_shader_parameter("tane", load("res://assets/dokular/zemin_detay.png"))
	_akan = Malzeme.ornek(VincGorsel.akinti_agi(1.8), self, _akan_m, false)
	_toz = VincGorsel.toz_yap(Color(0.55, 0.52, 0.5, 0.3), 30, 6.5)
	_toz.explosiveness = 0.0
	add_child(_toz)
	for i in 3:
		var p := VincGorsel.toz_yap(Color(0.85, 0.93, 1.0, 0.5), 30, 1.6)
		p.explosiveness = 0.0
		p.lifetime = 1.6
		p.direction = Vector3(0, 1.0, -0.8)
		p.spread = 16.0
		p.initial_velocity_min = 8.0
		p.initial_velocity_max = 11.0
		p.gravity = Vector3(0, -9.0, 0)
		p.emission_sphere_radius = 0.3
		p.position = Vector3(_h["yigin"][0][0] + (i - 1) * (float(_h["yigin_boy"][0]) + 0.6), 5.4, -200.0 - 20.0 * i)
		add_child(p)
		_su.append(p)


func _serit(a: Vector3, b: Vector3, hat: int) -> void:
	var L := a.distance_to(b)
	var n := maxi(2, int(L / 3.0))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var yon := (b - a).normalized()
	var yan := yon.cross(Vector3.UP).normalized() * 1.0
	for i in n + 1:
		for j in 5:
			var u := j / 4.0
			st.set_uv(Vector2(u, L * i / n))
			st.set_normal(Vector3.UP)
			st.add_vertex(a + yon * (L * i / n) + yan * (u * 2.0 - 1.0) + Vector3(0, 0.16 * pow(absf(u * 2.0 - 1.0), 2.0), 0))
	for i in n:
		for j in 4:
			var k := i * 5 + j
			for q in [k, k + 5, k + 1, k + 1, k + 5, k + 6]:
				st.add_index(q)
	var m := Malzeme.golgeli("bant")
	m.set_shader_parameter("tane", load("res://assets/dokular/zemin_detay.png"))
	m.set_shader_parameter("bas", 0.0)
	m.set_shader_parameter("hucre_boy", Veri.ekipman["bant"]["hucre_boy"])
	_bant.append([m, hat])
	Malzeme.ornek(st.commit(), self, m, false).extra_cull_margin = 2.0


func gelisim(kademe: int, sv: int, kutla: bool) -> void:
	for q in _vinc:
		q["g"].mesh = Malzeme.aglar("derin")["govde_%d" % kademe]
		var l: Label3D = q["pano"]
		l.text = TranslationServer.translate("SV").to_upper() + " %d" % sv
		l.modulate = [Color(0.25, 0.27, 0.3), Color.WHITE, Color.WHITE][kademe]
		l.position = Vector3([-26.0, -28.0, -30.0][kademe], 34.0, 3.78)
		if kutla:
			VincGorsel.kutla(q["n"], q["n"].position + Vector3(12, 22, 0), 28.0)


func vinc_yeri() -> Vector3:
	return (_vinc[0]["n"].position + _vinc[1]["n"].position) * 0.5 + Vector3(4, 0, 0)


func vincler() -> Array:
	return _vinc.map(func(q: Dictionary) -> Node3D: return q["n"])


func guncelle(gemi: GemiGorsel, dt: float) -> void:
	if dt <= 0.0:
		return
	_t += dt
	var calisan := false
	for i in 2:
		calisan = _vinc_guncelle(i, gemi, dt) or calisan
	_kayma.x += 3.2 * dt if calisan else 0.0
	_kayma.y += 3.2 * dt * clampf(_d.bant_hiz * 1.2, 0.0, 1.0)
	for q in _bant:
		var m: ShaderMaterial = q[0]
		var dolu := 0.75 if calisan else 0.0
		var yuk := ""
		if q[1] == 1:
			dolu = 0.8 * _d.bant_hiz
			yuk = _d.parti_yuk
		elif gemi:
			yuk = gemi.gemi.yuk
		_kutle.fill(dolu)
		m.set_shader_parameter("kutle", _kutle)
		m.set_shader_parameter("kayma", fmod(_kayma.x if q[1] == 0 else _kayma.y, 600.0))
		if yuk != "":
			m.set_shader_parameter("mal_renk", Veri.yukler[yuk]["renk_c"])
	# yiginlar: boylari mala gore yukselir
	var hedef := -1
	for i in _yigin.size():
		var q: Dictionary = _yigin[i]
		var y: Dictionary = _d.yigin[i] if i < _d.yigin.size() else {"yuk": "", "ton": 0.0}
		var h := pow(clampf(float(y["ton"]) / 5000.0, 0.0, 1.0), 0.6) * 9.5
		q["h"] = lerpf(q["h"], h, 1.0 - exp(-dt * 2.0))
		q["o"].visible = q["h"] > 0.08
		q["o"].scale = Vector3(lerpf(0.5, 1.0, minf(q["h"] / 6.0, 1.0)), maxf(q["h"], 0.05), lerpf(0.6, 1.0, minf(q["h"] / 4.0, 1.0)))
		if y["yuk"] != "":
			Malzeme.mal_boya(q["m"], Veri.yukler[y["yuk"]])
		if gemi and y["yuk"] == gemi.gemi.yuk and y["ton"] < _d.kap - 0.5 and hedef < 0:
			hedef = i
	if hedef >= 0:
		_istif_z = move_toward(_istif_z, float(_h["yigin"][hedef][1]), 4.0 * dt)
	_istif.position.z = _istif_z
	var dok := calisan and hedef >= 0 and absf(_istif_z - float(_h["yigin"][hedef][1])) < 2.0
	_akan.visible = dok
	if dok:
		var uc := Vector3(float(_h["istif_x"]) + 31.7, 12.4, _istif_z)
		_akan.position = uc
		_akan.scale = Vector3(1, maxf(uc.y - _yigin[hedef]["h"], 0.5), 1)
		_akan_m.set_shader_parameter("guc", 0.9)
		_akan_m.set_shader_parameter("renk", Veri.yukler[gemi.gemi.yuk]["renk_c"])
		_toz.position = Vector3(uc.x, _yigin[hedef]["h"] + 1.0, uc.z)
	_toz.emitting = dok and not _d.sulama
	for i in _su.size():
		_su[i].emitting = _d.sulama and _d.ton() > 50.0 and fmod(_t + i * 4.0, 14.0) < 6.0


func _vinc_guncelle(i: int, gemi: GemiGorsel, dt: float) -> bool:
	var v: Dictionary = _d.vincler[i]
	var q: Dictionary = _vinc[i]
	var n: Node3D = q["n"]
	n.position.z = v["z"]
	var p: float = v["t"] / _d.cevrim
	var dip := UST
	if gemi and v["ambar"] >= 0:
		dip = gemi.yuk_y(v["ambar"]) + 2.4
	var hx := lerpf(q["x"], -2.0, 1.0 - exp(-dt * 1.5))
	var hy := lerpf(q["y"], UST, 1.0 - exp(-dt * 1.5))
	var ac := 0.0
	var is_var: bool = v["t"] > 0.0
	if is_var:
		# iner, kapar, kalkar, huniye tasir, bosaltir, doner
		var asagi := smoothstep(0.06, 0.26, p) * (1.0 - smoothstep(0.32, 0.50, p))
		var yan := smoothstep(0.40, 0.66, p) * (1.0 - smoothstep(0.80, 1.0, p))
		hx = lerpf(DENIZ_X, HUNI_X, yan)
		hy = lerpf(lerpf(UST, HUNI_Y, yan), dip, asagi)
		ac = 1.0 if p < 0.26 or p > 0.72 else 0.0
	var b := 1.0 - exp(-dt * 12.0)
	q["x"] = lerpf(q["x"], hx, b)
	q["y"] = lerpf(q["y"], hy, b)
	q["ac"] = lerpf(q["ac"], ac, 1.0 - exp(-dt * 10.0))
	q["araba"].position.x = q["x"]
	var kep: Node3D = q["kep"]
	kep.position = Vector3(q["x"], q["y"], 0)
	kep.scale = Vector3.ONE * 1.3 * pow(_d.kepce / 40.0, 1.0 / 3.0)
	var a := deg_to_rad(52.0) * float(q["ac"])
	q["yarim"][0].rotation = Vector3(0, 0, a)
	q["yarim"][1].rotation_order = EULER_ORDER_YXZ
	q["yarim"][1].rotation = Vector3(0, PI, a)
	q["yuk"].visible = v["kepce"] > 0.0 and q["ac"] < 0.5
	if gemi:
		Malzeme.mal_boya(q["m"], Veri.yukler[gemi.gemi.yuk])
	for k in 4:
		var u := Vector3(q["x"] + (-0.9 if k < 2 else 0.9), ARABA_Y + 0.3, -1.0 if k % 2 else 1.0)
		var w := kep.position + Vector3(-0.3 if k < 2 else 0.3, 3.2, -0.8 if k % 2 else 0.8)
		var d := w - u
		var o: MeshInstance3D = q["halat"][k]
		o.position = (u + w) * 0.5
		o.transform.basis = Basis(Quaternion(Vector3.DOWN, d.normalized())).scaled_local(Vector3(1, d.length(), 1))
	var bos := is_var and p > 0.72 and p < 0.85
	if bos and not q["bosalt"]:
		q["toz"].restart()
	q["toz"].emitting = bos and not _d.sulama
	q["bosalt"] = bos
	return is_var
