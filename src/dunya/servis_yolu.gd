class_name ServisYolu
extends Node3D
## Personel arabalari ve yolcu otobusleri. Liman kamyonlarinin seridini kullanir; onlara yol verir,
## seritte olduklarinda da kamyonlar onlarin arkasinda durur (KamyonHatti.engel).

const RENK := 5                       ## oto_0 .. oto_4
const OTO := Vector2(-2.3, 2.3)       ## arka, on
const OTOBUS := Vector2(-5.4, 5.4)
const HIZ := 11.0
const IVME := 4.5
const GECIT := Vector2(99.0, 125.0)   ## raylarin z araligi

enum {PARK, GERI, YOLDA, EVDE, DURAK}

var arac: Array = []
var hareketli: Array = []             ## bu karede yolda olanlar
var _h: Dictionary
var _mm: Array = []
var _otobus: Array = []
var _disk: Array = []                 ## [merkez, yari cap, sahibi]
var _dl: Array = []                   ## park alanlari
var _hat: Array = []
var _rota := {}                       ## yol -> kapilar ve serit eslesmeleri
var _kur := false
var _sira_t := 0.0


func kur(h: Dictionary) -> void:
	_h = h
	var a := Malzeme.aglar("araclar")
	for i in RENK:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = a["oto_%d" % i]
		var o := MultiMeshInstance3D.new()
		o.multimesh = mm
		o.material_override = Malzeme.liman()
		o.custom_aabb = AABB(Vector3(-150, -5, -300), Vector3(520, 20, 580)) if not Veri.tasinmis else AABB(Vector3(-900, -5, -700), Vector3(1800, 20, 1000))
		add_child(o)
		_mm.append(mm)


## Otobus seferlerini acar.
func otobus_kur() -> void:
	if not _otobus.is_empty():
		return
	for i in 2:
		var n := Malzeme.ornek(Malzeme.aglar("araclar")["otobus_%d" % i], self)
		n.visible = false
		var q := _yeni(OTOBUS)
		q["dugum"] = n
		q["durum"] = EVDE
		_otobus.append(q)


func _yeni(boy: Vector2) -> Dictionary:
	return {"durum": PARK, "boy": boy, "s": 0.0, "v": 0.0, "yol": null, "p": Vector2.ZERO, "a": 0.0, "dugum": null, "gec": 0, "t": 0.0}


func _parklar(sim: LimanSim) -> void:
	_kur = true
	_hat = [sim.hatlar[0], sim.hatlar[1]]
	var r := RandomNumberGenerator.new()
	r.seed = 77
	var gece: float = _h["personel"]["gece"]
	for i in _h["personel"]["park"].size():
		var k: Dictionary = _h["personel"]["park"][i]
		var y: Dictionary = k["yer"]
		_dl.append(k)
		for j in int(y["adet"]):
			for z in y.get("z", [0.0]):
				var u := r.randf()
				if u < 0.2:
					continue
				var q := _yeni(OTO)
				q["lot"] = i
				q["renk"] = r.randi() % RENK
				q["yer"] = Vector2(y["x0"] + j * y["ara"], z) if y.has("x0") else Vector2(y["x"], y["z0"] + j * y["ara"] + (y["bosluk"] if j > 6 else 0.0))
				q["gececi"] = r.randf() < gece
				q["cikis"] = r.randf_range(17.0, 20.6)
				q["giris"] = r.randf_range(6.2, 9.0)
				q["p"] = q["yer"]
				q["a"] = _park_yonu(q)
				var s := sim.gun_saati()
				q["durum"] = PARK if q["gececi"] or (s > q["giris"] and s < q["cikis"]) else EVDE
				arac.append(q)
	for c in RENK:
		_mm[c].instance_count = arac.filter(func(q: Dictionary) -> bool: return q["renk"] == c).size()


func _park_yonu(q: Dictionary) -> float:
	# burnu iceride
	var k: Dictionary = _dl[q["lot"]]
	if k["yer"].has("x0"):
		return 0.0 if q["yer"].y > k["koridor"] else PI
	return -PI / 2


