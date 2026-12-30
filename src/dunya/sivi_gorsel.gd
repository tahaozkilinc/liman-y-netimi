class_name SiviGorsel
extends Node3D
## Sivi terminalinin hareketli gorunumu: tanklar ve seviye camlari, yukleme kollari, pompa, kamyon dolumu,
## tank yikama, boru sizintisi.

const POMPA := Vector3(-129.5, 0, -56)
const KOL_IC := 6.2
const KOL_DIS := 6.0
const MAFSAL := 9.0

var sim: LimanSim
var _s: SiviTerminali
var _h: Dictionary
var _a: Dictionary
var _tank: Array = []
var _kol: Array = []
var _pompa: MeshInstance3D
var _dolum: Array = []
var _siz: Node3D
var _siz_p: CPUParticles3D
var _gol: MeshInstance3D
var _gol_m: StandardMaterial3D
var _isik: MeshInstance3D
var _t := 0.0


func kur(s: LimanSim) -> void:
	sim = s
	_s = s.sivi
	_h = Veri.harita["sivi"]
	_a = Malzeme.aglar("sivi")
	_pompa = Malzeme.ornek(_a["pompa_0"], self)
	_pompa.position = POMPA
	for z in _h["kol_z"]:
		var k := Node3D.new()
		add_child(k)
		k.position = Vector3(_h["kol_x"], MAFSAL, z)
		k.rotation.y = PI                 # kol yerel +x yonunde, denize dogru uzanir
		var ic := Malzeme.ornek(_a["kol_ic"], k)
		var dis := Malzeme.ornek(_a["kol_dis"], k)
		_kol.append({"ic": ic, "dis": dis, "a": deg_to_rad(82.0), "b": deg_to_rad(-78.0)})
	for y in Veri.harita["kamyon_yolu_3"]["dolum"]:
		var n := Node3D.new()
		add_child(n)
		n.position = Vector3(y[0], 0, y[1])
		var g := Malzeme.ornek(_a["dolum_0"], n)
		var hor := Malzeme.ornek(_a["hortum"], n, null, false)
		hor.position = Vector3(0, 6.2, 0)
		_dolum.append({"n": n, "g": g, "h": hor})
	_siz = Node3D.new()
	add_child(_siz)
	_siz_p = VincGorsel.toz_yap(Color(0.9, 0.8, 0.4, 0.75), 26, 1.5)
	_siz_p.explosiveness = 0.0
	_siz_p.lifetime = 1.1
	_siz_p.initial_velocity_min = 4.0
	_siz_p.initial_velocity_max = 7.0
	_siz_p.gravity = Vector3(0, -9.0, 0)
	_siz_p.emission_sphere_radius = 0.3
	_siz_p.spread = 35.0
	_siz.add_child(_siz_p)
	var d := CylinderMesh.new()
	d.top_radius = 1.0
	d.bottom_radius = 1.0
	d.height = 0.02
	d.radial_segments = 28
	_gol_m = StandardMaterial3D.new()
	_gol_m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_gol_m.roughness = 0.25
	_gol = Malzeme.ornek(d, _siz, _gol_m, false)
	_siz.visible = false
	guncelle(null, 0.0)


func gelisim(id: String, kademe: int, sv: int, yeni: bool) -> void:
	match id:
		"pompa":
			_pompa.mesh = _a["pompa_%d" % kademe]
			if yeni:
				VincGorsel.kutla(self, POMPA + Vector3(0, 5, 0), 12.0)
		"kamyon3":
			for q in _dolum:
				q["g"].mesh = _a["dolum_%d" % kademe]
			if yeni:
				VincGorsel.kutla(self, _dolum[0]["n"].position + Vector3(0, 6, 0), 12.0)
		"boru":
			if yeni:
				VincGorsel.kutla(self, Vector3(-119, 3, -100), 18.0)
	if sv < 0:
		push_warning(id)


func _tank_ekle(i: int) -> void:
	var y: Array = _h["tank"][i]
	var n := Node3D.new()
	add_child(n)
	n.position = Vector3(y[0], 0, y[1])
	Malzeme.ornek(_a["tank"], n)
	var on := Node3D.new()              # seviye cami kameraya bakan kosededir
	n.add_child(on)
	on.rotation.y = PI / 4
	var r: float = _h["r"]
	var b := BoxMesh.new()
	b.size = Vector3(1.7, 1, 0.24)
	var m := StandardMaterial3D.new()
	m.roughness = 0.4
	m.emission_enabled = true
	m.emission_energy_multiplier = 0.35
	var o := Malzeme.ornek(b, on, m, false)
	o.position = Vector3(0, 1, r + 0.1)
	var l := []
	for q in [[str(i + 1), 7.2, 190, 0.017], ["", 5.2, 84, 0.0145]]:
		var e := Label3D.new()
		e.font = Tema.kalin()
		e.text = q[0]
		e.font_size = q[2]
		e.pixel_size = q[3]
		e.outline_size = 0
		e.modulate = Color(0.16, 0.24, 0.32)
		e.shaded = true
		e.double_sided = false
		e.rotation.y = deg_to_rad(25.0)
		e.position = Vector3(sin(deg_to_rad(25.0)), 0, cos(deg_to_rad(25.0))) * (r + 0.22) + Vector3(0, q[1], 0)
		on.add_child(e)
		l.append(e)
	var p := VincGorsel.toz_yap(Color(0.92, 0.96, 1.0, 0.45), 20, 3.4)
	p.explosiveness = 0.0
	p.emission_sphere_radius = 3.0
	p.position = Vector3(0, float(_h["boy"]) + 1.0, 0)
	n.add_child(p)
	_tank.append({"n": n, "o": o, "m": m, "s": 0.0, "l": l, "p": p, "yuk": "?"})


