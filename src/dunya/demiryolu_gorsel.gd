class_name DemiryoluGorsel
extends Node3D
## Katarlar, vagonlardaki yuk, ray vinci, sivi dolum koprusu ve hemzemin gecit bariyerleri.

const RAY_Y := 0.2

var sim: LimanSim
var _d: Demiryolu
var _h: Dictionary
var _a: Dictionary
var _katar := {}
var _raf: Array = []
var _vinc: MeshInstance3D
var _araba: MeshInstance3D
var _yayici: MeshInstance3D
var _halat: Array = []
var _kutu: Array = []
var _bariyer: Array = []
var _isik: Array = []
var _lok := 0
var _t := 0.0


func kur(s: LimanSim) -> void:
	sim = s
	_d = s.demiryolu
	_h = Veri.harita["demiryolu"]
	_a = Malzeme.aglar("sivi")
	for tur in ["sivi", "kutu"]:
		var k := Node3D.new()
		add_child(k)
		k.position.z = _h["ray_z"][tur]
		var l := Malzeme.ornek(_a["lok_0"], k)
		l.rotation.y = PI / 2
		_katar[tur] = {"n": k, "l": l, "v": []}
	_vinc = Malzeme.ornek(_a["ray_vinci_0"], self)
	_araba = Malzeme.ornek(_a["ray_araba"], self)
	_yayici = Malzeme.ornek(Malzeme.aglar("konteyner")["yayici"], self)
	var ip := BoxMesh.new()
	ip.size = Vector3(0.13, 1, 0.13)
	var ipm := StandardMaterial3D.new()
	ipm.albedo_color = Color(0.12, 0.12, 0.13)
	for i in 4:
		_halat.append(Malzeme.ornek(ip, self, ipm, false))
	_kutu = KonteynerGorsel.takim(self, 40)
	for g in _h["gecit"]:
		var l := []
		var en: float = g["yari"]
		# yolun iki yaninda, raylarin iki tarafinda birer kol
		for q in [[g["x"] - en - 0.6, 99.6, 0.0], [g["x"] + en + 0.6, 123.6, PI]]:
			var b := Malzeme.ornek(Malzeme.aglar("bariyer")["bariyer"], self)
			b.position = Vector3(q[0], 1.15, q[1])
			b.rotation.y = q[2]
			b.scale.x = (en * 2.0 + 0.4) / 3.9
			l.append(b)
			var dk := Malzeme.ornek(Malzeme.aglar("bariyer")["direk"], self)
			dk.position = b.position
			dk.rotation.y = q[2]
			for i in 2:
				var m := StandardMaterial3D.new()
				m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
				var o := Malzeme.ornek(SphereMesh.new(), self, m, false)
				o.scale = Vector3.ONE * 0.62
				o.position = Vector3(q[0] + (0.42 if i else -0.42), 3.0, q[1] + 0.28)
				_isik.append([m, _bariyer.size(), i])
		_bariyer.append(l)
	guncelle(0.0)


func gelisim(id: String, kademe: int, sv: int, yeni: bool) -> void:
	if id == "lokomotif":
		_lok = kademe
		for t in _katar:
			_katar[t]["l"].mesh = _a["lok_%d" % kademe]
			if yeni and _katar[t]["n"].visible:
				VincGorsel.kutla(self, _katar[t]["l"].global_position + Vector3(0, 4, 0), 9.0)
	else:
		_vinc.mesh = _a["ray_vinci_%d" % kademe]
		if yeni:
			VincGorsel.kutla(self, _vinc.position + Vector3(0, 16, 110), 18.0)
	if sv < 0:
		push_warning(id)


func guncelle(dt: float) -> void:
	_t += dt
	var kutular := []
	for tur in _katar:
		var k: Dictionary = _d.katar[tur]
		var g: Dictionary = _katar[tur]
		g["n"].visible = k["durum"] > 0
		if k["durum"] == 0:
			continue
		g["l"].position = Vector3(k["x"] - float(_h["lok_boy"]) * 0.5, RAY_Y, 0)
		while g["v"].size() < k["n"]:
			var v := Malzeme.ornek(_a["sarnic" if tur == "sivi" else "duz_vagon"], g["n"])
			v.rotation.y = PI / 2
			g["v"].append(v)
		for i in g["v"].size():
			g["v"][i].visible = i < k["n"]
			g["v"][i].position = Vector3(_d.vagon_x(k, i), RAY_Y, 0)
		if tur == "kutu":
			for i in k["dolu"].size():
				kutular.append([k["dolu"][i], Transform3D(Basis(), _d.yuva(k, i) + Vector3(0, 0.01, 0))])
	# sivi vagonlarinin dolum koprusu
	var sk: Dictionary = _d.katar["sivi"]
	var n: int = _d.vagon["sivi"]
	while _raf.size() < n:
		var r := Malzeme.ornek(_a["raf"], self)
		var hor := Malzeme.ornek(_a["hortum"], self, null, false)
		var x := float(_h["dur"]["sivi"]) - float(_h["lok_boy"]) - (_raf.size() + 0.5) * float(_h["vagon_boy"])
		r.position = Vector3(x, 0, _h["ray_z"]["sivi"])
		hor.position = Vector3(x, 6.6, _h["ray_z"]["sivi"])
		_raf.append([r, hor])
	var dol: bool = sk["durum"] == 2 and sk["yuk"] != "" and sk["ton"] < _d.kapasite(sk) - 0.1
	for r in _raf:
		r[1].position.y = lerpf(r[1].position.y, 6.45 if dol else 7.4, 1.0 - exp(-dt * 2.5))
	# ray vinci
	var v := _d.vinc
	var ust: float = float(_h["vinc"]["ust_y"]) + 1.55
	_vinc.position.x = v["x"]
	_araba.position = Vector3(v["x"], ust, v["z"])
	_yayici.position = Vector3(v["x"], v["y"], v["z"])
	for j in 4:
		var a := Vector3(1.4 if j < 2 else -1.4, 0, 0.8 if j % 2 else -0.8)
		var alt: float = v["y"] + 0.9
		_halat[j].position = Vector3(v["x"], (ust + alt) * 0.5, v["z"]) + a
		_halat[j].scale.y = maxf(0.1, ust - alt)
	if not v["kutu"].is_empty():
		kutular.append([v["kutu"], Transform3D(Basis(), Vector3(v["x"], v["y"] - KonteynerSahasi.Y, v["z"]))])
	KonteynerGorsel.doldur(_kutu, kutular)
	# gecitler
	for i in _bariyer.size():
		var b: float = _d.bariyer[i]
		for o in _bariyer[i]:
			o.rotation.z = deg_to_rad(80.0) * (1.0 - smoothstep(0.0, 1.0, b))
	for q in _isik:
		var yan: bool = _d.kapali[q[1]] and (int(_t * 2.4) % 2 == q[2])
		(q[0] as StandardMaterial3D).albedo_color = Color(1.0, 0.16, 0.10) if yan else Color(0.24, 0.07, 0.06)
