class_name Cevre
extends Node3D
## Romorkorler, isciler, yan yol trafigi, yelkenliler ve martilar.

var _rom: Array = []
var _isci: Array = []
var _trafik: Array = []
var _tekne: Array = []
var _marti: MultiMeshInstance3D
var _h: Dictionary
var _t := 0.0


func kur(h: Dictionary) -> void:
	_h = h
	for i in 2:
		var n := Node3D.new()
		add_child(n)
		var gv := Malzeme.ornek(Malzeme.aglar("romorkor_" + ["a", "b"][i])["govde"], n)
		var z := DumenIzi.new()
		n.add_child(z)
		z.kur(13, 34)
		z.position = Vector3(0, 0.15, -8.5)
		var b: Array = h["romorkor_bekleme"][i]
		n.position = Vector3(b[0], h["su_y"], b[1])
		n.rotation.y = deg_to_rad(b[2])
		_rom.append({"n": n, "iz": z, "v": 0.0, "g": gv})
	var im := Malzeme.aglar("isci")
	for i in h["isciler"].size():
		var y: Array = h["isciler"][i]["yol"]
		var n := Node3D.new()
		n.scale = Vector3.ONE * 1.25
		add_child(n)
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
		_trafik.append({"n": n, "d": d, "yol": yol, "s": float(t["bas"]) * yol.uzunluk, "v": float(t["hiz"]), "yok": t.get("bolge_yok", "")})
	for t in h["tekneler"]:
		var n := Malzeme.ornek(Malzeme.aglar("tekneler")[t["tur"]], self)
		n.position.y = h["su_y"]
		_tekne.append({"n": n, "t": t})
	_martilar()


func romorkor_gelisim(kademe: int, sv: int) -> void:
	for i in 2:
		_rom[i]["g"].mesh = Malzeme.aglar("romorkor_" + [["a", "b"], ["c", "d"]][kademe][i])["govde"]
		_rom[i]["g"].scale = Vector3.ONE * (1.0 + 0.07 * sv)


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
	_marti.custom_aabb = AABB(Vector3(-200, 0, -300), Vector3(500, 80, 400))
	add_child(_marti)


## Acik bolgelere gore isciler ve yan yol trafigi.
func bolge_acik(acik: Dictionary) -> void:
	for a in _isci:
		a["n"].visible = acik.get(a["bolge"], false)
	for a in _trafik:
		a["n"].visible = not acik.get(a["yok"], false)
		if a["d"]:
			a["d"].visible = a["n"].visible


func guncelle(sim: LimanSim, gorseller: Dictionary, dt: float, sim_dt: float) -> void:
	_t += sim_dt
	_romorkorler(gorseller, sim_dt)
	for a in _isci:
		if a["n"].visible:
			_isci_yuru(a, sim_dt)
	for a in _trafik:
		if not a["n"].visible:
			continue
		a["s"] = fmod(a["s"] + a["v"] * sim_dt, a["yol"].uzunluk - 14.0)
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
		var mer := Vector3(20, 34 + (i * 7) % 20, -150) if i < 8 else Vector3(150, 30 + (i * 5) % 16, -230)
		var p := mer + Vector3(cos(f) * r * 1.5, sin(f * 2.3) * 3.0, sin(f) * r)
		mm.set_instance_transform(i, Transform3D(Basis.from_euler(Vector3(0, atan2(-sin(f) * 1.5, cos(f)), -0.35)), p))


func _romorkorler(gorseller: Dictionary, dt: float) -> void:
	var hedefler: Array = [null, null]
	var esas := false
	for g in gorseller.values():
		var gm: Gemi = g.gemi
		var it := gm.durum == Gemi.Durum.YANASMA
		var cek := gm.durum == Gemi.Durum.AYRILMA and not gm.kacti and gm.ilerleme() < 0.62
		var kars := gm.durum == Gemi.Durum.GIRIS and gm.ilerleme() > 0.55
		if it or cek or (kars and not esas):
			esas = esas or not kars
			# 2. rihtimda acik su geminin diger yaninda
			var yan := -1.0 if gm.rihtim == 1 and not kars else 1.0
			for i in 2:
				var z := 29.0 if i == 0 else -29.0
				var x := 19.2
				var aci := -90.0
				if kars:
					x = 27.0 if i == 0 else -27.0
					z = 6.0
					aci = 0.0
				elif it and gm.ilerleme() < 0.35:
					x = 21.5
					aci = -35.0
				elif cek and gm.ilerleme() < 0.3:
					x = 25.0
					aci = 90.0
				x *= yan
				aci *= yan
				var p: Vector3 = g.to_global(Vector3(x, 0, z))
				hedefler[i] = [Vector2(p.x, p.z), g.rotation.y + deg_to_rad(aci)]
	for i in 2:
		var r: Dictionary = _rom[i]
		var n: Node3D = r["n"]
		var b: Array = _h["romorkor_bekleme"][i]
		var h: Array = hedefler[i] if hedefler[i] else [Vector2(b[0], b[1]), deg_to_rad(b[2])]
		var p := Vector2(n.position.x, n.position.z)
		var d: Vector2 = h[0] - p
		var L := d.length()
		var v_hedef := clampf(L * 0.55, 0.0, 17.0)
		r["v"] = move_toward(r["v"], v_hedef, dt * 7.0)
		if L > 0.01 and dt > 0.0:
			p += d / L * minf(L, r["v"] * dt)
		var aci: float = h[1]
		if L > 9.0:
			aci = atan2(d.x, d.y)
		n.rotation.y = lerp_angle(n.rotation.y, aci, 1.0 - exp(-dt * 1.9))
		n.rotation.z = sin(_t * 1.3 + i * 2.0) * 0.022
		n.position = Vector3(p.x, _h["su_y"] - 0.25 + sin(_t * 1.6 + i) * 0.1, p.y)
		r["iz"].guncelle(maxf(r["v"], 6.5 if hedefler[i] and L < 6.0 and dt > 0 else 0.0), dt)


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
