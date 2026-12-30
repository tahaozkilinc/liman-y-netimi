extends Node
## Hareketli hicbir sey bir digerinin icinden gecmemeli: gemiler, romorkorler, tekneler, kamyonlar, yol trafigi.
## godot --headless --path . res://test/carpisma_testi.tscn   (ortam: LIMAN, TOHUM, DK, HIZ=1|2|3, KISA=1 konteyner ve ihracat gemileri cabuk kalkar, KUR=0..5; 2: konteyner terminali, 3: sivi terminali ve demiryolu, 4: derin su rihtimi, 5: fabrika ve yolcu terminali de acik)
## Sabit yapilarla cakisma icin: python3 araclar/yol_denetimi.py

const ADIM := 1.0 / 15.0

## araclar/model/harita.py icindeki liman kara parcalari
const KARA := [Rect2(-149.4, -264.4, 162.8, 409), Rect2(-32.0, -317.4, 45.4, 54), Rect2(-149.4, 0.6, 479, 144), Rect2(198.6, -129.4, 131, 274), Rect2(196.6, -264.4, 103, 89), Rect2(300.6, -264.4, 29, 409), Rect2(361.6, -454.0, 8.8, 180), Rect2(350.6, -290, 41, 60)]

var _kara: Array = []             ## bu limanin karalari: {p, x, z, a, b, r}; _bolge_kara: kiyi cokgenleri
var _kiyi: Array[PackedVector2Array] = []
var _say := {}
var _hrk := []                     ## romorkor hareketi: [hiz, yana hiz, donus derece/sn] (oyun saniyesiyle)
var _on := {}
var _it := {}                      ## rihtim -> [yanasan gemi, en az bir romorkorun yaslandigi]
var _ity := {}
var _cek := {}                     ## kalkan gemi -> [rihtim, halatli romorkor, romorkor icin bekleme sn]


