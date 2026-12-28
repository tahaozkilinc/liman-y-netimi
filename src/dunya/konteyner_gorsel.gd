class_name KonteynerGorsel
extends Node3D
## Konteyner terminalinin hareketli gorunumu: STS vincler, istif makineleri, cekiciler, tirlar ve kutular.

const RENK := ["c4563c", "b5492f", "a63f33", "d06a3a", "4f7ba6", "3f6590", "5b8fa8", "4d8f86", "d8d2c4", "c9c3b4", "8e3b37", "e08a3c", "5f7d55", "7a4038"]
const MARKA := ["Poyraz Line", "Manolya Line", "Kutup Line", "Çınar Line", "Kuzgun Line", "Anka Line", "Turkuaz Line", "Yakamoz Line"]   ## uydurma tasima hatlari
const PIVOT := Vector3(0, 3.5, -2.9)
const TASINAN := 40

var sim: LimanSim
var _k: KonteynerSahasi
var _a: Dictionary
var _sts: Array = []
var _makine: Array = []
var _cekici := {}
var _tir := {}
var _raf := {}
var _saha: Array = []         ## takim: [kuru, soguk, marka...]
var _yolda: Array = []
var _surum := -1
var _kademe := {"sts": 0, "istifci": 0, "cekici": 0, "kapi": 0}


func kur(s: LimanSim) -> void:
	sim = s
	_k = s.konteyner
	_a = Malzeme.aglar("konteyner")
	_saha = takim(self, 150)
	_yolda = takim(self, TASINAN)
	_makine_ekle()
	_makine_ekle()


func _makine_ekle() -> void:
	var n := Node3D.new()
	add_child(n)
	var g := Malzeme.ornek(_a["istif_%d" % _kademe["istifci"]], n)
	var b := Node3D.new()
	n.add_child(b)
	b.position = PIVOT
	var d := Malzeme.ornek(_a["bom_%d" % _kademe["istifci"]], b)
	var ic := Malzeme.ornek(_a["bom_ic"], b)
	var y := Malzeme.ornek(_a["yayici"], n)
	_makine.append({"n": n, "g": g, "b": b, "d": d, "ic": ic, "y": y})


## Kutularin coklu aglari; renk ornek basina verilir. Sira: kuru, soguk, uydurma markalar.
static func takim(kok: Node3D, adet: int) -> Array:
	var l := []
	for i in 2 + MARKA.size():
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = Malzeme.aglar("konteyner")["kutu" if i == 0 else ("kutu_s" if i == 1 else "kutu_m%d" % (i - 2))]
		mm.instance_count = adet
		mm.visible_instance_count = 0
		var o := MultiMeshInstance3D.new()
		o.multimesh = mm
		o.material_override = Malzeme.liman()
		o.custom_aabb = AABB(Vector3(-160, -10, -160), Vector3(420, 60, 420))
		kok.add_child(o)
		l.append(mm)
	return l


## Kutunun takimdaki sirasi. Uc kutudan ikisi markalidir; gemide geminin kendi markasi agir basar.
static func kutu_tipi(k: Dictionary) -> int:
	if k["sg"]:
		return 1
	if int(k.get("m", -1)) >= 0 and not k["bozuk"]:
		return 2 + int(k["m"]) % MARKA.size()
	var n := int(k["no"]) * 7 + int(k["r"])
	return 0 if n % 3 == 0 or k["bozuk"] else 2 + (n / 3) % MARKA.size()


static func kutu_rengi(k: Dictionary) -> Color:
	if k["bozuk"]:
		return Color(0.42, 0.36, 0.33)
	if k["sg"]:
		return Color(0.93, 0.95, 0.96)
	# ayni renkli kutular birbirinden az da olsa ayrilsin
	var ton := 0.9 + 0.2 * fmod(float(k["no"]) * 0.618, 1.0)
	if kutu_tipi(k) >= 2:
		return Color(ton, ton, ton)
	return Color(RENK[int(k["r"]) % RENK.size()]) * ton