func _kollar(g: GemiGorsel, dt: float) -> void:
	var bagli: bool = g != null and g.gemi.durum in [Gemi.Durum.CALISMA, Gemi.Durum.KAPAMA]
	if g != null and g.gemi.durum == Gemi.Durum.KAPAMA and g.gemi.ilerleme() > 0.4:
		bagli = false
	for i in _kol.size():
		var k: Dictionary = _kol[i]
		var a := deg_to_rad(82.0)
		var b := deg_to_rad(-78.0)
		if bagli:
			# iki parcali kol: ucu geminin agzina iner
			var h := to_local(g.boru_agzi(i)) - Vector3(_h["kol_x"], MAFSAL, _h["kol_z"][i])
			var x := maxf(-h.x, 0.5)
			var y := h.y + 1.3
			var L := clampf(Vector2(x, y).length(), 1.0, KOL_IC + KOL_DIS - 0.1)
			var yon := atan2(y, x)
			var ic := acos(clampf((KOL_IC * KOL_IC + L * L - KOL_DIS * KOL_DIS) / (2.0 * KOL_IC * L), -1.0, 1.0))
			a = yon + ic
			var dx := x - cos(a) * KOL_IC
			var dy := y - sin(a) * KOL_IC
			b = atan2(dy, dx)
		var h2 := 1.0 - exp(-dt * 1.4)
		k["a"] = lerpf(k["a"], a, h2)
		k["b"] = lerpf(k["b"], b, h2)
		k["ic"].rotation.z = k["a"]
		k["dis"].position = Vector3(cos(k["a"]), sin(k["a"]), 0) * KOL_IC
		k["dis"].rotation.z = k["b"]


func guncelle(g: GemiGorsel, dt: float) -> void:
	_t += dt
	while _tank.size() < _s.tanklar.size():
		_tank_ekle(_tank.size())
	for i in _tank.size():
		var q: Dictionary = _tank[i]
		var t: Dictionary = _s.tanklar[i]
		var o: float = t["ton"] / _s.kap()
		q["s"] = lerpf(q["s"], o, 1.0 - exp(-dt * 4.0)) if dt > 0.0 else o
		var boy := maxf(0.02, q["s"] * (float(_h["boy"]) - 1.8))
		q["o"].visible = q["s"] > 0.002
		q["o"].scale.y = boy
		q["o"].position.y = 1.0 + boy * 0.5
		if t["yuk"] != q["yuk"]:
			q["yuk"] = t["yuk"]
			if t["yuk"] != "":
				var y: Dictionary = Veri.yukler[t["yuk"]]
				q["m"].albedo_color = y["renk_c"]
				q["m"].emission = y["renk_c"]
				q["l"][1].text = tr(y["ad"]).to_upper()
			else:
				q["l"][1].text = ""
		var yik: bool = t["yik"] > 0.0
		if q["p"].emitting != yik:
			q["p"].emitting = yik
	_kollar(g, dt)
	var hat: KamyonHatti = sim.hatlar[2]
	for i in _dolum.size():
		var q: Dictionary = _dolum[i]
		q["n"].visible = i < hat.agiz
		var ac := hat.kamyonlar.any(func(k: Kamyon) -> bool: return k.durum == Kamyon.Durum.DOLUM and k.agiz == i and k.t > 0.4)
		q["h"].position.y = lerpf(q["h"].position.y, 5.55 if ac else 6.9, 1.0 - exp(-dt * 3.0))
	_siz.visible = not _s.sizinti.is_empty()
	if _siz.visible:
		var y: Array = _h["sizinti"][_s.sizinti["yer"]]
		_siz.position = Vector3(y[0], 0, y[2])
		_siz_p.position.y = y[1]
		var gm := sim.rihtimdaki_gemi(3)
		var renk: Color = Veri.yukler[gm.yuk]["renk_c"] if gm else Color(0.6, 0.5, 0.3)
		_gol_m.albedo_color = Color(renk.darkened(0.25), 0.88)
		var akar: bool = _s.akis > 0.0
		if _siz_p.emitting != akar:
			_siz_p.emitting = akar
		var r := clampf(1.0 + sqrt(float(_s.sizinti["ton"])) * 0.9, 1.0, 6.5)
		_gol.scale = Vector3(r, 1, r)
		_gol.position.y = 0.09