func _ready() -> void:
	var tohum := int(OS.get_environment("TOHUM")) if OS.get_environment("TOHUM") != "" else 1
	var dk := float(OS.get_environment("DK")) if OS.get_environment("DK") != "" else 25.0
	var hiz := float(OS.get_environment("HIZ")) if OS.get_environment("HIZ") != "" else 1.0     # oyundaki 1x, 2x, 3x
	if OS.get_environment("LIMAN") != "":
		assert(Veri.liman_sec(OS.get_environment("LIMAN")))
	var kl: Array = KARA
	if Veri.tasinmis:
		kl = []
		for ad: String in Veri.harita["bloklar"]:
			if not ad.begins_with("_"):
				for r: Array in Veri.harita["bloklar"][ad]["kara"]:
					var q := Veri.yer_alan(r, ad)
					kl.append(Rect2(q[0], q[1], q[2] - q[0], q[3] - q[1]).grow(-0.6))
		var ik := Veri.yer_alan(Veri.harita["yolcu"]["iskele"], "yolcu")
		kl.append(Rect2(ik[0], ik[1], ik[2] - ik[0], ik[3] - ik[1]))
		for k: Dictionary in Veri.harita["plan"]["karalar"]:
			var c: PackedVector2Array = []
			for q: Array in k["cizgi"]:
				c.append(Vector2(q[0], q[1]))
			_kiyi.append(c)
		for k: Dictionary in Veri.harita["plan"]["dalgakiran"]:
			var c: PackedVector2Array = []
			for q: Array in k["cizgi"]:
				c.append(Vector2(q[0], q[1]))
			_kiyi.append_array(Geometry2D.offset_polyline(c, 8.0))
	for r: Rect2 in kl:
		_kara.append({"p": r.get_center(), "x": Vector2.RIGHT, "z": Vector2.DOWN, "a": r.size.x * 0.5, "b": r.size.y * 0.5, "r": r.size.length() * 0.5})
	var sim := LimanSim.new(Veri, tohum)
	var rng := RandomNumberGenerator.new()
	rng.seed = tohum
	if OS.get_environment("KUR") != "0":
		sim.liman_seviyesi = 17
		for id in {"rihtim2": 1, "vinc1": 8, "vinc1b": 1, "bant": 5, "silo": 3, "dolum": 2, "kamyon1": 7, "kamyon2": 3, "vinc2": 4, "romorkor": 3}:
			sim.gl.seviye[id] = {"rihtim2": 1, "vinc1": 8, "vinc1b": 1, "bant": 5, "silo": 3, "dolum": 2, "kamyon1": 7, "kamyon2": 3, "vinc2": 4, "romorkor": 3}[id]
		if OS.get_environment("KUR") in ["2", "3", "4", "5"]:
			sim.liman_seviyesi = 30
			for id in ["konteyner", "sts2", "ihracat"] + (["refakat"] if tohum % 2 else []):
				sim.gl.seviye[id] = 1
			if tohum % 2:
				for id in ["sts", "istifci", "cekici", "saha", "soguk", "kapi"]:
					sim.gl.seviye[id] = sim.gl.tanim[id]["seviyeler"].size() - 1
		if OS.get_environment("KUR") in ["3", "4", "5"]:
			sim.liman_seviyesi = 41
			for id in ["sivi", "demiryolu"]:
				sim.gl.seviye[id] = 1
			if tohum % 2:
				for id in ["pompa", "tank", "kamyon3", "vagon", "lokomotif", "istasyon"]:
					sim.gl.seviye[id] = sim.gl.tanim[id]["seviyeler"].size() - 1
		if OS.get_environment("KUR") in ["4", "5"]:
			sim.liman_seviyesi = 50
			sim.gl.seviye["derin"] = 1
			for id in ["dvinc", "dbant", "dyigin"]:
				sim.gl.seviye[id] = sim.gl.tanim[id]["seviyeler"].size() - 1
		if OS.get_environment("KUR") == "5":
			sim.liman_seviyesi = 56
			for id in ["fabrika", "yolcu"]:
				sim.gl.seviye[id] = 1
			for id in ["fhat", "fpaket", "ysalon", "ycarsi"]:
				sim.gl.seviye[id] = sim.gl.tanim[id]["seviyeler"].size() - 1
		sim._uygula()
	sim._gemi_no = 3
	var d := Dunya.new()
	add_child(d)
	d.kur(sim)
	var gemi_say := {}
	for i in int(dk * 60.0 / ADIM / hiz):
		sim.ilerlet(ADIM * hiz)
		if i % int(60 / hiz) == 0:
			# arada bir gemiye rihtim verilmez, kizip gider
			for g in sim.gemiler:
				if g.durum == Gemi.Durum.DEMIR and g.rihtim < 0 and g.no % 5 != 4 and i * ADIM * hiz > 40.0:
					sim.rihtim_ver(g, sim.onerilen_rihtim(g))
		d.guncelle(ADIM, ADIM * hiz)
		if OS.get_environment("KISA") != "":
			# yukleme ve bosaltma 40 sn surer: manevralar cogalsin
			for g in sim.gemiler:
				if g.durum == Gemi.Durum.CALISMA and g.t > 40.0 and (g.konteyner() or g.yukle):
					g.kutular.clear()
					g.ihrac_no.clear()
					g.ihrac = g.yuklenen.size()
					g.ambar = g.ambar_ilk.duplicate()
		if not sim.ihracat.siparis.is_empty() and sim.ihracat.siparis["asama"] == "teklif":
			sim.ihracat.kabul(sim)
		for g in sim.gemiler:
			if RomorkorFilo.cekilir(g) and g.durum == Gemi.Durum.AYRILMA and not _cek.has(g.no):
				_cek[g.no] = [g.rihtim, d.cevre.filo.tek.filter(func(q: Dictionary) -> bool: return q["gemi"] == g.no).size(), roundi(g.halat_t)]
		for g in sim.gemiler:
			if g.durum == Gemi.Durum.YANASMA or g.durum == Gemi.Durum.BAGLAMA:
				_ity[g.no] = [g.rihtim, _ity.get(g.no, [0, false])[1] or d.cevre.filo.tek.any(func(q: Dictionary) -> bool: return q["gemi"] == g.no)]
		for j in d.cevre.filo.tek.size():
			var rn: Node3D = d.cevre.filo.tek[j]["n"]
			if not rn.visible:
				continue
			var yp := Vector2(rn.position.x, rn.position.z)
			if _on.has(j):
				var hz: Vector2 = (yp - _on[j][0]) / (ADIM * hiz)
				var pr := Vector2(sin(_on[j][1]), cos(_on[j][1]))
				_hrk.append([hz.length(), absf(hz.cross(pr)), absf(rad_to_deg(angle_difference(_on[j][1], rn.rotation.y))) / (ADIM * hiz), hz.dot(pr)])
			_on[j] = [yp, rn.rotation.y]
		for g in sim.gemiler:
			if not gemi_say.has(g.no) and d.gemiler.has(g.no):
				# denetim kutusu gercek govdeden kucuk olmasin
				var ab := (Malzeme.aglar(g.model)["govde"] as Mesh).get_aabb()
				if ab.size.x * 0.5 > d.gemiler[g.no].yari.x + 0.6 or maxf(ab.end.z, -ab.position.z) > d.gemiler[g.no].yari.y + 0.6:
					print("  GOVDE KUTUDAN BUYUK %s: %s, kutu %s" % [g.model, ab, d.gemiler[g.no].yari])
			gemi_say[g.no] = true
		if OS.get_environment("IZ") != "" and i % 30 == 0 and i * ADIM * hiz >= float(OS.get_environment("IZ")):
			var y := []
			for g in sim.gemiler:
				if g.durum in [Gemi.Durum.GIRIS, Gemi.Durum.DEMIR, Gemi.Durum.YANASMA, Gemi.Durum.AYRILMA, Gemi.Durum.BAGLAMA]:
					y.append("%s %s r%d %s %.2f" % [g.model, d.gemiler[g.no].position.round(), g.rihtim, Gemi.Durum.keys()[g.durum], g.ilerleme()])
			print("%.0f rom %s %s | %s" % [i * ADIM * hiz, d.cevre.filo.tek[0]["n"].position.round(), d.cevre.filo.tek[1]["n"].position.round(), y])
		if OS.get_environment("IZ_ROM") != "" and i % 15 == 0:
			for g in sim.gemiler:
				if g.durum in [Gemi.Durum.YANASMA, Gemi.Durum.BAGLAMA, Gemi.Durum.KAPAMA, Gemi.Durum.AYRILMA] and d.gemiler.has(g.no) and i * ADIM * hiz >= float(OS.get_environment("IZ_ROM")):
					var is_: Dictionary = d.cevre.filo._isler.get(g.no, {})
					print("%.0f r%d d%d %s %.2f sakin %.2f | %s" % [i * ADIM * hiz, g.rihtim, g.durum, d.gemiler[g.no].simdi().round(), g.ilerleme(), is_.get("sakin", -1), d.cevre.filo.tek.map(func(q: Dictionary) -> String: return "%s %.0f v%.1f faz%d gemi%d hedef%s ara%s" % [q["p"].round(), rad_to_deg(q["a"]), q["v"], q.get("faz", 0), q["gemi"], q.get("hedef", Vector2.ZERO).round(), d.cevre.filo._plan_yeri(q, 3.2).round()])])
		if OS.get_environment("IZ_GEMI") != "" and absf(i * ADIM * hiz - float(OS.get_environment("IZ_GEMI"))) < 3.0:
			print("%.1f %s" % [i * ADIM * hiz, d.gemiler.values().map(func(q: GemiGorsel) -> String: return "%s r%d d%d %.2f %s yari %s" % [q.gemi.model, q.gemi.rihtim, q.gemi.durum, q.gemi.ilerleme(), q.simdi().round(), q.yari])])
		if i % 3 == 0 or hiz > 1.0:
			_bak(d, i * ADIM * hiz)
	var hr := _hrk.filter(func(q: Array) -> bool: return q[0] > 0.3)
	for e in [[0, "hiz m/sn"], [1, "yana kayma m/sn"], [2, "donus derece/sn"]]:
		var l := hr.map(func(q: Array) -> float: return q[e[0]])
		l.sort()
		if l.is_empty():
			break
		print("romorkor %-16s orta %5.1f  yuzde95 %5.1f  yuzde99 %5.1f  en cok %6.1f" % [e[1], l[l.size() / 2], l[int(l.size() * 0.95)], l[int(l.size() * 0.99)], l[-1]])
	print("romorkor sicrama (30 m/sn ustu) %d, yuruyus %d adim" % [hr.filter(func(q: Array) -> bool: return q[0] > 30.0).size(), hr.size()])
	for q in _ity.values():
		var e: Array = _it.get_or_add(q[0], [0, 0])
		e[0] += 1
		e[1] += int(q[1])
	var fl := d.cevre.filo
	print("rota: %d kez, ortalama %.1f ms, en cok %.1f ms" % [fl.plan_say, fl.plan_us / 1000.0 / maxi(fl.plan_say, 1), fl.plan_en / 1000.0])
	print("rihtim: [yanasan, romorkorun ittigi] ", _it)
	print("halatla cekilen kalkislar [rihtim, romorkor, bekleme]: ", _cek.values())
	print("gemi %d, kacan %d" % [gemi_say.size(), sim.kacan_gemi])
	for k in _say:
		var s: Dictionary = _say[k]
		print("  CAKISMA %-28s %5d adim, ilk %.1f sn, yer %s" % [k, s["n"], s["t"], s["yer"].slice(0, 5)])
	print("carpisma: ", "TAMAM" if _say.is_empty() else "%d TUR" % _say.size())
	get_tree().quit(0 if _say.is_empty() else 1)