# ------------------------------------------------------------------ rotalar
func _rota_kur(nok: Array, r: float) -> Dictionary:
	var y := Yol.kur(nok, r)
	var d := {"yol": y, "kapi": [], "es": []}
	# hat seritleriyle ust uste gelen yerler: her 2 m icin [hat no, hattaki s] ya da bos
	var i := 0
	while i * 2.0 <= y.uzunluk:
		var p := y.konum(i * 2.0)
		var e := []
		for n in 2:
			var hy: Yol = _hat[n].yol
			for bas in [0.0, hy.uzunluk * 0.5]:
				var s := hy.en_yakin(p, bas)
				if (s < hy.uzunluk * 0.5) == (bas < 1.0) and hy.konum(s).distance_to(p) < 2.7 and s > 0.5 and s < hy.uzunluk - 0.5:
					e.append([n, s])
		d["es"].append(e)
		i += 1
	# seride ilk girilen yerler kapidir: orada kamyona yol verilir
	for j in range(1, d["es"].size()):
		for q in d["es"][j]:
			if not d["es"][j - 1].any(func(w: Array) -> bool: return w[0] == q[0] and absf(w[1] - q[1]) < 12.0):
				d["kapi"].append({"s": j * 2.0 - 3.0, "hat": q[0], "hs": q[1]})
	return d


func _cikis_rota(q: Dictionary) -> Array:
	var k: Dictionary = _dl[q["lot"]]
	var y: Vector2 = q["yer"]
	if k["yer"].has("x0"):
		var kz: float = k["koridor"]
		return [_basit([[y.x, y.y], [y.x, kz], [y.x - 5.5, kz]], 3.0), _rota_kur([[y.x - 5.5, kz]] + k["gidis"], 5.0)]
	var kx: float = k["koridor"]
	return [_basit([[y.x, y.y], [kx, y.y], [kx, y.y - 5.5]], 3.0), _rota_kur([[kx, y.y - 5.5], [kx, y.y + 6.0], [-42, y.y + 20.0], [-42, 262]], 6.0)]


func _giris_rota(q: Dictionary) -> Dictionary:
	var k: Dictionary = _dl[q["lot"]]
	var y: Vector2 = q["yer"]
	if k["yer"].has("x0"):
		return _rota_kur(k["gelis"] + [[y.x, k["koridor"]], [y.x, y.y]], 3.6)
	return _rota_kur([[-34, 262], [-34, y.y], [y.x, y.y]], 5.0)


func _basit(nok: Array, r: float) -> Dictionary:
	return {"yol": Yol.kur(nok, r), "kapi": [], "es": []}


# ------------------------------------------------------------------ akis
func guncelle(sim: LimanSim, dt: float) -> void:
	if not _kur:
		_parklar(sim)
	if dt > 0.0:
		_diskler()
		_sira_t -= dt
		_saat(sim)
		_otobusler(sim, dt)
		for n in 2:
			_hat[n].engel.clear()
			_hat[n].kapi_dolu = false
		hareketli.clear()
		for l in [arac, _otobus]:
			for q in l:
				if q["durum"] in [GERI, YOLDA, DURAK]:
					_yurut(q, dt)
					hareketli.append(q)
					_engel_yaz(q)
	_ciz()


func _diskler() -> void:
	_disk.clear()
	for n in 2:
		var h: KamyonHatti = _hat[n]
		for k in h.kamyonlar:
			for u in [3.6, 1.0, -2.0, -5.0, -8.0]:
				if k.s + u > 0.0:
					_disk.append([h.yol.konum(k.s + u), 1.6, null])
	for l in [arac, _otobus]:
		for q in l:
			if q["durum"] in [GERI, YOLDA, DURAK]:
				var y := Vector2(sin(q["a"]), cos(q["a"]))
				var b: Vector2 = q["boy"]
				var u := b.x + 1.1
				while u <= b.y - 1.0:
					_disk.append([q["p"] + y * u, 1.15, q])
					u += 2.4


