class_name Cevre
extends Node3D
## Romorkorler, isciler, yan yol trafigi, yelkenliler ve martilar.

const PAY := 3.4               ## romorkorle gemi govdesi arasinda kalan su
## Kameraya gore geminin arkasinda kalan yanda: yuksek govde arkasindaki suyu orter, bosluk ancak boyle gorunur
const PAY_ARKA := 13.0

var _rom: Array = []
var _isci: Array = []
var _trafik: Array = []
var _tekne: Array = []
var _arka := 1.0               ## kameranin baktigi yan: +x ya da -x
var _marti: MultiMeshInstance3D
var _h: Dictionary
var _t := 0.0


func kur(h: Dictionary) -> void:
	_h = h
	_arka = signf(sin(deg_to_rad(h["kamera"]["yon"])))
	for i in 3:
		var n := Node3D.new()
		add_child(n)
		var gv := Malzeme.ornek(Malzeme.aglar("romorkor_" + ["a", "b", "b"][i])["govde"], n)
		var z := DumenIzi.new()
		n.add_child(z)
		z.kur(13, 34)
		z.position = Vector3(0, 0.15, -8.5)
		var b: Array = _bekleme(i)
		n.position = Vector3(b[0], h["su_y"], b[1])
		n.rotation.y = deg_to_rad(b[2])
		var ip := CylinderMesh.new()
		ip.top_radius = 0.09
		ip.bottom_radius = 0.09
		ip.height = 1.0
		ip.radial_segments = 5
		ip.rings = 0
		var im2 := StandardMaterial3D.new()
		im2.albedo_color = Color(0.86, 0.80, 0.62)
		var hl := Malzeme.ornek(ip, self, im2, false)
		hl.visible = false
		_rom.append({"n": n, "iz": z, "v": 0.0, "g": gv, "halat": hl})
	_rom[2]["n"].visible = false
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
		_trafik.append({"n": n, "d": d, "yol": yol, "s": float(t["bas"]) * yol.uzunluk, "v": float(t["hiz"]), "hiz": float(t["hiz"]), "ad": str(t["yol"])})
	for t in h["tekneler"]:
		var n := Malzeme.ornek(Malzeme.aglar("tekneler")[t["tur"]], self)
		n.position.y = h["su_y"]
		_tekne.append({"n": n, "t": t})
	_martilar()


func romorkor_gelisim(kademe: int, sv: int) -> void:
	for i in 3:
		_rom[i]["g"].mesh = Malzeme.aglar("romorkor_" + [["a", "b", "b"], ["c", "d", "c"]][kademe][i])["govde"]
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


## Acik bolgelere gore isciler.
func bolge_acik(acik: Dictionary) -> void:
	_rom[2]["n"].visible = acik.get("sivi", false)
	for a in _isci:
		a["n"].visible = acik.get(a["bolge"], false)


func guncelle(sim: LimanSim, gorseller: Dictionary, dt: float, sim_dt: float) -> void:
	_t += sim_dt
	# dokme ve konteyner gemilerinin iki romorkoru; tanker rihtiminin kendi romorkoru
	var bati: Array = _h["rihtim_kenar"]
	var a0: Array = _h["romorkor_sivi"]["alan"]
	_romorkorler(gorseller, sim_dt, [0, 1], Rect2(bati[0] + 0.8, -340.0, bati[1] - bati[0] - 3.6, 339.2))
	if _rom[2]["n"].visible:
		_romorkorler(gorseller, sim_dt, [2], Rect2(a0[0], a0[1], a0[2] - a0[0], a0[3] - a0[1]))
	for a in _isci:
		if a["n"].visible:
			_isci_yuru(a, sim_dt)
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
		var mer := Vector3(20, 34 + (i * 7) % 20, -150) if i < 8 else Vector3(150, 30 + (i * 5) % 16, -230)
		var p := mer + Vector3(cos(f) * r * 1.5, sin(f * 2.3) * 3.0, sin(f) * r)
		mm.set_instance_transform(i, Transform3D(Basis.from_euler(Vector3(0, atan2(-sin(f) * 1.5, cos(f)), -0.35)), p))


