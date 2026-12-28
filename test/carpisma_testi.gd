extends Node
## Hareketli hicbir sey bir digerinin icinden gecmemeli: gemiler, romorkorler, tekneler, kamyonlar, yol trafigi.
## godot --headless --path . res://test/carpisma_testi.tscn   (ortam: TOHUM, DK, KUR=0|1|2; 2: konteyner terminali de acik)
## Sabit yapilarla cakisma icin: python3 araclar/yol_denetimi.py

const ADIM := 1.0 / 15.0

var _say := {}


func _ready() -> void:
	var tohum := int(OS.get_environment("TOHUM")) if OS.get_environment("TOHUM") != "" else 1
	var dk := float(OS.get_environment("DK")) if OS.get_environment("DK") != "" else 25.0
	var sim := LimanSim.new(Veri, tohum)
	var rng := RandomNumberGenerator.new()
	rng.seed = tohum
	if OS.get_environment("KUR") != "0":
		sim.liman_seviyesi = 17
		for id in {"rihtim2": 1, "vinc1": 8, "vinc1b": 1, "bant": 5, "silo": 3, "dolum": 2, "kamyon1": 7, "kamyon2": 3, "vinc2": 4, "romorkor": 3}:
			sim.gl.seviye[id] = {"rihtim2": 1, "vinc1": 8, "vinc1b": 1, "bant": 5, "silo": 3, "dolum": 2, "kamyon1": 7, "kamyon2": 3, "vinc2": 4, "romorkor": 3}[id]
		if OS.get_environment("KUR") == "2":
			sim.liman_seviyesi = 30
			for id in ["konteyner", "sts2"]:
				sim.gl.seviye[id] = 1
			if tohum % 2:
				for id in ["sts", "istifci", "cekici", "saha", "soguk", "kapi"]:
					sim.gl.seviye[id] = sim.gl.tanim[id]["seviyeler"].size() - 1
		sim._uygula()
	sim._gemi_no = 3
	var d := Dunya.new()
	add_child(d)
	d.kur(sim)
	var gemi_say := {}
	for i in int(dk * 60.0 / ADIM):
		sim.ilerlet(ADIM)
		if i % 60 == 0:
			# arada bir gemiye rihtim verilmez, kizip gider
			for g in sim.gemiler:
				if g.durum == Gemi.Durum.DEMIR and g.rihtim < 0 and g.no % 5 != 4 and i * ADIM > 40.0:
					sim.rihtim_ver(g, sim.onerilen_rihtim(g))
		d.guncelle(ADIM, ADIM)
		for g in sim.gemiler:
			gemi_say[g.no] = true
		if OS.get_environment("IZ") != "" and i % 30 == 0 and i * ADIM >= float(OS.get_environment("IZ")):
			var y := []
			for g in sim.gemiler:
				if g.durum in [Gemi.Durum.YANASMA, Gemi.Durum.AYRILMA, Gemi.Durum.BAGLAMA]:
					y.append("%s r%d %s %.2f" % [d.gemiler[g.no].position.round(), g.rihtim, Gemi.Durum.keys()[g.durum], g.ilerleme()])
			print("%.0f rom %s %s | %s" % [i * ADIM, d.cevre._rom[0]["n"].position.round(), d.cevre._rom[1]["n"].position.round(), y])
		if i % 3 == 0:
			_bak(d, i * ADIM)
	print("gemi %d, kacan %d" % [gemi_say.size(), sim.kacan_gemi])
	for k in _say:
		var s: Dictionary = _say[k]
		print("  CAKISMA %-28s %5d adim, ilk %.1f sn, yer %s" % [k, s["n"], s["t"], s["yer"].slice(0, 5)])
	print("carpisma: ", "TAMAM" if _say.is_empty() else "%d TUR" % _say.size())
	get_tree().quit(0 if _say.is_empty() else 1)


## [tur, no, merkez, yon, yari en, arka, on]
func _kutu(l: Array, tur: String, no: int, n: Node3D, en: float, arka: float, on: float) -> void:
	var t := n.global_transform
	var x := Vector2(t.basis.x.x, t.basis.x.z).normalized()
	var z := Vector2(t.basis.z.x, t.basis.z.z).normalized()
	var p := Vector2(t.origin.x, t.origin.z)
	l.append({"tur": tur, "no": no, "p": p + z * (arka + on) * 0.5, "x": x, "z": z, "a": en, "b": (on - arka) * 0.5, "r": Vector2(en, (on - arka) * 0.5).length()})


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
	for i in 2:
		var n: Node3D = d.cevre._rom[i]["n"]
		var o: float = d.cevre._rom[i]["g"].scale.x
		_kutu(su, "romorkor", 1000 + i, n, 4.0 * o, -10.2 * o, 10.2 * o)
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
		for i in 2:
			_kutu(kara, "istifci", 9000 + i, d.kont._makine[i]["n"], 2.0, -5.0, 3.0)
		for i in ko.vincler.size():
			for z in [4.0, 22.0]:
				_duz(kara, "sts", 9100 + i, Vector2(ko.vincler[i]["x"], z), 11.2, 0.9)
		for i in ko.yigin.size():
			if not ko.yigin[i].is_empty():
				var y := ko.yer_konum(i, 0)
				_duz(sabit, "saha_kutu", 9200, Vector2(y.x, y.z), 6.1, 1.4)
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