static func doldur(mm: Array, l: Array) -> void:
	var n := PackedInt32Array()
	n.resize(mm.size())
	for q in l:
		var t := kutu_tipi(q[0])
		if n[t] >= mm[t].instance_count:
			continue
		mm[t].set_instance_transform(n[t], q[1])
		mm[t].set_instance_color(n[t], kutu_rengi(q[0]))
		n[t] += 1
	for t in mm.size():
		mm[t].visible_instance_count = n[t]


func _sts_ekle() -> void:
	var n := Node3D.new()
	add_child(n)
	n.rotation.y = PI / 2
	var g := Malzeme.ornek(_a["sts_%d" % _kademe["sts"]], n)
	var ar := Malzeme.ornek(_a["sts_araba"], n)
	var y := Malzeme.ornek(_a["yayici"], self)
	var ip := BoxMesh.new()
	ip.size = Vector3(0.13, 1, 0.13)
	var ipm := StandardMaterial3D.new()
	ipm.albedo_color = Color(0.12, 0.12, 0.13)
	var hal := []
	for i in 4:
		hal.append(Malzeme.ornek(ip, self, ipm, false))
	var p := VincGorsel.pano_yap(n)
	p.position = Vector3(-24.0, 34.2, 3.95)
	p.modulate = Color(0.12, 0.2, 0.3)
	_sts.append({"n": n, "g": g, "ar": ar, "y": y, "h": hal, "p": p})


## Gelistirme kademesi gorunumu. yeni: oyun sirasinda alindi, kutlanir.
func gelisim(id: String, kademe: int, sv: int, yeni: bool) -> void:
	if _kademe.has(id):
		_kademe[id] = kademe
	match id:
		"sts":
			for s in _sts:
				s["g"].mesh = _a["sts_%d" % kademe]
				s["p"].text = TranslationServer.translate("SV").to_upper() + " %d" % (sv + 1)
				if yeni:
					VincGorsel.kutla(s["n"], s["n"].position + Vector3(0, 24, -4), 26.0)
		"istifci":
			for m in _makine:
				m["g"].mesh = _a["istif_%d" % kademe]
				m["d"].mesh = _a["bom_%d" % kademe]
				if yeni:
					VincGorsel.kutla(m["n"], m["n"].position + Vector3(0, 4, 0), 9.0)
		"cekici":
			for no in _cekici:
				_cekici[no]["g"].mesh = _a["tcekici_%d" % kademe]
				if yeni:
					VincGorsel.kutla(_cekici[no]["n"], _cekici[no]["n"].position + Vector3(0, 3, 0), 7.0)


func vinc_yeri(i := 0) -> Vector3:
	return Vector3(_k.vincler[i]["x"], 0, 6)


func _arac_yap(govde: Mesh) -> Dictionary:
	var n := Node3D.new()
	add_child(n)
	var g := Malzeme.ornek(govde, n)
	var s := Node3D.new()
	s.top_level = true
	n.add_child(s)
	Malzeme.ornek(_a["sasi"], s)
	return {"n": n, "g": g, "s": s}


## Araci yol uzerinde yerlestirir; sasi ustundeki kutunun donusumunu dondurur.
func _arac_koy(v: Dictionary, yol: Yol, s: float, halka: bool) -> Transform3D:
	var L := yol.uzunluk
	var p := yol.konum(s)
	var on := yol.konum(fposmod(s + 3.0, L) if halka else minf(s + 3.0, L))
	var ar := yol.konum(fposmod(s - 8.0, L) if halka else maxf(s - 8.0, 0.0))
	var n: Node3D = v["n"]
	n.position = Vector3(p.x, 0.02, p.y)
	if on.distance_to(p) > 0.05:
		n.rotation.y = atan2(on.x - p.x, on.y - p.y)
	var sa: Node3D = v["s"]
	sa.position = n.position
	if ar.distance_to(p) > 0.05:
		sa.rotation.y = atan2(p.x - ar.x, p.y - ar.y)
	return Transform3D(Basis(Vector3.UP, sa.rotation.y), sa.position) * Transform3D(Basis(Vector3.UP, PI / 2), Vector3(0, KonteynerSahasi.ARAC_Y, -4.9))


