class_name Cevre
extends Node3D
## Romorkorler, isciler, yan yol trafigi, yelkenliler ve martilar.

var filo: RomorkorFilo
var servis: ServisYolu
var kopru: KopruTrafigi          ## yalniz baska limanlarda: ada yollarindaki araclar
var _isci: Array = []
var _trafik: Array = []
var _tekne: Array = []
var _marti: MultiMeshInstance3D
var _h: Dictionary
var _kok := {}                    ## blok -> iscilerin dugumu
var _mer: Array = []              ## marti surulerinin merkezleri
var _t := 0.0


func kur(h: Dictionary) -> void:
	_h = h
	filo = RomorkorFilo.new()
	add_child(filo)
	filo.kur(h)
	servis = ServisYolu.new()
	add_child(servis)
	servis.kur(h)
	if h.has("baglanti"):
		kopru = KopruTrafigi.new()
		add_child(kopru)
		kopru.kur(h["baglanti"])
	var im := Malzeme.aglar("isci")
	for i in h["isciler"].size():
		var y: Array = h["isciler"][i]["yol"]
		var n := Node3D.new()
		n.scale = Vector3.ONE * 1.25
		_blok(Veri.BOLGE_BLOK[h["isciler"][i]["bolge"]]).add_child(n)
		Malzeme.ornek(im["govde_%d" % (i % 2)], n)
		var bac := []
		for s in [-0.13, 0.13]:
			var b := Malzeme.ornek(im["bacak"], n)
			b.position = Vector3(s, 0.88, 0)
			bac.append(b)
		_isci.append({"n": n, "b": bac, "yol": y, "i": 0, "bekle": i * 0.7, "f": i * 1.3, "bolge": h["isciler"][i]["bolge"]})
		n.position = Vector3(y[0][0], 0, y[0][1])
	for t in h["trafik"]:
		var yol := Yol.kur(t["yol"], 10.0)
		var n := Node3D.new()
		add_child(n)
		var a := Malzeme.aglar("araclar")
		var d: Node3D = null
		if t["tur"] == "tir":
			Malzeme.ornek(a["cekici_%d" % int(t["renk"])], n)
			d = Node3D.new()
			d.top_level = true
			n.add_child(d)
			Malzeme.ornek(a["kdorse_%d" % (int(t["renk"]) % 5)], d)
		else:
			Malzeme.ornek(a["oto_%d" % int(t["renk"])], n)
		_trafik.append({"n": n, "d": d, "yol": yol, "s": float(t["bas"]) * yol.uzunluk, "v": float(t["hiz"]), "hiz": float(t["hiz"]), "ad": str(t["yol"])})
	for t in h["tekneler"]:
		var n := Malzeme.ornek(Malzeme.aglar("tekneler")[t["tur"]], self)
		n.position.y = h["su_y"]
		_tekne.append({"n": n, "t": t})
	_martilar()


func _blok(ad: String) -> Node3D:
	if not _kok.has(ad):
		_kok[ad] = Node3D.new()
		_kok[ad].transform = Veri.blok_t(ad)
		add_child(_kok[ad])
	return _kok[ad]


func _martilar() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for s in [1.0, -1.0]:
		for v in [Vector3(0, 0, 0.35), Vector3(s * 0.75, 0.12, 0.05), Vector3(0, 0, -0.3), Vector3(s * 0.75, 0.12, 0.05), Vector3(s * 1.5, 0.0, -0.25), Vector3(0, 0, -0.3)]:
			st.set_color(Color(absf(v.x) / 1.5, 0, 0))
			st.add_vertex(v)
	var sh := Shader.new()
	sh.code = "shader_type spatial; render_mode unshaded, cull_disabled, shadows_disabled; global uniform vec4 gun_isigi : source_color; void vertex(){ float k=COLOR.r; VERTEX.y += sin(TIME*7.0+float(INSTANCE_ID)*1.7)*k*0.55; } void fragment(){ ALBEDO=vec3(0.93,0.94,0.95)*gun_isigi.rgb; }"
	var m := ShaderMaterial.new()
	m.shader = sh
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = st.commit()
	mm.instance_count = 14
	_marti = MultiMeshInstance3D.new()
	_marti.multimesh = mm
	_marti.material_override = m
	_marti.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_marti.custom_aabb = AABB(Vector3(-500, 0, -500), Vector3(1000, 90, 700))
	_mer = [Veri.yer(Vector3(10, 0, -150)) + Vector3(10, 0, 0), Veri.yer(Vector3(190, 0, -100)) + Vector3(-40, 0, -130)]
	add_child(_marti)