func _bekleme(i: int) -> Array:
	return _h["romorkor_bekleme"][i] if i < 2 else _h["romorkor_sivi"]["bekleme"]


## Gemi govdesinden rihtim duvarina kadar olan su (dunya eksenlerinde kutu).
func _serit(g: GemiGorsel, rihtim: int) -> Dictionary:
	var c := absf(cos(g.rotation.y))
	var sn := absf(sin(g.rotation.y))
	var yx: float = g.yari.x * c + g.yari.y * sn
	var yz: float = g.yari.x * sn + g.yari.y * c
	var r := Rect2(g.position.x - yx, g.position.z - yz, 2.0 * yx, 2.0 * yz)
	var kenar: Array = _h["rihtim_kenar"]
	match rihtim:
		0:
			r = r.expand(Vector2(kenar[0], g.position.z))
		1:
			r = r.expand(Vector2(kenar[1], g.position.z))
		2:
			r = r.expand(Vector2(g.position.x, 0.0))
		3:
			r = r.expand(Vector2(-150.0, g.position.z))
		4:
			r = r.expand(Vector2(kenar[1] - 2.0, g.position.z))
	var k := DenizYolu.kutu(r.get_center(), 0.0, r.size.x * 0.5, r.size.y * 0.5)
	k["acik"] = [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.LEFT, Vector2.LEFT][rihtim]
	return k


