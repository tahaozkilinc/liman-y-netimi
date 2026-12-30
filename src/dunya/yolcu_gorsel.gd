class_name YolcuGorsel
extends Node3D
## Yolcu terminali: kruvaziyer, iskeledeki yolcular ve gelistirmeyle gelen salon ile carsi.

const YARI := Vector2(9.0, 64.0)
const YOLCU_SAY := 44

var gemi: Node3D
var _t: YolcuTerminali
var _sim: LimanSim
var _h: Dictionary
var _ek := {}
var _iz: DumenIzi
var _ad: Array[Label3D] = []
var _halk: MultiMesh
var _yol: Yol
var _faz := 0.0
var _onceki := Vector3.ZERO


func kur(s: LimanSim) -> void:
	_sim = s
	_t = s.yolcu
	_h = Veri.harita["yolcu"]
	var a := Malzeme.aglar("yolcu")
	for ad in ["salon_0", "salon_1", "carsi_0", "carsi_1"]:
		_ek[ad] = Malzeme.ornek(a[ad], self)
		_ek[ad].visible = false
	gemi = Node3D.new()
	add_child(gemi)
	gemi.visible = false
	Malzeme.ornek(Malzeme.aglar("gemi_yolcu")["govde"], gemi)
	_iz = DumenIzi.new()
	gemi.add_child(_iz)
	_iz.kur(44, 95)
	_iz.position = Vector3(0, 0.12, 5.0 - YARI.y)
	for q in [1, -1]:
		var l := Label3D.new()
		l.font = Tema.kalin()
		l.font_size = 110
		l.pixel_size = 0.021
		l.modulate = Color(0.10, 0.28, 0.45)
		l.outline_size = 0
		l.shaded = true
		l.double_sided = false
		l.position = Vector3(q * (YARI.x + 0.08), 3.7, 23)
		l.rotation.y = q * PI / 2
		gemi.add_child(l)
		_ad.append(l)
	_halk = MultiMesh.new()
	_halk.transform_format = MultiMesh.TRANSFORM_3D
	_halk.use_colors = true
	var k := CapsuleMesh.new()
	k.radius = 0.34
	k.height = 1.75
	k.radial_segments = 6
	k.rings = 1
	_halk.mesh = k
	_halk.instance_count = YOLCU_SAY
	var o := MultiMeshInstance3D.new()
	o.multimesh = _halk
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = 1.0
	o.material_override = m
	o.custom_aabb = AABB(Vector3(330, -1, -460), Vector3(70, 20, 230))
	add_child(o)
	for i in YOLCU_SAY:
		_halk.set_instance_color(i, Color.from_hsv(fmod(i * 0.381, 1.0), 0.45, 0.85))
	var sk: Array = _h["iskele"]
	var x: float = (sk[0] + sk[2]) * 0.5 - 1.6
	var sl: Array = _h["salon"]
	_yol = Yol.kur([[sk[2] - 1.5, _h["kopru_z"]], [x, float(_h["kopru_z"]) + 6.0], [x, sk[3]], [sl[0] - 12.5, sk[3] + 4.0], [sl[0] - 12.5, sl[1]]], 3.0)


func gelisim(id: String, k: int, kutla: bool) -> void:
	for i in 2:
		_ek["%s_%d" % ["salon" if id == "ysalon" else "carsi", i]].visible = k > i
	if kutla:
		var y: Array = _sim.gl.tanim[id]["yer"]
		VincGorsel.kutla(self, Vector3(y[0], 10, y[2]), 24.0)


func guncelle(dt: float) -> void:
	gemi.visible = _t.gemi_var()
	if gemi.visible:
		var p := Vector3(_h["rihtim"][0], _h["rihtim"][1], _h["rihtim"][2])
		if _t.durum == YolcuTerminali.GELIYOR:
			p = Malzeme.poz(_h["giris"], _yumusak(_t.ilerleme(), 0.0, 0.35))
		elif _t.durum == YolcuTerminali.GIDIYOR:
			p = Malzeme.poz(_h["ayrilma"], _yumusak(_t.ilerleme(), 0.2, 0.0))
		gemi.top_level = true      # yolu dunya koordinatlariyladir
		if Veri.tasinmis and _t.durum != YolcuTerminali.GELIYOR and _t.durum != YolcuTerminali.GIDIYOR:
			p = Vector3(_h["giris"][-1][1], _h["giris"][-1][2], _h["giris"][-1][3])
		gemi.position = Vector3(p.x, float(Veri.harita["su_y"]) + sin(_faz * 0.7) * 0.10, p.y)
		gemi.rotation = Vector3(0, deg_to_rad(p.z), sin(_faz * 0.5) * 0.004)
		if dt > 0.0:
			var hz := gemi.position.distance_to(_onceki) / dt if _onceki != Vector3.ZERO else 0.0
			var ileri := (gemi.position - _onceki).dot(gemi.basis.z) > 0.0
			_iz.guncelle(minf(hz, 14.0) if ileri else 0.0, dt)
		_onceki = gemi.position
		if _ad[0].text != _t.ad.to_upper():
			for l in _ad:
				l.text = _t.ad.to_upper()
	else:
		_onceki = Vector3.ZERO
	_faz += dt
	_yuruyenler()


## Hizi yolun basinda ve sonunda yumusatir.
static func _yumusak(u: float, bas: float, son: float) -> float:
	# sabit hizli orta, ikinci derece uclar; toplam alan 1
	var v := 1.0 / (1.0 - 0.5 * bas - 0.5 * son)
	if u < bas:
		return 0.5 * v * u * u / bas
	if u > 1.0 - son:
		var k := 1.0 - u
		return 1.0 - 0.5 * v * k * k / son
	return 0.5 * v * bas + v * (u - bas)


func _yuruyenler() -> void:
	var yon := 0
	if _t.durum == YolcuTerminali.INIYOR:
		yon = 1
	elif _t.durum == YolcuTerminali.BINIYOR:
		yon = -1
	for i in YOLCU_SAY:
		var t := Transform3D(Basis().scaled(Vector3.ONE * 0.001), Vector3(360, -40, -260))
		if yon != 0:
			var s := fposmod(_faz * 2.4 * yon + i * _yol.uzunluk / YOLCU_SAY, _yol.uzunluk)
			var q := _yol.konum(s)
			var dx := sin(i * 12.9) * 0.9
			t = Transform3D(Basis(), Vector3(q.x + dx, 0.95 + absf(sin(_faz * 6.0 + i)) * 0.12, q.y + cos(i * 7.3) * 0.5))
		_halk.set_instance_transform(i, t)