func guncelle(_dt: float) -> void:
	var tasinan := []
	while _sts.size() < _k.vincler.size():
		_sts_ekle()
		gelisim("sts", _kademe["sts"], sim.gl.seviye["sts"], false)
	for i in _sts.size():
		var v: Dictionary = _k.vincler[i]
		var s: Dictionary = _sts[i]
		s["n"].position.x = v["x"]
		s["ar"].position = Vector3(-v["z"], 29.4, 0)
		var y := Vector3(v["x"], v["y"] + KonteynerSahasi.Y, v["z"])
		s["y"].position = y
		for j in 4:
			var a := Vector3(1.4 if j < 2 else -1.4, 0, 0.8 if j % 2 else -0.8)
			var ust := Vector3(y.x + a.x, 29.6, y.z + a.z)
			var alt := y + Vector3(a.x, 0.9, a.z)
			s["h"][j].position = (ust + alt) * 0.5
			s["h"][j].scale.y = maxf(0.1, ust.y - alt.y)
		if not v["kutu"].is_empty():
			tasinan.append([v["kutu"], Transform3D(Basis(), Vector3(v["x"], v["y"], v["z"]))])
	while _makine.size() < _k.makine.size():
		_makine_ekle()
	for i in _k.makine.size():
		var m: Dictionary = _k.makine[i]
		var g: Dictionary = _makine[i]
		var n: Node3D = g["n"]
		n.position = Vector3(m["x"], 0.02, m["z"])
		n.rotation.y = m["yaw"]
		var uc := Vector3(0, m["y"] + KonteynerSahasi.Y + 1.0, m["uz"])
		var d := uc - PIVOT
		g["b"].rotation.x = -atan2(d.y, d.z)
		g["ic"].position.z = Vector2(d.y, d.z).length()
		g["y"].position = uc + Vector3(0, -1.0, 0)
		if not m["kutu"].is_empty():
			tasinan.append([m["kutu"], n.transform * Transform3D(Basis(), Vector3(0, m["y"], m["uz"]))])
	for c in _k.cekiciler:
		if not _cekici.has(c["no"]):
			_cekici[c["no"]] = _arac_yap(_a["tcekici_%d" % _kademe["cekici"]])
		var t := _arac_koy(_cekici[c["no"]], _k.halka, c["s"], true)
		if not c["kutu"].is_empty():
			tasinan.append([c["kutu"], t])
	var gor := {}
	var ar := Malzeme.aglar("araclar")
	for c in _k.tirlar:
		gor[c["no"]] = true
		if not _tir.has(c["no"]):
			var no: int = c["no"]
			_tir[no] = _arac_yap(ar[["cekici_%d" % (no % 6), "cekici_k1_%d" % (no % 3)][mini(_kademe["kapi"], 1)]])
		var t := _arac_koy(_tir[c["no"]], _k.tir_yol, c["s"], false)
		if not c["kutu"].is_empty():
			tasinan.append([c["kutu"], t])
	for no in _tir.keys():
		if not gor.has(no):
			_tir[no]["n"].queue_free()
			_tir.erase(no)
	doldur(_yolda, tasinan)
	if _surum != _k.surum:
		_surum = _k.surum
		var l := []
		for i in _k.yigin.size():
			for j in _k.yigin[i].size():
				l.append([_k.yigin[i][j], Transform3D(Basis(), _k.yer_konum(i, j) + Vector3(0, 0.03, 0))])
		doldur(_saha, l)
	for b in _k.soguk:
		if not _raf.has(b):
			_raf[b] = Malzeme.ornek(_a["fis_raf"], self)
			_raf[b].position = Vector3(_k.bolme_x(b) + 6.8, 0, float(Veri.harita["konteyner"]["sira_z"][1]))