## Gemi govdesinden rihtim duvarina kadar olan su (dunya eksenlerinde kutu).
func _serit(g: GemiGorsel, rihtim: int) -> Dictionary:
	var c := absf(cos(g.rotation.y))
	var sn := absf(sin(g.rotation.y))
	var yx: float = g.yari.x * c + g.yari.y * sn
	var yz: float = g.yari.x * sn + g.yari.y * c
	var r := Rect2(g.position.x - yx, g.position.z - yz, 2.0 * yx, 2.0 * yz)
	var kenar: Array = Veri.harita["rihtim_kenar"]
	if Veri.tasinmis:
		# rihtim duvari: geminin durdugu yerden bloga dogru
		var bt := Veri.blok_t(Veri.RIHTIM_BLOK[rihtim])
		var y := bt.affine_inverse() * Vector3(g.position.x, 0, g.position.z)
		var w := bt * ([Vector3(kenar[0], 0, y.z), Vector3(kenar[1], 0, y.z), Vector3(y.x, 0, 0), Vector3(-150, 0, y.z), Vector3(float(kenar[1]) - 2.0, 0, y.z), Vector3(kenar[0], 0, y.z)][rihtim] as Vector3)
		r = r.expand(Vector2(w.x, w.z))
		return DenizYolu.kutu(r.get_center(), 0.0, r.size.x * 0.5, r.size.y * 0.5)
	r = r.expand([Vector2(kenar[0], g.position.z), Vector2(kenar[1], g.position.z), Vector2(g.position.x, 0.0), Vector2(-150.0, g.position.z), Vector2(kenar[1] - 2.0, g.position.z), Vector2(kenar[0], g.position.z)][rihtim])
	return DenizYolu.kutu(r.get_center(), 0.0, r.size.x * 0.5, r.size.y * 0.5)