## Mesai saatine gore yola cikanlar.
func _saat(sim: LimanSim) -> void:
	if _sira_t > 0.0:
		return
	var s := sim.gun_saati()
	for q in arac:
		if q["gececi"]:
			continue
		var is_saati: bool = s > q["giris"] and s < q["cikis"]
		if q["durum"] == PARK and not is_saati:
			# koridorda baska arac yokken geri geri cikar
			if arac.any(func(w: Dictionary) -> bool: return w["lot"] == q["lot"] and (w["durum"] == GERI or (w["durum"] == YOLDA and (w["gelen"] or w["p"].distance_to(q["yer"]) < 16.0)))):
				continue
			var r := _cikis_rota(q)
			q["rota"] = r[0]
			q["sonra"] = r[1]
			q["durum"] = GERI
			q["gelen"] = false
		elif q["durum"] == EVDE and is_saati:
			if arac.any(func(w: Dictionary) -> bool: return w["lot"] == q["lot"] and (w["durum"] == GERI or (w["durum"] == YOLDA and not w["gelen"]))) or not _giris_bos(int(1 - q["lot"])):
				continue
			q["rota"] = _giris_rota(q)
			q["durum"] = YOLDA
			q["gelen"] = true
			q["p"] = q["rota"]["yol"].konum(0.0)
		else:
			continue
		q["s"] = 0.0
		q["v"] = 0.0 if q["durum"] == GERI else HIZ
		q["gec"] = 0
		_sira_t = 1.6
		return


## Seridin sehirden girisi bos mu?
func _giris_bos(n: int) -> bool:
	var g: Vector2 = _hat[n].yol.nokta[0]
	for d in _disk:
		if absf(d[0].x - g.x) < 3.0 and d[0].y > g.y - 14.0:
			return false
	return true


func _otobusler(sim: LimanSim, dt: float) -> void:
	var y := sim.yolcu
	for i in _otobus.size():
		var q: Dictionary = _otobus[i]
		q["t"] -= dt
		var is_var: bool = y.acik and y.durum in [YolcuTerminali.BAGLANIYOR, YolcuTerminali.INIYOR, YolcuTerminali.GEZI, YolcuTerminali.BINIYOR]
		if q["durum"] == EVDE and is_var and q["t"] <= 0.0 and _giris_bos(1) and _sira_t <= 0.0:
			if not q.has("rota"):
				q["rota"] = _rota_kur(_h["yolcu"]["otobus"]["noktalar"], float(_h["yolcu"]["otobus"]["kose"]))
				q["dur"] = q["rota"]["yol"].en_yakin(Vector2(_h["yolcu"]["otobus"]["dur"][0], _h["yolcu"]["otobus"]["dur"][1]))
			q["durum"] = YOLDA
			q["s"] = 0.0
			q["v"] = HIZ
			q["gec"] = 0
			q["kalkti"] = false
			_sira_t = 6.0
		elif q["durum"] == DURAK and q["t"] <= 0.0:
			q["durum"] = YOLDA
			q["kalkti"] = true


func _yurut(q: Dictionary, dt: float) -> void:
	var y: Yol = q["rota"]["yol"]
	var b: Vector2 = q["boy"]
	var geri: bool = q["durum"] == GERI
	var on := b.y
	var izin: float = y.uzunluk - q["s"]
	if q["dugum"]:
		izin += 20.0
		if not q["kalkti"]:
			izin = q["dur"] - q["s"]
	elif not q.get("gelen", false) and not geri:
		izin += 20.0
	# onundeki arac
	var u := on + 0.6
	var bak: float = on + 4.5 + q["v"] * q["v"] / (2.0 * IVME)
	while u < bak:
		var p := y.konum(q["s"] + u) if q["s"] + u <= y.uzunluk else Vector2(INF, INF)
		if p.x == INF:
			break
		var dolu := false
		for d in _disk:
			if (d[2] == null or not is_same(d[2], q)) and p.distance_squared_to(d[0]) < (d[1] + 1.25) * (d[1] + 1.25):
				dolu = true
				break
		if dolu:
			izin = minf(izin, u - on - 2.0)
			break
		u += 1.5
	# kamyon seridine giris
	var kapi: Array = q["rota"]["kapi"]
	if q["gec"] < kapi.size():
		var k: Dictionary = kapi[q["gec"]]
		var kal: float = k["s"] - on - q["s"]
		if kal < -2.0:
			q["gec"] += 1
		elif kal < bak:
			if _serit_bos(k):
				if kal < 1.0:
					q["gec"] += 1
			else:
				izin = minf(izin, kal)
	# hemzemin gecit
	var gz: float = q["p"].y
	var h1: KamyonHatti = _hat[0 if q["p"].x < 100.0 else 1]
	if h1.gecit_kapali and not h1.gecit.is_empty():
		var kuzeye := cos(q["a"]) < 0.0
		var kal2 := gz - on - GECIT.y if kuzeye else GECIT.x - gz - on
		if kal2 > -0.6 and kal2 >= q["v"] * q["v"] / (2.0 * IVME) * 0.7 - 0.5:
			izin = minf(izin, kal2)
	var v := minf(3.0 if geri else HIZ, sqrt(2.0 * IVME * maxf(izin, 0.0)))
	if not geri and q["dugum"] == null and gz < 72.0:
		v = minf(v, 7.0)
	q["v"] = minf(v, q["v"] + IVME * dt)
	q["s"] += minf(q["v"] * dt, maxf(izin, 0.0))
	q["p"] = y.konum(q["s"])
	var ar := y.konum(q["s"] - 1.4)
	var il := y.konum(q["s"] + 1.4)
	if q["dugum"]:
		ar = y.konum(q["s"] - 4.0)
		il = y.konum(q["s"] + 4.0)
		q["p"] = (ar + il) * 0.5
	if ar.distance_to(il) > 0.2:
		q["a"] = atan2(il.x - ar.x, il.y - ar.y) + (PI if geri else 0.0)
	if q["dugum"] and not q["kalkti"] and q["durum"] == YOLDA and q["dur"] - q["s"] < 0.3:
		q["durum"] = DURAK
		q["t"] = 9.0
	elif q["s"] >= y.uzunluk - 0.15 and q["durum"] != DURAK:
		if geri:
			q["durum"] = YOLDA
			q["rota"] = q["sonra"]
			q["s"] = 0.0
			q["v"] = 0.0
			q["gec"] = 0
		elif q["dugum"]:
			q["durum"] = EVDE
			q["t"] = 5.0
		elif q["gelen"]:
			q["durum"] = PARK
			q["p"] = q["yer"]
			q["a"] = _park_yonu(q)
		else:
			q["durum"] = EVDE


