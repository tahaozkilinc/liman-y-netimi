class_name DerinSu
extends RefCounted
## Derin su rihtimi: dev dokme gemileri, iki dev vinc, acik yiginlar ve fabrikaya giden bant.
## Yigin: {"yuk", "ton"}. Vinc: {"z", "t" cevrim saati, "kepce" ton, "ambar", "neden"}

const SAKLA := ["yigin", "vincler", "parti", "parti_yuk", "sulama", "toz", "toplam", "toplam_gemi", "ceza_say", "_bekle"]
const KAPMA := 0.30              ## cevrimin bu aninda kepce dolar
const DOKME := 0.72              ## ve bu aninda bosalir

var acik := false
var yigin: Array = []
var vincler: Array = []
var parti := 0.0                 ## fabrika bandindaki mal
var parti_yuk := ""
var sulama := true               ## yiginlar sulanir: ucretlidir, toz cezasini onler
var toz := 0.0
var toplam := 0.0
var toplam_gemi := 0
var ceza_say := 0
var kepce := 40.0
var cevrim := 9.0
var bant_sn := 8.0
var kap := 3000.0
var bant_hiz := 0.0              ## yumusatilmis; gorunum icin

var _d: Dictionary
var _h: Dictionary
var _y: Dictionary
var _rz := 0.0
var _bekle := 0.0


func kur(d: Dictionary, h: Dictionary, rihtim: Dictionary, y: Dictionary) -> void:
	_d = d
	_h = h
	_rz = rihtim["z"]
	for id in y:
		if y[id].get("derin", false):
			_y[id] = y[id]
	for i in 2:
		vincler.append({"z": float(h["vinc_z"][i]), "t": 0.0, "kepce": 0.0, "ambar": -1, "neden": "BEKLE_GEMI"})


func uygula(gl: Gelistirme) -> void:
	acik = gl.deger("derin", "acik") > 0.0
	kepce = gl.deger("dvinc", "kepce")
	cevrim = gl.deger("dvinc", "cevrim")
	bant_sn = gl.deger("dbant", "ton_sn")
	kap = gl.deger("dyigin", "kap")
	while yigin.size() < int(gl.deger("dyigin", "adet")):
		yigin.append({"yuk": "", "ton": 0.0})


# ------------------------------------------------------------------ olculer
func ton() -> float:
	var t := 0.0
	for q in yigin:
		t += q["ton"]
	return t


func kapasite() -> float:
	return yigin.size() * kap


func stok(yuk: String) -> float:
	var t := 0.0
	for q in yigin:
		if q["yuk"] == yuk:
			t += q["ton"]
	return t


func yer(yuk: String) -> float:
	var t := 0.0
	for q in yigin:
		if q["ton"] <= 0.01 or q["yuk"] == yuk:
			t += kap - q["ton"]
	return t


func hiz() -> float:
	return 2.0 * kepce / cevrim


## Mal kutlesi: yigin + kepce + bant.
func kutle() -> float:
	var t := ton() + parti
	for v in vincler:
		t += v["kepce"]
	return t


# ------------------------------------------------------------------ gemi
## Gelecek dev geminin yuku. Sahada yer yoksa bos sozluk.
func siradaki_yuk(sim: LimanSim) -> Dictionary:
	var g: Dictionary = _d["gemi"]
	var ort: float = minf(float(g["ton"]) + float(g["ton_seviye"]) * (sim.liman_seviyesi - int(g["sv"])), float(g["azami"])) * sim.itibar_carpani()
	var en := ""
	var puan := -INF
	for id in _y:
		if int(_y[id]["sv"]) > sim.liman_seviyesi:
			continue
		var p := minf(yer(id) / ort, 1.0) * 2.0 - stok(id) / maxf(kapasite(), 1.0) * 3.0 + sim.rng.randf() * 1.2
		if p > puan:
			puan = p
			en = id
	# yanasana ve bosalana kadar bant da yer acar
	var y := yer(en) * 1.35
	if en == "" or y < ort * 0.6:
		return {}
	return {"yuk": en, "ton": minf(ort * sim.rng.randf_range(0.88, 1.12), y)}


# ------------------------------------------------------------------ adim
## dv: vinclerin suresi (grev ya da firtinada kisalir), dt: gecen sure.
func ilerlet(dv: float, dt: float, sim: LimanSim) -> void:
	if not acik:
		return
	var g := sim.rihtimdaki_gemi(4)
	if g:
		var ac := g.durum in [Gemi.Durum.BAGLAMA, Gemi.Durum.CALISMA]
		for i in 3:
			g.kapak[i] = move_toward(g.kapak[i], 1.0 if ac and (g.ambar[i] > 0.001 or vincler.any(func(v: Dictionary) -> bool: return v["ambar"] == i and v["t"] > 0.0)) else 0.0, dt / 5.0)
	for i in 2:
		_vinc(i, g if g and g.durum == Gemi.Durum.CALISMA else null, dv, sim)
	_bant(dt, sim)


func bosta() -> bool:
	return vincler.all(func(v: Dictionary) -> bool: return v["kepce"] <= 0.0)


## Vincin i. ambar uzerinde duracagi z: vincler ayni ambarda yan yana calisabilir.
func vinc_yeri(vi: int, ambar: int) -> float:
	return _rz + float(_h["ambar_z"][ambar]) + (1.0 if vi == 0 else -1.0) * float(_h["kapak_z"])