## [tur, no, merkez, yon, yari en, arka, on]
func _kutu(l: Array, tur: String, no: int, n: Node3D, en: float, arka: float, on: float) -> void:
	var t := n.global_transform
	var x := Vector2(t.basis.x.x, t.basis.x.z).normalized()
	var z := Vector2(t.basis.z.x, t.basis.z.z).normalized()
	var p := Vector2(t.origin.x, t.origin.z)
	l.append({"tur": tur, "no": no, "p": p + z * (arka + on) * 0.5, "x": x, "z": z, "a": en, "b": (on - arka) * 0.5, "r": Vector2(en, (on - arka) * 0.5).length()})


func _arac(l: Array, tur: String, no: int, q: Dictionary, en: float) -> void:
	var z := Vector2(sin(q["a"]), cos(q["a"]))
	if Veri.tasinmis:
		var t := Veri.blok_t(Veri.blok(q["p"].x, q["p"].y))
		var y := t * Vector3(q["p"].x, 0, q["p"].y)
		var w := t.basis * Vector3(z.x, 0, z.y)
		q = {"p": Vector2(y.x, y.z), "boy": q["boy"]}
		z = Vector2(w.x, w.z)
	l.append({"tur": tur, "no": no, "p": q["p"], "x": Vector2(z.y, -z.x), "z": z, "a": en, "b": q["boy"].y - 0.1, "r": q["boy"].length()})