## Kapinin acildigi serit parcasinda ve gerisinde yaklasan kamyon yoksa bostur.
func _serit_bos(k: Dictionary) -> bool:
	for t in _hat[k["hat"]].kamyonlar:
		var ara: float = k["hs"] - t.s
		if ara > -17.0 and ara < 12.0 + 4.0 * maxf(t.v, 3.0) and not (t.v < 0.2 and ara > 14.0):
			return false
	return true


## Kamyonlarin gorecegi engeller: hattaki s araligi.
func _engel_yaz(q: Dictionary) -> void:
	if q["dugum"] == null and q["durum"] == GERI:
		return
	var g: Vector2
	for n in 2:
		g = _hat[n].yol.nokta[0]
		if absf(q["p"].x - g.x) < 3.0 and q["p"].y > g.y - 22.0:
			_hat[n].kapi_dolu = true
	var es: Array = q["rota"]["es"]
	var b: Vector2 = q["boy"]
	var l := {}
	var u := b.x
	while u <= b.y + 0.1:
		var i := int(roundf((q["s"] + u) / 2.0))
		if i >= 0 and i < es.size():
			for e in es[i]:
				var kk: String = "%d_%d" % [e[0], int(e[1] / 60.0)]
				var o: Array = l.get(kk, [e[0], INF, -INF])
				l[kk] = [e[0], minf(o[1], e[1]), maxf(o[2], e[1])]
		u += 2.0
	for o in l.values():
		_hat[o[0]].engel.append(Vector2(o[1] - 1.2, o[2] + 1.2))


func _ciz() -> void:
	var say := [0, 0, 0, 0, 0]
	for q in arac:
		var c: int = q["renk"]
		var t := Transform3D(Basis(Vector3.UP, q["a"]), Vector3(q["p"].x, 0.02, q["p"].y))
		if q["durum"] == EVDE:
			t = Transform3D(Basis().scaled(Vector3.ONE * 0.001), Vector3(0, -40, 0))
		elif Veri.tasinmis:
			t = Veri.blok_t(Veri.blok(q["p"].x, q["p"].y)) * t
		_mm[c].set_instance_transform(say[c], t)
		say[c] += 1
	for q in _otobus:
		q["dugum"].visible = q["durum"] != EVDE
		q["dugum"].position = Vector3(q["p"].x, 0.02, q["p"].y)
		q["dugum"].rotation.y = q["a"]
		if Veri.tasinmis:
			# iki kapi arasini src/dunya/kopru_trafigi.gd gosterir
			var ad := Veri.blok(q["p"].x, q["p"].y)
			q["dugum"].visible = q["dugum"].visible and (ad == "yolcu" or q["p"].y > 52.0)
			q["dugum"].transform = Veri.blok_t(ad) * q["dugum"].transform
