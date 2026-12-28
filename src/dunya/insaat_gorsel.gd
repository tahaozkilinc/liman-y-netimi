class_name InsaatGorsel
extends Node3D
## Suren bir insaatin sahnesi: kule vinci, iskele, alttan yukari yukselen yapi ve toz.

const GENIS := ["rihtim2", "konteyner", "sivi", "demiryolu", "derin", "fabrika", "yolcu", "ihracat"]

var id := ""
var _m: ShaderMaterial
var _boy := 10.0
var _kol: Array[Node3D] = []
var _aci: PackedFloat32Array = []
var _t := 0.0
var _kiv: Array[CPUParticles3D] = []
var _kiv_t := 0.0
var _merkez := Vector3.ZERO
var _en := Vector3.ONE


static func var_mi(kimlik: String) -> bool:
	return Veri.harita["insaat"].has(kimlik)


func kur(kimlik: String, sim: LimanSim) -> void:
	id = kimlik
	var h: Dictionary = Veri.harita
	var t: Dictionary = h["insaat"][id]
	_boy = t["boy"]
	_m = Malzeme.golgeli("insaat")
	_m.set_shader_parameter("detay", load("res://assets/dokular/zemin_detay.png"))
	_m.set_shader_parameter("atlas", load("res://assets/dokular/atlas.png"))
	var merkez := Vector3.ZERO
	var toz_en := Vector3(12, 0.5, 12)
	match id:
		"silo":
			var k := sim.silolar.size()
			merkez = Vector3(SiloGorsel.silo_x(h, k), 0, h["silo"]["z"])
			Malzeme.ornek(Malzeme.aglar("silolar")["silo_%d" % k], self, _m).position = merkez
			_iskele(0, merkez, 0.0)
			toz_en = Vector3(6, 0.5, 12)
		"vinc1b":
			merkez = Vector3(h["vinc"]["kenar_x"], 0, Veri.ekipman["vinc"]["cift_z0"])
			Malzeme.ornek(Malzeme.aglar("vinc")["govde_%d" % sim.gl.gorunum("vinc1")], self, _m).position = merkez
			toz_en = Vector3(10, 0.5, 8)
		"mudur":
			merkez = Vector3(h["ekler"]["ofis"]["x"], 0, h["ekler"]["ofis"]["z"])
			Malzeme.ornek(Malzeme.aglar("ekler")["ofis"], self, _m).position = merkez
			_iskele(1, merkez, PI / 2)
			toz_en = Vector3(6, 0.5, 8)
		"dolum":
			var d: Array = h["kamyon_yolu"]["dolum"][1]
			merkez = Vector3(d[0], 0, d[1])
			Malzeme.ornek(Malzeme.aglar("ekler")["agiz_1"], self, _m).position = merkez
			toz_en = Vector3(13, 0.5, 3)
		"rihtim2":
			Malzeme.ornek(Malzeme.aglar("bolge_rihtim2")["bolge_rihtim2"], self, _m)
			var v: Dictionary = h["vinc2"]
			Malzeme.ornek(Malzeme.aglar("vinc2")["ayak_0"], self, _m).position = Vector3(v["x"], 0, v["z"])
			toz_en = Vector3(50, 0.5, 60)
			merkez = Vector3(268, 0, -60)
		"konteyner":
			Malzeme.ornek(Malzeme.aglar("bolge_konteyner")["bolge_konteyner"], self, _m)
			_sts(Vector3(h["konteyner"]["sts"]["park"][0], 0, 0), 0)
			toz_en = Vector3(80, 0.5, 36)
			merkez = Vector3(104, 0, 50)
		"sivi":
			Malzeme.ornek(Malzeme.aglar("bolge_sivi")["bolge_sivi"], self, _m)
			for i in 3:
				_tank(h, i)
			toz_en = Vector3(26, 0.5, 40)
			merkez = Vector3(-118, 0, -88)
		"tank":
			merkez = _tank(h, sim.sivi.tanklar.size())
			toz_en = Vector3(9, 0.5, 9)
		"demiryolu":
			Malzeme.ornek(Malzeme.aglar("bolge_demiryolu")["bolge_demiryolu"], self, _m)
			Malzeme.ornek(Malzeme.aglar("sivi")["ray_vinci_0"], self, _m).position = Vector3(h["demiryolu"]["vinc"]["park"], 0, 0)
			toz_en = Vector3(150, 0.5, 8)
			merkez = Vector3(-20, 0, 111)
		"derin":
			Malzeme.ornek(Malzeme.aglar("bolge_derin_su")["bolge_derin_su"], self, _m)
			for z in h["derin"]["vinc_z"]:
				var o := Malzeme.ornek(Malzeme.aglar("derin")["govde_0"], self, _m)
				o.position = Vector3(h["derin"]["kenar_x"], 0, z)
				o.rotation.y = PI
			toz_en = Vector3(46, 0.5, 40)
			merkez = Vector3(248, 0, -220)
		"fabrika":
			Malzeme.ornek(Malzeme.aglar("bolge_kuzey")["bolge_kuzey"], self, _m)
			toz_en = Vector3(48, 0.5, 24)
			merkez = Vector3(-84, 0, -222)
		"yolcu":
			Malzeme.ornek(Malzeme.aglar("bolge_yolcu")["bolge_yolcu"], self, _m)
			toz_en = Vector3(20, 0.5, 24)
			merkez = Vector3(371, 0, -262)
		"ihracat":
			Malzeme.ornek(Malzeme.aglar("bolge_ihracat")["bolge_ihracat"], self, _m)
			Malzeme.ornek(Malzeme.aglar("yukleyici")["govde"], self, _m).position = Vector3(h["yukleyici"]["x"], 0, h["yukleyici"]["park_z"])
			toz_en = Vector3(14, 0.5, 46)
			merkez = Vector3(-2, 0, -255)
		"sts2":
			merkez = Vector3(h["konteyner"]["sts"]["park"][1], 0, 0)
			_sts(merkez, sim.gl.gorunum("sts"))
			toz_en = Vector3(9, 0.5, 11)
	var yer := merkez if not id in GENIS else Vector3.ZERO
	for q in t.get("kule", []):
		var g := Malzeme.ornek(Malzeme.aglar("insaat")["kule"], self)
		g.position = yer + Vector3(q[0], 0, q[1])
		var b := 1.0 if _boy > 20.0 else 0.62
		g.scale.y = b
		var kol := Malzeme.ornek(Malzeme.aglar("insaat")["kol"], self)
		kol.position = g.position + Vector3(0, 40.0 * b, 0)
		_kol.append(kol)
		_aci.append(deg_to_rad(q[2]))
	var p := VincGorsel.toz_yap(Color(0.82, 0.74, 0.60, 0.26), 26 if id in GENIS else 16, 7.0)
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = toz_en
	p.explosiveness = 0.0
	p.position = merkez + Vector3(0, 1.0, 0)
	add_child(p)
	p.emitting = true
	_merkez = merkez
	_en = toz_en
	for i in 2:
		var k := _kivilcim()
		add_child(k)
		_kiv.append(k)
	guncelle(0.0, 0.0)