## Acik bolgelere gore isciler.
func bolge_acik(acik: Dictionary) -> void:
	filo.tek[2]["n"].visible = acik.get("sivi", false)
	if acik.get("yolcu", false):
		servis.otobus_kur()
	for a in _isci:
		a["n"].visible = acik.get(a["bolge"], false)


func guncelle(sim: LimanSim, gorseller: Dictionary, dt: float, sim_dt: float) -> void:
	_t += sim_dt
	filo.guncelle(gorseller, sim_dt)
	for a in _isci:
		if a["n"].visible:
			_isci_yuru(a, sim_dt)
	servis.guncelle(sim, sim_dt)
	if kopru:
		kopru.guncelle(sim, servis, sim_dt)
	_trafik_yurut(sim, sim_dt)
	for a in _trafik:
		var s: float = a["s"] + 12.0
		var y: Yol = a["yol"]
		var p := y.konum(s)
		var o := y.konum(s + 2.5) if s + 2.5 < y.uzunluk else p + (p - y.konum(s - 2.5))
		var n: Node3D = a["n"]
		n.position = Vector3(p.x, 0.02, p.y)
		n.rotation.y = atan2(o.x - p.x, o.y - p.y)
		if a["d"]:
			var k := y.konum(s - 9.0)
			a["d"].position = n.position
			a["d"].rotation.y = atan2(p.x - k.x, p.y - k.y)
	for a in _tekne:
		var t: Dictionary = a["t"]
		var f: float = _t * float(t["hiz"]) / float(t["r"]) + float(t["faz"])
		var n: Node3D = a["n"]
		n.position = Vector3(t["x"] + cos(f) * t["r"] * 1.6, _h["su_y"] + sin(_t * 1.1 + f) * 0.12, t["z"] + sin(f) * t["r"])
		n.rotation = Vector3(0, atan2(-sin(f) * 1.6, cos(f)), sin(_t * 0.9 + f) * 0.05)
	var mm := _marti.multimesh
	for i in mm.instance_count:
		var f := _t * (0.16 + 0.015 * (i % 5)) + i * 2.39
		var r := 22.0 + (i * 13) % 40
		var mer: Vector3 = (_mer[0] + Vector3(0, 34 + (i * 7) % 20, 0)) if i < 8 else (_mer[1] + Vector3(0, 30 + (i * 5) % 16, 0))
		var p := mer + Vector3(cos(f) * r * 1.5, sin(f * 2.3) * 3.0, sin(f) * r)
		mm.set_instance_transform(i, Transform3D(Basis.from_euler(Vector3(0, atan2(-sin(f) * 1.5, cos(f)), -0.35)), p))


