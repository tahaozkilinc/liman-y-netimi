class_name KopruTrafigi
extends Node3D
## Baska limanlarda terminalleri karaya baglayan kopru ve yollardaki araclar (data/liman_*.json, baglanti).
## Benzetim ana limanin olculeriyle calistigi icin arac kapidan gecince oteki yakaya atlar; aradaki yolu
## burada kurulan esi gider. Yalniz gorunustur, benzetimi etkilemez.

const HIZ := 13.0
const ESIK := [8.0, 52.0, 8.0]              ## kamyon hatlarinin (0-2) kapilari: ana limandaki z
const SERIT := [4.0, 3.0, 2.2]              ## seridin yol eksenine uzakligi
const OTOBUS := Vector2(52.0, -208.0)       ## otobusun kayboldugu yerler: kuzeye, guneye giderken

var gecen: Array = []                       ## {n, d, b, s, yon, serit, on, arka}
var _bag: Array = []                        ## {yol, y, bas, hat}
var _z := {}                                ## arac -> son z


func kur(l: Array) -> void:
	for q: Dictionary in l:
		if not q["hat"].is_empty():
			_bag.append({"yol": Yol.kur(q["yol"], float(q["kose"])), "y": q.get("y", [[0, 0]]), "bas": float(q.get("bas", 0)), "hat": q["hat"].map(func(h: float) -> int: return int(h))})


## araclar/model/harita.py, Baglanti.yuk()
static func _yukseklik(y: Array, s: float) -> float:
	if s <= y[0][0]:
		return y[0][1]
	for i in y.size() - 1:
		if s <= y[i + 1][0]:
			return lerpf(y[i][1], y[i + 1][1], smoothstep(float(y[i][0]), float(y[i + 1][0]), s))
	return y[-1][1]


func guncelle(sim: LimanSim, servis: ServisYolu, dt: float) -> void:
	var z := {}
	for h: KamyonHatti in sim.hatlar:
		for k: Kamyon in h.kamyonlar:
			var v := h.yol.konum(k.s).y
			var yon := _gecti("k%d" % k.no, z, v, ESIK[h.no], ESIK[h.no])
			if yon != 0:
				var n := KamyonGorsel.new()
				add_child(n)
				n.kur(k, sim.gl.gorunum("kamyon%d" % (h.no + 1)), h.no == 2)
				n.yukle()
				_ekle(h.no, yon, n, n._dorse, SERIT[h.no])
	for q in servis.hareketli:
		if q["dugum"]:
			var yon := _gecti("b%d" % q["dugum"].get_index(), z, q["p"].y, OTOBUS.x, OTOBUS.y)
			if yon != 0:
				var a := Malzeme.aglar("araclar")
				_ekle(3, yon, Malzeme.ornek(a["otobus_%d" % (q["dugum"].get_index() % 2)], self), null, 3.0)
		elif int(q["lot"]) == 1:
			var yon := _gecti("a%d" % servis.arac.find(q), z, q["p"].y, ESIK[0], ESIK[0])
			if yon != 0:
				_ekle(0, yon, Malzeme.ornek(Malzeme.aglar("araclar")["oto_%d" % q["renk"]], self), null, SERIT[0])
	_z = z
	for i in range(gecen.size() - 1, -1, -1):
		var g: Dictionary = gecen[i]
		g["s"] += HIZ * dt
		if g["s"] >= g["b"]["yol"].uzunluk - g["b"]["bas"]:
			g["n"].queue_free()
			gecen.remove_at(i)
		else:
			_koy(g)


## Arac bu karede kapidan gecti mi: 1 terminale, -1 sehre, 0 gecmedi.
func _gecti(ad: String, z: Dictionary, v: float, kuzey: float, guney: float) -> int:
	z[ad] = v
	var o: float = _z.get(ad, v)
	if absf(o - v) > 25.0:
		return 0
	return 1 if o > kuzey and v <= kuzey else (-1 if o < guney and v >= guney else 0)


func _ekle(hat: int, yon: int, n: Node3D, d: Node3D, serit: float) -> void:
	var ilk := true
	for b: Dictionary in _bag:
		if not b["hat"].has(hat):
			continue
		var k := n if ilk else (n.duplicate() as Node3D)
		var kd := d
		if not ilk:
			add_child(k)
			if d:
				# ikinci yolun kopyasi: dorse dugumu kopyanin ilk ust duzey cocugudur
				for c in k.get_children():
					if c is Node3D and c.top_level:
						kd = c
		ilk = false
		var g := {"n": k, "d": kd, "b": b, "s": 0.0, "yon": yon, "serit": serit}
		gecen.append(g)
		_koy(g)
	if ilk:
		n.queue_free()


func _nokta(g: Dictionary, s: float) -> Vector3:
	var y: Yol = g["b"]["yol"]
	var yon: int = g["yon"]
	var u: float = s + g["b"]["bas"] if yon > 0 else y.uzunluk - s
	var p := y.konum(u)
	var t := (y.konum(u + 0.8) - y.konum(u - 0.8)).normalized() * yon
	# yolun uclarinin otesi: ayni dogrultuda sur
	if u < 0.0:
		p -= t * yon * -u
	elif u > y.uzunluk:
		p += t * yon * (u - y.uzunluk)
	p += Vector2(-t.y, t.x) * float(g["serit"])
	return Vector3(p.x, 0.10 + _yukseklik(g["b"]["y"], u), p.y)


func _koy(g: Dictionary) -> void:
	var s: float = g["s"]
	var p := _nokta(g, s)
	if g["d"]:
		_bak(g["n"], p, _nokta(g, s + 3.2) - p)
		_bak(g["d"], p, p - _nokta(g, s - 8.0))
	else:
		_bak(g["n"], p, _nokta(g, s + 1.6) - _nokta(g, s - 1.6))


static func _bak(n: Node3D, p: Vector3, d: Vector3) -> void:
	n.global_transform = Transform3D(Basis.looking_at(-d, Vector3.UP), p)