## Kaynak kivilcimi: parlak, kisa omurlu, yere dokulen noktalar.
func _kivilcim() -> CPUParticles3D:
	var p := VincGorsel.isilti_yap(Color(1.0, 0.80, 0.42), 14, 0.9)
	p.lifetime = 0.8
	p.one_shot = true
	p.explosiveness = 0.35
	p.emission_sphere_radius = 0.2
	p.direction = Vector3.UP
	p.spread = 75.0
	p.initial_velocity_min = 4.0
	p.initial_velocity_max = 9.0
	p.gravity = Vector3(0, -16, 0)
	return p


func _tank(h: Dictionary, i: int) -> Vector3:
	var t: Array = h["sivi"]["tank"][i]
	var o := Malzeme.ornek(Malzeme.aglar("sivi")["tank"], self, _m)
	o.position = Vector3(t[0], 0, t[1])
	return o.position


func _sts(yer: Vector3, kademe: int) -> void:
	var o := Malzeme.ornek(Malzeme.aglar("konteyner")["sts_%d" % kademe], self, _m)
	o.position = yer
	o.rotation.y = PI / 2


func _iskele(no: int, yer: Vector3, yaw: float) -> void:
	var o := Malzeme.ornek(Malzeme.aglar("insaat")["iskele_%d" % no], self)
	o.position = yer
	o.rotation.y = yaw


func guncelle(oran: float, dt: float) -> void:
	_t += dt
	_m.set_shader_parameter("kesim", lerpf(0.6, _boy + 1.0, oran))
	_kiv_t -= dt
	if dt > 0.0 and _kiv_t <= 0.0:
		_kiv_t = randf_range(0.4, 1.3)
		var k: CPUParticles3D = _kiv[randi() % 2]
		if not k.emitting:
			k.position = _merkez + Vector3(randf_range(-1, 1) * _en.x * 0.6, maxf(_boy * oran, 1.5), randf_range(-1, 1) * _en.z * 0.6)
			k.restart()
	for i in _kol.size():
		_kol[i].rotation.y = _aci[i] + sin(_t * 0.23 + i * 2.0) * 1.5 + sin(_t * 0.61 + i) * 0.25