## ekip: birlikte calisan romorkorler, su: gidebilecekleri alan.
func _romorkorler(gorseller: Dictionary, dt: float, ekip: Array, su: Rect2) -> void:
	var tanker: bool = ekip[0] == 2
	var olc: float = _rom[0]["g"].scale.x
	var yari := Vector2(4.1, 10.4) * olc
	var gemi := []                  # govdeler
	for g in gorseller.values():
		gemi.append(DenizYolu.kutu(Vector2(g.position.x, g.position.z), g.rotation.y, g.yari.x, g.yari.y))
	var hedefler: Array = [null, null, null]
	var bagli: Array = [null, null, null]       # halatla baglanilan gemi
	var cekilen := {}               # gemi donusunu bitirene kadar bekleme yerine donen
	var esas := false
	var serit := {}                 # manevradaki gemi ile rihtimi arasindaki su: romorkor girmez
	for g in gorseller.values():
		var gm: Gemi = g.gemi
		if gm.sivi() != tanker:
			continue
		var it := gm.durum == Gemi.Durum.YANASMA
		var cek := gm.durum == Gemi.Durum.AYRILMA and not gm.kacti and gm.ilerleme() < (0.4 if tanker else 0.62)
		if gm.dev():
			# dev gemi acikta kendi gider; romorkorler yalniz rihtim onunde calisir
			it = it and gm.ilerleme() > 0.62
			cek = cek and gm.ilerleme() < 0.25
		var kars := gm.durum == Gemi.Durum.GIRIS and gm.ilerleme() > 0.55 and not tanker and gm.dokme()
		if it or cek:
			serit = _serit(g, gm.rihtim)
		if it or cek or (kars and not esas):
			esas = esas or not kars
			# 2. rihtimda ve tanker rihtiminda acik su geminin diger yaninda
			var yan := -1.0 if gm.rihtim in [1, 3, 4] and not kars else 1.0
			for i: int in ekip:
				var z: float = g.yari.y * (0.12 if tanker else (0.59 if i == 0 else -0.59) * (0.6 if gm.dev() else 1.0))
				# arada gozle gorulur su kalir; geminin yukunu halat tasir
				var x: float = g.yari.x + (PAY_ARKA if yan * _arka < 0.0 else PAY) + yari.y
				var aci := -90.0
				if kars:
					# ikisi de acik su tarafinda: yanasirken gemiyle rihtim arasinda kalmazlar
					x = g.yari.x + 18.6
					z = 26.0 if i == 0 else -14.0
					aci = 0.0
				elif it and gm.ilerleme() < 0.35:
					x += 2.5
					aci = -35.0
				elif cek and gm.ilerleme() < 0.3:
					x += 6.0
					aci = 90.0
				x *= yan
				aci *= yan
				var yon: float = g.rotation.y + deg_to_rad(aci)
				# burnu donene kadar biraz acikta durur
				x += yan * clampf(absf(angle_difference(_rom[i]["n"].rotation.y, yon)) * 5.0, 0.0, 3.0)
				var p: Vector3 = g.to_global(Vector3(x, 0, z))
				if gm.rihtim == 2 and it:
					# 3. rihtim: gemi donerek yanasir, romorkorler hep arkasinda (acik su tarafinda) kalip iter;
					# onunde kalan romorkor bekleme yerine cekilir, gemi gecince arkasina gecer
					var c := absf(cos(g.rotation.y))
					var sn := absf(sin(g.rotation.y))
					p = g.position + Vector3((1.0 if i == 0 else -1.0) * maxf(g.yari.y * 0.59 * sn, 9.0), 0, -(g.yari.y * c + g.yari.x * sn + PAY_ARKA + yari.y))
					yon = 0.0
					# batida kalan romorkor yetisemez: gemi donusunu bitirene kadar bekleme yerinde durur
					if gm.ilerleme() < 0.93 and _rom[i]["n"].position.x < 74.0 and _rom[i]["n"].position.z > g.position.z:
						var bk: Array = _bekleme(i)
						hedefler[i] = [Vector2(bk[0], bk[1]), deg_to_rad(bk[2])]
						cekilen[i] = true
						continue
					if gm.ilerleme() < 0.72:
						# gemi donerken supurecegi suyun disinda, dogu tarafinda bekler
						hedefler[i] = [Vector2(142.0 + 19.0 * i, -112.0), PI]
						continue
				hedefler[i] = [Vector2(p.x, p.z), yon]
				bagli[i] = g if not kars else null
	var yol := su.grow_individual(-5.2, 0.0, -5.2, -5.2)
	for i: int in ekip:
		var r: Dictionary = _rom[i]
		var n: Node3D = r["n"]
		var b: Array = _bekleme(i)
		var h: Array = hedefler[i] if hedefler[i] else [Vector2(b[0], b[1]), deg_to_rad(b[2])]
		var p := Vector2(n.position.x, n.position.z)
		# hedef gemiyle birlikte yuruyorsa onunla ayni hizda gider
		var once: Vector2 = r.get("h", h[0])
		if dt > 0.0:
			var kay: Vector2 = h[0] - once
			if p.distance_to(once) < 12.0 and kay.length() < 20.0 * dt:
				p += kay
			r["h"] = h[0]
			r["t"] = r.get("t", 0.0) - dt
			if r["t"] <= 0.0 or p.distance_to(r["ara"]) < 1.0:
				r["t"] = 0.35
				var engel := gemi.map(func(k: Dictionary) -> Dictionary: return DenizYolu.sis(k, yari.y + PAY - 1.2, yari.y + PAY + 3.0))
				r["ara"] = DenizYolu.ara_nokta(p, h[0], engel, yol)
				if not serit.is_empty() and hedefler[i] and not cekilen.has(i):
					var ac2: Vector2 = serit["acik"]
					var en := Vector2(ac2.y, ac2.x).abs()
					var ya: float = serit["a"] * absf(ac2.x) + serit["b"] * absf(ac2.y)
					var ye: float = serit["a"] * en.x + serit["b"] * en.y + yari.y + 1.0
					var u: Vector2 = p - serit["p"]
					var sg := DenizYolu.sis(serit, yari.y + 1.0, yari.y + 1.0)
					# geminin acik su yaninda degilse once o yana gecer; gemi ile rihtim arasindan gecmez
					if u.dot(ac2) < ya:
						if DenizYolu.icinde(serit, p):
							r["ara"] = p + en * ((-ye - 1.0) - u.dot(en))
						elif DenizYolu.icinde(sg, p):
							r["ara"] = p + en * (signf(u.dot(en)) * (ye + 1.0) - u.dot(en)) + ac2 * 16.0
						else:
							var hh: Vector2 = h[0]
							if DenizYolu.icinde(sg, hh):
								hh += ac2 * (ya + yari.y + 2.0 - (hh - serit["p"]).dot(ac2))
							r["ara"] = DenizYolu.ara_nokta(p, hh, engel + [sg], yol)
				r["son"] = r["ara"] == h[0]
			if r["son"]:
				r["ara"] = h[0]
		var ara: Vector2 = r.get("ara", h[0])
		var d := ara - p
		var L := d.length()
		var v_hedef := clampf(L * 0.55, 0.0, 17.0) if r.get("son", true) else 13.0
		r["v"] = move_toward(r["v"], v_hedef, dt * 7.0)
		if L > 0.01 and dt > 0.0:
			p += d / L * minf(L, r["v"] * dt)
		var aci: float = h[1]
		if p.distance_to(h[0]) > 9.0 and L > 0.5:
			aci = atan2(d.x, d.y)
		var aci0 := n.rotation.y
		# duvar dibinde yan donemez, duvara paralel gider
		if p.x - su.position.x < yari.y + 1.5 or su.end.x - p.x < yari.y + 1.5:
			aci = PI * roundf(aci0 / PI)
		n.rotation.y = lerp_angle(n.rotation.y, aci, 1.0 - exp(-dt * 1.9))
		n.rotation.z = sin(_t * 1.3 + i * 2.0) * 0.022
		# hicbir govdenin icine giremez: gemiler, diger romorkor, rihtim duvarlari
		var oteki: Array = []
		for j: int in ekip:
			if j != i and _rom[j].has("kutu"):
				oteki.append(_rom[j]["kutu"])
		var ac := n.rotation.y
		var pay := Vector2(absf(cos(ac)) * yari.x + absf(sin(ac)) * yari.y, absf(sin(ac)) * yari.x + absf(cos(ac)) * yari.y)
		var ic := Rect2(su.position.x + pay.x, su.position.y, su.size.x - 2.0 * pay.x, su.size.y - pay.y)
		# once genis payla, sikisirsa dar payla itilir
		# yerinde bekleyen romorkor yanindan gecen gemi icin duvara itilmez
		for bosluk: float in ([0.5] if L < 1.0 and bagli[i] == null else [PAY - 0.6, 0.5]):
			var q := p
			var rahat := false
			for tur in 14:
				var ilk := q
				for k in gemi:
					q += DenizYolu.itme(DenizYolu.kutu(q, ac, yari.x + bosluk, yari.y + bosluk), k)
				for k in oteki:
					q += DenizYolu.itme(DenizYolu.kutu(q, ac, yari.x + 0.4, yari.y + 0.4), k)
				q = q.clamp(ic.position, ic.end)
				if q == ilk:
					rahat = true
					break
			if rahat or bosluk == 0.5:
				p = q
				break
		# gemiyle duvar arasinda kaldiysa gemi boyunca disari kayar
		for k in gemi:
			if DenizYolu.itme(DenizYolu.kutu(p, n.rotation.y, yari.x, yari.y), k) != Vector2.ZERO:
				var u: float = (p - k["p"]).dot(k["z"])
				p += k["z"] * (signf(u) * (k["b"] + yari.y + 0.5) - u)
		# iki romorkor hala degiyorsa bu adimda yerinde kalir
		if not oteki.is_empty() and DenizYolu.itme(DenizYolu.kutu(p, ac, yari.x, yari.y), oteki[0]) != Vector2.ZERO:
			var eski := DenizYolu.kutu(Vector2(n.position.x, n.position.z), aci0, yari.x, yari.y)
			if (gemi + oteki).all(func(k: Dictionary) -> bool: return DenizYolu.itme(eski, k) == Vector2.ZERO):
				p = eski["p"]
				n.rotation.y = aci0
				r["v"] = 0.0
		# son soz gemilerin: hizli donen govde bu adimda yetistiyse onunden cekilir
		for tur in 6:
			var ilk := p
			for k in gemi:
				p += DenizYolu.itme(DenizYolu.kutu(p, n.rotation.y, yari.x + 0.3, yari.y + 0.3), k) * 1.02
			if p == ilk:
				break
		# itilince karaya ya da oteki romorkore degdiyse: once donmeden kayar, o da olmazsa eski yerinde kalir
		var yeni := DenizYolu.kutu(p, n.rotation.y, yari.x, yari.y)
		if not _suda(yeni, su) or oteki.any(func(k: Dictionary) -> bool: return DenizYolu.itme(yeni, k) != Vector2.ZERO):
			for yer: Vector2 in [p, Vector2(n.position.x, n.position.z)]:
				var dene := DenizYolu.kutu(yer, aci0, yari.x, yari.y)
				if _suda(dene, su) and (gemi + oteki).all(func(k: Dictionary) -> bool: return DenizYolu.itme(dene, k) == Vector2.ZERO):
					p = yer
					n.rotation.y = aci0
					break
			var son := DenizYolu.kutu(p, n.rotation.y, yari.x, yari.y)
			for k in oteki:
				var it := DenizYolu.itme(son, k) * 1.05
				if it != Vector2.ZERO and gemi.all(func(g: Dictionary) -> bool: return DenizYolu.itme(DenizYolu.kutu(p + it, n.rotation.y, yari.x, yari.y), g) == Vector2.ZERO):
					p += it
		r["kutu"] = DenizYolu.kutu(p, n.rotation.y, yari.x, yari.y)
		n.position = Vector3(p.x, _h["su_y"] - 0.25 + sin(_t * 1.6 + i) * 0.1, p.y)
		r["iz"].guncelle(maxf(r["v"], 6.5 if hedefler[i] and L < 6.0 and dt > 0 else 0.0), dt)
		_halat(r, bagli[i], olc)


