class_name BantGorsel
extends Node3D
## Iki konveyor: rihtim boyu ve egik galeri. Kutle dizisi dogrudan golgelendiriciye gider.

var _m: Array[ShaderMaterial] = []
var _dizi := PackedFloat32Array()
var _dokulen: MeshInstance3D
var _dokulen2: MeshInstance3D
var _dok_m: ShaderMaterial
var _toz: CPUParticles3D
var _rihtim_boy := 0.0
var _ek: Array[MeshInstance3D] = []
var _x := 0.0
var _z0 := 0.0
var _geri := 0.0            ## yuklemede bant ters doner (m)
var _zaman := 0.0


func kur(h: Dictionary) -> void:
	_dizi.resize(96)
	var r: Dictionary = h["bant"]["rihtim"]
	var e: Dictionary = h["bant"]["egik"]
	_x = r["x"]
	_z0 = r["z0"]
	_rihtim_boy = absf(r["z1"] - r["z0"])
	var a := Vector3(r["x"], r["y"], r["z0"])
	var b := Vector3(r["x"], r["y"], r["z1"])
	_serit(a, b, 0.0)
	var c := Vector3(e["x0"], e["y0"], e["z"])
	var d := Vector3(e["x1"], e["y1"], e["z"])
	_serit(c, d, _rihtim_boy)
	_dok_m = Malzeme.golgeli("akan")
	_dok_m.set_shader_parameter("tane", load("res://assets/dokular/zemin_detay.png"))
	_dokulen = Malzeme.ornek(VincGorsel.akinti_agi(1.5), self, _dok_m, false)
	_dokulen2 = Malzeme.ornek(VincGorsel.akinti_agi(1.5), self, _dok_m, false)


func _serit(a: Vector3, b: Vector3, bas: float) -> void:
	var L := a.distance_to(b)
	var n := int(L / 1.0)
	var enine := 4
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var yon := (b - a).normalized()
	var yan := yon.cross(Vector3.UP).normalized() * 0.92
	for i in n + 1:
		for j in enine + 1:
			var u := j / float(enine)
			st.set_uv(Vector2(u, L * i / n))
			st.set_normal(Vector3.UP)
			var oluk := 0.16 * pow(absf(u * 2.0 - 1.0), 2.0)
			st.add_vertex(a + yon * (L * i / n) + yan * (u * 2.0 - 1.0) + Vector3(0, oluk, 0))
	for i in n:
		for j in enine:
			var k := i * (enine + 1) + j
			for q in [k, k + enine + 1, k + 1, k + 1, k + enine + 1, k + enine + 2]:
				st.add_index(q)
	var m := Malzeme.golgeli("bant")
	m.set_shader_parameter("tane", load("res://assets/dokular/zemin_detay.png"))
	m.set_shader_parameter("bas", bas)
	m.set_shader_parameter("hucre_boy", Veri.ekipman["bant"]["hucre_boy"])
	_m.append(m)
	var g := Malzeme.ornek(st.commit(), self, m, false)
	g.extra_cull_margin = 2.0


func gelisim(kademe: int) -> void:
	if _ek.is_empty():
		for i in 2:
			_ek.append(Malzeme.ornek(Malzeme.aglar("bant_ek")["ek_%d" % (i + 1)], self))
	for i in 2:
		_ek[i].visible = kademe == i + 1


func boya(yuk: Dictionary) -> void:
	for m in _m:
		m.set_shader_parameter("mal_renk", yuk["renk_c"])
	_dok_m.set_shader_parameter("renk", yuk["renk_c"])


func guncelle(sim: LimanSim, bunker_z: float, bunker2_z := 0.0) -> void:
	var hb: float = Veri.ekipman["bant"]["hucre_boy"]
	var tam := hb / float(Veri.ekipman["bant"]["hiz"]) * maxf(sim.bant_ton_sn, 4.2)
	var kes := sim.bant_artik / hb
	var n := mini(sim.bant.size(), 96)
	# hucre kaymasini surekli goster: iki komsu hucre arasinda gecis
	for i in n:
		var once := sim.bant[i - 1] if i > 0 else 0.0
		_dizi[i] = lerpf(sim.bant[i], once, kes) / tam * 0.9
	var ih := sim.ihracat
	if ih.hazirlik > 0.0:
		# silodan yukleyiciye: once dolar, is bitince silo tarafindan bosalir
		_geri += float(Veri.ekipman["bant"]["hiz"]) * clampf(sim.zaman - _zaman, 0.0, 0.5)
		var bas := clampf((_z0 - ih.z) / hb, 0.0, float(n))
		var isliyor := ih.neden in ["IH_HAZIRLIK", "IH_YUKLUYOR", "IH_YURUYOR", "BEKLE_KAPAK"]
		for i in n:
			var o := lerpf(float(n), bas, ih.hazirlik) if isliyor else bas
			var s := float(n) if isliyor else lerpf(bas, float(n), ih.hazirlik)
			_dizi[i] = maxf(_dizi[i], clampf(i - o + 1.0, 0.0, 1.0) * clampf(s - i, 0.0, 1.0) * 0.72)
	_zaman = sim.zaman
	for m in _m:
		m.set_shader_parameter("kutle", _dizi)
		m.set_shader_parameter("kayma", fposmod(sim.bant_kayma - _geri, 600.0))
	var ak := sim.iskeleler[0].bunker > 0.01 and sim.bant_calisiyor
	_dokulen.visible = ak
	_dokulen2.visible = ak and sim.iskeleler[0].vincler.size() > 1
	if _dokulen2.visible:
		_dokulen2.position = Vector3(_x, 4.6, bunker2_z)
		_dokulen2.scale = Vector3(1, 1.7, 1)
	if ak:
		_dokulen.position = Vector3(_x, 4.6, bunker_z)
		_dokulen.scale = Vector3(1, 1.7, 1)