func _vinc(vi: int, g: Gemi, dt: float, sim: LimanSim) -> void:
	var v: Dictionary = vincler[vi]
	if v["t"] <= 0.0:
		if g == null or g.kalan() <= 0.001:
			v["neden"] = "BEKLE_GEMI" if g == null else "BEKLE_BITTI"
			v["ambar"] = -1
			return
		if v["ambar"] < 0 or g.ambar[v["ambar"]] <= 0.001:
			v["ambar"] = -1
			for i in ([0, 1, 2] if vi == 0 else [2, 1, 0]):
				if g.ambar[i] > 0.001 and (v["ambar"] < 0 or g.ambar[i] > g.ambar[v["ambar"]] + 900.0):
					v["ambar"] = i
		var hz := vinc_yeri(vi, v["ambar"])
		if absf(v["z"] - hz) > 0.01:
			var yz := move_toward(v["z"], hz, float(_d["vinc"]["yuruyus"]) * dt)
			v["neden"] = "KOPRU"
			if absf(yz - vincler[1 - vi]["z"]) >= float(_d["vinc"]["aralik"]) or absf(yz - vincler[1 - vi]["z"]) > absf(v["z"] - vincler[1 - vi]["z"]):
				v["z"] = yz
			return
		if g.kapak[v["ambar"]] < 0.98:
			v["neden"] = "BEKLE_KAPAK"
			return
		v["neden"] = "CALISIYOR"
	var once: float = v["t"] / cevrim
	var son: float = (v["t"] + dt) / cevrim
	if once < KAPMA and son >= KAPMA:
		if g != null and v["ambar"] >= 0:
			var a: float = g.ambar[v["ambar"]]
			var m := minf(kepce, a)
			if a - m < kepce * 0.12:
				m = a
			g.ambar[v["ambar"]] = maxf(0.0, a - m)
			g.kazanc += m * sim.fiyat(g.yuk)
			v["kepce"] = m
	if once < DOKME and son >= DOKME and v["kepce"] > 0.0:
		var i := _yigin_sec(g.yuk if g else "", v["kepce"])
		if i < 0:
			v["t"] = cevrim * (DOKME - 0.001)
			v["neden"] = "BEKLE_YIGIN"
			_bekle += dt
			if _bekle > 8.0 and _bekle - dt <= 8.0:
				sim.bildirim.emit("BILDIRIM_YIGIN_DOLU", [], "uyari")
			return
		_bekle = 0.0
		var m: float = v["kepce"]
		yigin[i]["yuk"] = g.yuk
		yigin[i]["ton"] += m
		v["kepce"] = 0.0
		v["neden"] = "CALISIYOR"
		toplam += m
		sim.toplam_ton += m
		sim._isle("isletme", -m * (float(_d["ton_enerji"]) + (float(_d["toz"]["ucret_ton"]) if sulama else 0.0)))
		sim.olay.emit("derin_ton", m)
		sim.xp_ekle(m * float(_d["tecrube_ton"]))
		_tozlan(m, sim)
	v["t"] += dt
	if v["t"] >= cevrim:
		v["t"] = 0.0


func _tozlan(m: float, sim: LimanSim) -> void:
	if sulama:
		toz = maxf(0.0, toz - m / float(_d["toz"]["sinir_ton"]))
		return
	toz += m / float(_d["toz"]["sinir_ton"]) * sim.ruzgar
	if toz >= 1.0:
		toz = 0.0
		ceza_say += 1
		var c := -sim._isle("ceza", -roundf(float(_d["toz"]["ceza"])))
		sim.itibar_degis(float(_d["toz"]["itibar"]))
		sim.bildirim.emit("BILDIRIM_TOZ_CEZA", ["$" + Tema.sayi(c)], "kotu")


func _yigin_sec(yuk: String, m: float) -> int:
	var bos := -1
	for i in yigin.size():
		var q: Dictionary = yigin[i]
		if q["yuk"] == yuk and q["ton"] > 0.01 and q["ton"] + m <= kap:
			return i
		if bos < 0 and q["ton"] <= 0.01:
			bos = i
	return bos if yuk != "" else -1


## Fabrikaya giden bant: satisi acik mallardan pahali olani once yollar, parti parti faturalanir.
func _bant(dt: float, sim: LimanSim) -> void:
	var en := -1
	for i in yigin.size():
		var q: Dictionary = yigin[i]
		if q["ton"] <= 0.0 or sim.piyasa.tut[q["yuk"]]:
			continue
		if en < 0 or _oncelik(q, sim) > _oncelik(yigin[en], sim):
			en = i
	var boy: float = _d["bant"]["parti_ton"]
	if parti > 0.0 and (en < 0 or yigin[en]["yuk"] != parti_yuk or parti >= boy - 0.001):
		var y: Array = _h["bant_cikis"]
		sim.sat(parti_yuk, parti, 1.0, "derin", 4, Vector3(y[0], y[1], y[2]))
		sim.olay.emit("bant_partisi", 1)
		parti = 0.0
	bant_hiz = lerpf(bant_hiz, 1.0 if en >= 0 else 0.0, 1.0 - exp(-dt * 1.5))
	if en < 0:
		return
	var q: Dictionary = yigin[en]
	var a := minf(minf(bant_sn * dt, q["ton"]), boy - parti)
	q["ton"] -= a
	parti += a
	parti_yuk = q["yuk"]
	if q["ton"] < 0.01:
		parti += q["ton"]
		q["ton"] = 0.0


func _oncelik(q: Dictionary, sim: LimanSim) -> float:
	# saha tikaliysa once az kalan yigin bosalir
	return -float(q["ton"]) if _bekle > 0.0 else sim.fiyat(q["yuk"]) + (5.0 if q["yuk"] == parti_yuk else 0.0)


func kaydet() -> Dictionary:
	var d := {}
	for a in SAKLA:
		d[a] = get(a)
	return bytes_to_var(var_to_bytes(d))


func yukle(d: Dictionary) -> void:
	for a in SAKLA:
		if d.has(a):
			set(a, d[a])