func _duz(l: Array, tur: String, no: int, p: Vector2, en: float, boy: float) -> void:
	l.append({"tur": tur, "no": no, "p": p, "x": Vector2.RIGHT, "z": Vector2.DOWN, "a": en, "b": boy, "r": Vector2(en, boy).length()})


static func _degiyor(a: Dictionary, b: Dictionary) -> bool:
	var d: Vector2 = b["p"] - a["p"]
	if d.length() > a["r"] + b["r"]:
		return false
	for e in [a["x"], a["z"], b["x"], b["z"]]:
		var ra: float = absf(e.dot(a["x"])) * a["a"] + absf(e.dot(a["z"])) * a["b"]
		var rb: float = absf(e.dot(b["x"])) * b["a"] + absf(e.dot(b["z"])) * b["b"]
		if absf(d.dot(e)) > ra + rb - 0.05:
			return false
	return true


func _bak(d: Dunya, t: float) -> void:
	var su := []
	var kara := []
	for g in d.gemiler.values():
		_kutu(su, "gemi" + ("_kacan" if g.gemi.kacti else ["_giris", "_demir", "_yanasma", "", "", "", "_ayrilma", ""][g.gemi.durum]), g.gemi.no, g, g.yari.x - 0.15, -g.yari.y, g.yari.y)
	if d.yolcu and d.yolcu.gemi.visible:
		_kutu(su, "kruvaziyer", 900, d.yolcu.gemi, YolcuGorsel.YARI.x - 0.15, -YolcuGorsel.YARI.y, YolcuGorsel.YARI.y)
	for i in d.cevre.filo.tek.size():
		var n: Node3D = d.cevre.filo.tek[i]["n"]
		if not n.visible:
			continue
		var o: float = d.cevre.filo.tek[i]["g"].scale.x
		_kutu(su, "romorkor", 1000 + i, n, 4.0 * o, -10.2 * o, 10.2 * o)
	# denizdeki hicbir sey karaya ya da binaya girmemeli (rihtim duvari payi 0.6 m)
	for q in su:
		var degen: bool = _kara.any(func(kr: Dictionary) -> bool: return _degiyor(q, kr))
		if not degen and not _kiyi.is_empty():
			var c: PackedVector2Array = []
			for u in [[-1, -1], [1, -1], [1, 1], [-1, 1]]:
				c.append(q["p"] + q["x"] * q["a"] * u[0] + q["z"] * q["b"] * u[1])
			degen = _kiyi.any(func(k: PackedVector2Array) -> bool: return not Geometry2D.intersect_polygons(c, k).is_empty())
		if degen:
			if true:
				var kk: String = q["tur"] + " KARADA"
				if not _say.has(kk):
					_say[kk] = {"n": 0, "t": t, "yer": []}
					print("%.0f sn KARADA %s no %s yer %s kutu %.1f x %.1f" % [t, q["tur"], q.get("no", "?"), q["p"], q["a"], q["b"]])
				_say[kk]["n"] += 1
				var ky := Vector2i(q["p"] / 20.0) * 20
				if not _say[kk]["yer"].has(ky):
					_say[kk]["yer"].append(ky)
	# romorkor, yanasan gemi ile rihtimin arasinda kalmamali
	for g in d.gemiler.values():
		if g.gemi.durum == Gemi.Durum.YANASMA and g.gemi.ilerleme() > 0.7 and absf(sin(2.0 * g.rotation.y)) < 0.35:
			var se: Dictionary = _serit(d.gemiler[g.gemi.no], g.gemi.rihtim)
			for i in ([2] if g.gemi.rihtim == 3 else [0, 1]):
				var n: Node3D = d.cevre.filo.tek[i]["n"]
				if DenizYolu.icinde(se, Vector2(n.position.x, n.position.z)) and (g.gemi.rihtim != 2 or n.position.z > g.position.z):
					var sk := "romorkor ARADA r%d" % g.gemi.rihtim
					if not _say.has(sk):
						_say[sk] = {"n": 0, "t": t, "yer": []}
					_say[sk]["n"] += 1
					if OS.get_environment("AYRINTI") != "":
						print("%.1f ARADA rom%d %s gemi %s %.0f ilerleme %.2f kutu %s %.0f %.0f" % [t, i, n.position, g.position, rad_to_deg(g.rotation.y), g.gemi.ilerleme(), se["p"], se["a"], se["b"]])
	for i in d.cevre._tekne.size():
		_kutu(su, "tekne", 2000 + i, d.cevre._tekne[i]["n"], 1.5, -4.8, 4.8)
	for no in d._kamyonlar:
		var k: KamyonGorsel = d._kamyonlar[no]
		if k.kamyon.s > 6.0:
			_kutu(kara, "kamyon", no, k, 1.2, -1.6, 4.9)
			_kutu(kara, "kamyon", no, k._dorse, 1.2, -8.8, 0.9)
	for i in d.cevre._trafik.size():
		var a: Dictionary = d.cevre._trafik[i]
		if a["n"].visible:
			_kutu(kara, "trafik", 5000 + i, a["n"], 1.0 if a["d"] == null else 1.2, -2.2, 2.2 if a["d"] == null else 4.9)
			if a["d"]:
				_kutu(kara, "trafik", 5000 + i, a["d"], 1.2, -11.0, 0.9)
	for i in d.cevre.servis.arac.size():
		var a: Dictionary = d.cevre.servis.arac[i]
		if a["durum"] != ServisYolu.EVDE:
			_arac(kara, "oto", 6000 + i, a, 0.95)
	for i in d.cevre.servis._otobus.size():
		var a: Dictionary = d.cevre.servis._otobus[i]
		if a["durum"] != ServisYolu.EVDE and (not Veri.tasinmis or a["dugum"].visible):
			_arac(kara, "otobus", 6900 + i, a, 1.25)
	var sabit := []
	if d.kont:
		var ko := d.sim.konteyner
		for no in d.kont._cekici:
			_kutu(kara, "cekici", 7000 + no, d.kont._cekici[no]["n"], 1.2, -1.5, 4.2)
			_kutu(kara, "cekici", 7000 + no, d.kont._cekici[no]["s"], 1.25, -11.0, 0.9)
		for no in d.kont._tir:
			if ko.tirlar.any(func(q: Dictionary) -> bool: return q["no"] == no and q["s"] > 6.0):
				_kutu(kara, "tir", 8000 + no, d.kont._tir[no]["n"], 1.2, -1.6, 4.9)
				_kutu(kara, "tir", 8000 + no, d.kont._tir[no]["s"], 1.25, -11.0, 0.9)
		for i in d.kont._makine.size():
			_kutu(kara, "istifci", 9000 + i, d.kont._makine[i]["n"], 2.0, -5.0, 3.0)
		for i in ko.vincler.size():
			for z in [4.0, 22.0]:
				_duz(kara, "sts", 9100 + i, Vector2(ko.vincler[i]["x"], z), 11.2, 0.9)
		for i in ko.yigin.size():
			if not ko.yigin[i].is_empty():
				var y := ko.yer_konum(i, 0)
				_duz(sabit, "saha_kutu", 9200, Vector2(y.x, y.z), 6.1, 1.4)
	if d.ray:
		var dy := d.sim.demiryolu
		for kt in dy.katar:
			var k: Dictionary = dy.katar[kt]
			if k["durum"] > 0:
				_duz(kara, "tren_" + kt, 9500 + (1 if kt == "kutu" else 0), Vector2(k["x"] - dy.boy(k) * 0.5, d.ray._h["ray_z"][kt]), dy.boy(k) * 0.5, 1.45)
		for z in [99.0, 121.2]:
			_duz(kara, "ray_vinci", 9510, Vector2(dy.vinc["x"], z), 9.8, 0.55)
	var hareketli := kara.size()
	kara.append_array(sabit)
	for l in [su, kara]:
		for i in (l.size() if l == su else hareketli):
			for j in range(i + 1, l.size()):
				if l[i]["no"] != l[j]["no"] and _degiyor(l[i], l[j]):
					var k: String = l[i]["tur"] + " x " + l[j]["tur"]
					if not _say.has(k):
						_say[k] = {"n": 0, "t": t, "yer": []}
					_say[k]["n"] += 1
					if OS.get_environment("AYRINTI") != "":
						print("%.1f %s  %s %.0f  %s %.0f" % [t, k, l[i]["p"], rad_to_deg(l[i]["z"].angle()), l[j]["p"], rad_to_deg(l[j]["z"].angle())])
					var y := Vector2i(l[i]["p"] / 20.0) * 20
					if not _say[k]["yer"].has(y):
						_say[k]["yer"].append(y)