## Yol trafigi: onundekiyle arasini korur, liman kamyonu gecerken kavsakta bekler.
func _trafik_yurut(sim: LimanSim, dt: float) -> void:
	var kavsak := []                # butun kavsaklar
	var dolu := []                  # [x0, x1] araliginda kavsak liman kamyonunun
	var hatlar: Array = []
	hatlar.append_array(sim.hatlar)
	if sim.konteyner.acik:
		hatlar.append({"yol": sim.konteyner.tir_yol, "kamyonlar": sim.konteyner.tirlar})
	for h in hatlar:
		var ayri: bool = absf(h.yol.nokta[0].x - h.yol.nokta[-1].x) > 20.0
		var x := Vector2(INF, -INF)
		for q in [h.yol.nokta[0].x, h.yol.nokta[-1].x]:
			x = Vector2(minf(x.x, q - 2.2), maxf(x.y, q + 2.2))
			if ayri:
				kavsak.append(Vector2(q - 2.2, q + 2.2))
		if not ayri:
			kavsak.append(x)
		for k in h.kamyonlar:
			var giriste: bool = k.s < h.yol.uzunluk * 0.5
			var z: float = h.yol.konum(k.s).y
			# giriste z azalir, cikista artar; 5 sn once kavsak ayrilir
			if (giriste and z > 138.0 and z < 168.0 + 5.0 * maxf(k.v, 8.0)) or (not giriste and z > 150.0 - 5.0 * maxf(k.v, 5.0) and z < 178.0):
				if ayri:
					# giris ve cikis ayri kavsaklar
					var kx: float = h.yol.nokta[0 if giriste else -1].x
					dolu.append(Vector2(kx - 2.2, kx + 2.2))
				else:
					dolu.append(x)
					break
	for q in servis.hareketli:
		var z: float = q["p"].y
		var kuzeye := cos(q["a"]) < 0.0
		if (kuzeye and z > 138.0 and z < 168.0 + 5.0 * maxf(q["v"], 8.0)) or (not kuzeye and z > 150.0 - 5.0 * maxf(q["v"], 5.0) and z < 178.0):
			for x: Vector2 in kavsak:
				if q["p"].x > x.x and q["p"].x < x.y:
					dolu.append(x)
	for a in _trafik:
		var y: Yol = a["yol"]
		var on := 4.9 if a["d"] else 2.2
		var L: float = y.uzunluk - 14.0
		var izin := INF
		for q in _trafik:
			if q != a and q["ad"] == a["ad"]:
				var ara := fposmod(q["s"] - a["s"], L)
				ara -= on + (11.0 if q["d"] else 2.2) + 5.0
				izin = minf(izin, ara)
		var p := y.konum(a["s"] + 12.0)
		var sag: bool = y.nokta[-1].x > y.nokta[0].x
		# kavsaga, ancak otesinde sigacagi yer varsa girer: kuyruk kamyon yolunun ustunde kalmaz
		var bos := izin
		for x: Vector2 in kavsak:
			var kal := (x.x - p.x if sag else p.x - x.y) - on - 1.5
			if kal > -0.5 and bos < kal + (x.y - x.x) + 2.0 * on + (13.0 if a["d"] else 3.0):
				izin = minf(izin, maxf(kal, 0.0))
		for x: Vector2 in dolu:
			var kal := (x.x - p.x if sag else p.x - x.y) - on - 1.5
			# duramayacak kadar yakinsa gecip kavsagi bosaltir
			if kal > -0.5 and kal >= a["hiz"] * a["hiz"] / 16.0 - 0.6:
				izin = minf(izin, kal)
		var v := minf(a["v"], sqrt(2.0 * 6.0 * maxf(izin, 0.0)))
		a["hiz"] = minf(v, a["hiz"] + 3.5 * dt)
		a["s"] = fposmod(a["s"] + a["hiz"] * dt, L)


func _isci_yuru(a: Dictionary, dt: float) -> void:
	var n: Node3D = a["n"]
	if a["bekle"] > 0.0:
		a["bekle"] -= dt
		for b in a["b"]:
			b.rotation.x = 0.0
		return
	var y: Array = a["yol"]
	var h := Vector3(y[a["i"]][0], 0, y[a["i"]][1])
	var d := h - n.position
	if d.length() < 0.15:
		a["i"] = (a["i"] + 1) % y.size()
		a["bekle"] = 1.0 + fmod(a["f"] * 3.7, 5.0)
		a["f"] += 1.0
		return
	var v := 1.7
	n.position += d.normalized() * minf(d.length(), v * dt)
	n.rotation.y = lerp_angle(n.rotation.y, atan2(d.x, d.z), 1.0 - exp(-dt * 8.0))
	a["f"] += dt
	var s := sin(a["f"] * 7.5) * 0.6
	a["b"][0].rotation.x = s
	a["b"][1].rotation.x = -s