## Kutu iki yandaki ve guneydeki duvarlara degmiyor mu?
func _suda(k: Dictionary, su: Rect2) -> bool:
	var c: float = absf(k["x"].x) * k["a"] + absf(k["z"].x) * k["b"]
	var d: float = absf(k["x"].y) * k["a"] + absf(k["z"].y) * k["b"]
	return k["p"].x - c >= su.position.x and k["p"].x + c <= su.end.x and k["p"].y + d <= su.end.y


## Romorkorun gemiye bagli halati: gemiye bakan ucundan bordaya gerilir.
func _halat(r: Dictionary, g: GemiGorsel, olc: float) -> void:
	var o: MeshInstance3D = r["halat"]
	o.visible = false
	if g == null:
		return
	var n: Node3D = r["n"]
	var y := g.to_local(n.global_position)
	var bas := n.to_global(Vector3(0, 3.0, 9.4) * olc)
	var kic := n.to_global(Vector3(0, 3.0, -9.4) * olc)
	var borda := g.to_global(Vector3(signf(y.x) * (g.yari.x - 0.3), 9.6 if g.gemi.dev() else 6.6 if not g.gemi.konteyner() else 5.4, clampf(y.z, 8.0 - g.yari.y, g.yari.y - 14.0)))
	var u := bas if bas.distance_to(borda) < kic.distance_to(borda) else kic
	var d := borda - u
	if d.length() > 17.0 or absf(y.x) < g.yari.x + 1.0:
		return
	o.visible = true
	o.position = (u + borda) * 0.5
	o.transform.basis = Basis(Quaternion(Vector3.UP, d.normalized())).scaled_local(Vector3(1, d.length(), 1))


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
