extends Node
## Hareketli hicbir sey bir digerinin icinden gecmemeli: gemiler, romorkorler, tekneler, kamyonlar, yol trafigi.
## godot --headless --path . res://test/carpisma_testi.tscn   (ortam: TOHUM, DK, KUR=0|1)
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
		sim._uygula()
	sim._gemi_no = 3
	var d := Dunya.new()
	add_child(d)
	d.kur(sim)
	var gemi_say := {}
	for i in int(dk * 60.0 / ADIM):
		sim.ilerlet(ADIM)
		if i % 60 == 0:
			var g := sim.bekleyen_gemi()
			# arada bir gemiye rihtim verilmez, kizip gider
			if g and g.rihtim < 0 and g.no % 5 != 4:
				sim.rihtim_ver(g, sim.onerilen_rihtim(g))
		d.guncelle(ADIM, ADIM)
		for g in sim.gemiler:
			gemi_say[g.no] = true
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
		_kutu(su, "gemi" + ("_kacan" if g.gemi.kacti else ["_giris", "_demir", "_yanasma", "", "", "", "_ayrilma", ""][g.gemi.durum]), g.gemi.no, g, 8.4, -49.0, 49.0)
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
	for l in [su, kara]:
		for i in l.size():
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
