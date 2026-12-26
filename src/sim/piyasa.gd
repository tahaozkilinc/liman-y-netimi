class_name Piyasa
extends RefCounted
## Mal fiyatlari: carpan, yavas degisen bir hedefe dogru dalgalanarak yurur.

var carpan := {}        ## yuk -> carpan
var hedef := {}
var kalan := {}         ## hedefin kalan adimi
var gecmis := {}        ## yuk -> PackedFloat32Array
var tut := {}           ## yuk -> depoda tutuluyor mu
var _t := 0.0
var _p: Dictionary
var _gun_adim := 24.0


func kur(p: Dictionary, yukler: Dictionary, gun_sn: float) -> void:
	_p = p
	_gun_adim = gun_sn / p["adim_sn"]
	for id in yukler:
		carpan[id] = float(p["ilk_carpan"])
		hedef[id] = 1.0
		kalan[id] = 0
		gecmis[id] = PackedFloat32Array([1.0])
		tut[id] = false


func ilerlet(dt: float, rng: RandomNumberGenerator) -> void:
	_t += dt
	while _t >= _p["adim_sn"]:
		_t -= _p["adim_sn"]
		for id in carpan:
			if kalan[id] <= 0:
				# onceki hedefin uzagina dogru sec ki fiyat yerinde saymasin
				var o: float = (_p["alt"] + _p["ust"]) * 0.5
				hedef[id] = rng.randf_range(_p["alt"], o - 0.06) if hedef[id] > o else rng.randf_range(o + 0.06, _p["ust"])
				kalan[id] = int(rng.randf_range(_p["hedef_gun"][0], _p["hedef_gun"][1]) * _gun_adim)
			kalan[id] -= 1
			carpan[id] = clampf(carpan[id] + (hedef[id] - carpan[id]) * _p["yaklasma"] + rng.randf_range(-1, 1) * _p["oynaklik"], _p["alt"], _p["ust"])
			var g: PackedFloat32Array = gecmis[id]
			g.append(carpan[id])
			while g.size() > int(_p["gecmis"]):
				g.remove_at(0)
			gecmis[id] = g


## 1 yukseliyor, -1 dusuyor, 0 yatay.
func egilim(id: String) -> int:
	var f: float = hedef[id] - carpan[id]
	return 0 if absf(f) < _p["egilim_esigi"] else int(signf(f))


func kaydet() -> Dictionary:
	return {"carpan": carpan, "hedef": hedef, "kalan": kalan, "gecmis": gecmis, "tut": tut, "t": _t}


func yukle(d: Dictionary) -> void:
	for ad in ["carpan", "hedef", "kalan", "gecmis", "tut"]:
		for id in d[ad]:
			if carpan.has(id):
				get(ad)[id] = d[ad][id]
	_t = d["t"]
