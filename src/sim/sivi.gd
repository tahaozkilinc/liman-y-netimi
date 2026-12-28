class_name SiviTerminali
extends RefCounted
## Sivi yuk terminali: pompa, boru hatti, tanklar, temizlik, yanlis vana ve sizinti.
## Tank: {"yuk", "ton", "kalite", "son" icinden en son gecen urun ("" temiz), "yik" kalan yikama suresi}

const SAKLA := ["siparis", "titiz", "asinma", "_esik", "sizinti", "onarim", "bakim", "vana", "_vana_t", "_vana_plan", "_vana_ogrendi", "_gemi_no", "dokulen", "kirlenen",
	"toplam", "neden", "_dolu_t", "olcum", "_siz_say"]

var acik := false
var siparis := ""                ## gelecek tankerin urunu; bos: liman kendisi secer
var titiz := true                ## kirli tank once yikanir; false: hemen doldurulur, urun kirlenir
var tanklar: Array = []
var asinma := 0.0                ## 0 yeni boru, 1 civarinda delinir
var sizinti := {}                ## {"t", "yer", "ton"}
var onarim := 0.0                ## kalan onarim suresi
var bakim := 0.0
var vana := {}                   ## {"t", "tank", "ton"}: urun yanlis tanka gidiyor
var hedef := -1                  ## doldurulan tank
var akis := 0.0                  ## o anki akis (ton/sn)
var olcum := 0.0                 ## yumusatilmis akis
var neden := "SV_BOS"
var dokulen := 0.0
var kirlenen := 0.0
var toplam := 0.0
var ton_sn := 5.0
var omur := 5000.0
var onarim_sn := 26.0
var temizlik_sn := 55.0
var hata := 0.16
var oto := false

var _d: Dictionary
var _y: Dictionary
var _yer_n := 5
var _esik := 1.0
var _vana_t := 0.0
var _vana_plan := false
var _vana_ogrendi := false
var _gemi_no := 0
var _dolu_t := 0.0
var _siz_say := 0


func kur(d: Dictionary, h: Dictionary, y: Dictionary) -> void:
	_d = d
	_yer_n = h["sizinti"].size()
	for id in y:
		if y[id].get("sivi", false):
			_y[id] = y[id]


func uygula(gl: Gelistirme) -> void:
	acik = gl.deger("sivi", "acik") > 0.0
	ton_sn = gl.deger("pompa", "ton_sn")
	omur = gl.deger("boru", "omur")
	onarim_sn = gl.deger("boru", "onarim")
	temizlik_sn = gl.deger("temizlik", "sure")
	hata = gl.deger("vana", "hata") / 100.0
	oto = gl.deger("vana", "oto") > 0.0
	while tanklar.size() < int(gl.deger("tank", "adet")):
		tanklar.append({"yuk": "", "ton": 0.0, "kalite": 1.0, "son": "", "yik": 0.0})


# ------------------------------------------------------------------ olculer
func kap() -> float:
	return _d["tank"]["kapasite"]


func ton() -> float:
	var t := 0.0
	for q in tanklar:
		t += q["ton"]
	return t


func kapasite() -> float:
	return tanklar.size() * kap()


func stok(yuk: String) -> float:
	var t := 0.0
	for q in tanklar:
		if q["yuk"] == yuk:
			t += q["ton"]
	return t


func stok_kalite(yuk: String) -> float:
	var t := 0.0
	var k := 0.0
	for q in tanklar:
		if q["yuk"] == yuk:
			t += q["ton"]
			k += q["ton"] * q["kalite"]
	return k / t if t > 0.01 else 1.0


## Bu urune ayrilabilecek bos yer.
func yer(yuk: String) -> float:
	var t := 0.0
	for q in tanklar:
		if q["ton"] <= 0.01 or q["yuk"] == yuk:
			t += kap() - q["ton"]
	return t


## Pompanin bu urundeki hizi (ton/sn).
func hiz(yuk: String) -> float:
	return ton_sn * float(_d["akis"].get(yuk, 1.0))


func boru_sagligi() -> float:
	return clampf(1.0 - asinma, 0.0, 1.0)


func kirli(q: Dictionary, yuk: String) -> bool:
	return q["son"] != "" and q["son"] != yuk


# ------------------------------------------------------------------ oyuncu kararlari
func tank_temizle(i: int, sim: LimanSim) -> bool:
	if i < 0 or i >= tanklar.size():
		return false
	var q: Dictionary = tanklar[i]
	if q["ton"] > 0.01 or q["son"] == "" or q["yik"] > 0.0:
		return false
	_yika(q, sim)
	return true


func _yika(q: Dictionary, sim: LimanSim) -> void:
	q["yik"] = temizlik_sn
	q["yuk"] = ""
	sim._isle("isletme", -float(_d["temizlik"]["ucret"]))


func vana_kapat(sim: LimanSim) -> bool:
	if vana.is_empty():
		return false
	_vana_ogrendi = true
	sim.bildirim.emit("BILDIRIM_VANA_KAPANDI", [vana["ton"]], "iyi")
	sim.olay.emit("vana_kapatildi", 1)
	vana = {}
	return true


func onar(sim: LimanSim) -> bool:
	if sizinti.is_empty() or onarim > 0.0:
		return false
	onarim = onarim_sn
	sim._isle("isletme", -float(_d["sizinti"]["onarim_ucret"]))
	sim.bildirim.emit("BILDIRIM_ONARIM", [], "bilgi")
	return true


func bakim_olur() -> bool:
	return sizinti.is_empty() and bakim <= 0.0 and asinma >= float(_d["sizinti"]["bakim_esik"])


func bakim_yap(sim: LimanSim) -> bool:
	if not bakim_olur():
		return false
	bakim = float(_d["sizinti"]["bakim_sn"])
	sim._isle("isletme", -float(_d["sizinti"]["bakim_ucret"]))
	return true


# ------------------------------------------------------------------ gemi
## Gelecek tankerin urunu ve yuku. Yer yoksa bos sozluk.
func siradaki_yuk(sim: LimanSim) -> Dictionary:
	var ort := sim.ortalama_sivi()
	var ton_ := ort * sim.rng.randf_range(0.86, 1.14)
	var a := sim.sozlesme.aktif
	if not a.is_empty() and sim.sivi_mi(a["yuk"]) and int(a["gonderilen"]) < int(a["gemi"]):
		return {"yuk": a["yuk"], "ton": a["ton"], "sozlesme": true} if yer(a["yuk"]) >= float(a["ton"]) * 0.75 else {}
	var l: Array = _y.keys()
	if siparis != "":
		l = [siparis]
	elif _gemi_no < l.size():
		l = [l[_gemi_no]]        # ilk uc tanker sirayla uc urunu tanitir
	var en := ""
	var puan := -INF
	for id in l:
		# yer, deger ve eldeki stok: bol olani degil, eksigi getir
		var p := minf(yer(id), ton_) / ton_ * 2.0 - stok(id) / maxf(kapasite(), 1.0) * 3.0 + (sim.fiyat(id) / 2500.0) + sim.rng.randf() * 0.5
		if p > puan:
			puan = p
			en = id
	var y := yer(en)
	if y < ort * 0.6:
		return {}
	return {"yuk": en, "ton": minf(ton_, y), "sozlesme": false}


func gemi_basla(_g: Gemi, sim: LimanSim) -> void:
	_gemi_no += 1
	var v: Dictionary = _d["vana"]
	var sans := hata
	if not _vana_ogrendi and _gemi_no >= int(v["ilk_gemi"]):
		sans = 1.0
	_vana_plan = not sim.uzakta and sim.rng.randf() < sans
	_vana_t = float(v["gecikme_sn"]) + sim.rng.randf() * 10.0
	if _siz_say == 0 and _gemi_no >= int(_d["sizinti"]["ilk_gemi"]):
		asinma = maxf(asinma, _esik - _g.toplam() * 0.4 / omur)


## Doldurulacak tank: once ayni urunun yarim tanki, sonra temiz bos tank, sonra kirli bos tank.
func _tank_sec(yuk: String) -> int:
	var temiz := -1
	var kir := -1
	for i in tanklar.size():
		var q: Dictionary = tanklar[i]
		if q["yik"] > 0.0:
			continue
		if q["ton"] > 0.01:
			if q["yuk"] == yuk and q["ton"] < kap() - 0.01:
				return i
		elif not kirli(q, yuk):
			if temiz < 0 or q["son"] == yuk:
				temiz = i
		elif kir < 0 or _kir(yuk, q["son"]) < _kir(yuk, tanklar[kir]["son"]):
			kir = i
	return temiz if temiz >= 0 else kir


func _kir(yeni: String, eski: String) -> float:
	return float(_d["kir"].get(yeni, {}).get(eski, 0.0))


# ------------------------------------------------------------------ adim
func ilerlet(dt: float, sim: LimanSim) -> void:
	if not acik:
		return
	for q in tanklar:
		if q["yik"] > 0.0:
			q["yik"] -= dt
			if q["yik"] <= 0.0:
				q["yik"] = 0.0
				q["son"] = ""
				sim.olay.emit("tank_temizlendi", 1)
	_boru(dt, sim)
	akis = 0.0
	hedef = -1
	var g := sim.rihtimdaki_gemi(3)
	if g and g.durum == Gemi.Durum.CALISMA and g.kalan() > 0.001:
		_pompala(g, dt, sim)
	else:
		neden = "SV_BOS" if g == null else "SV_BAGLI"
		vana = {}
	olcum = lerpf(olcum, akis, 1.0 - exp(-dt * 0.8))
	if hedef >= 0 or neden != "SV_DOLU":
		_dolu_t = 0.0


func _boru(dt: float, sim: LimanSim) -> void:
	var s: Dictionary = _d["sizinti"]
	if bakim > 0.0:
		bakim -= dt
		if bakim <= 0.0:
			bakim = 0.0
			asinma = 0.0
			sim.olay.emit("boru_bakimi", 1)
			sim.bildirim.emit("BILDIRIM_BAKIM_BITTI", [], "iyi")
	if sizinti.is_empty():
		return
	sizinti["t"] += dt
	if onarim > 0.0:
		onarim -= dt
		if onarim <= 0.0:
			onarim = 0.0
			sim.bildirim.emit("BILDIRIM_ONARILDI", [sizinti["ton"]], "iyi")
			sizinti = {}
			asinma = 0.0
			_esik = sim.rng.randf_range(s["esik"][0], s["esik"][1])
			sim.olay.emit("boru_onarildi", 1)
	elif sizinti["t"] >= float(s["cevre_sn"]) or sim.uzakta:
		# kimse ilgilenmedi: cevre ekibi vanayi kapatir, ceza keser
		if not sim.uzakta:
			var c := -sim._isle("ceza", -float(s["ceza"]))
			sim.itibar = clampf(sim.itibar + float(s["itibar"]), 0.0, 100.0)
			sim.bildirim.emit("BILDIRIM_CEVRE_CEZA", ["$" + Tema.sayi(c)], "kotu")
		onar(sim)


func _pompala(g: Gemi, dt: float, sim: LimanSim) -> void:
	if onarim > 0.0:
		neden = "SV_ONARIM"
		return
	if bakim > 0.0:
		neden = "SV_BAKIM"
		return
	var i := _tank_sec(g.yuk)
	if i >= 0 and kirli(tanklar[i], g.yuk) and tanklar[i]["ton"] <= 0.01 and titiz:
		_yika(tanklar[i], sim)
		sim.bildirim.emit("BILDIRIM_TEMIZLIK", [i + 1], "bilgi")
		i = -1
	if i < 0:
		if tanklar.any(func(q: Dictionary) -> bool: return q["yik"] > 0.0):
			neden = "SV_TEMIZLIK"
			return
		neden = "SV_DOLU"
		_dolu_t += dt
		if _dolu_t > 6.0 and _dolu_t - dt <= 6.0:
			sim.bildirim.emit("BILDIRIM_TANK_DOLU", ["@" + _y[g.yuk]["ad"]], "uyari")
		return
	_vana(g, i, dt, sim)
	var q: Dictionary = tanklar[i]
	if not vana.is_empty():
		q = tanklar[vana["tank"]]
		hedef = vana["tank"]
		neden = "SV_YANLIS"
	else:
		hedef = i
		neden = "SV_POMPA"
	akis = hiz(g.yuk)
	var a := minf(minf(akis * dt, kap() - q["ton"]), g.kalan())
	var oran := 1.0 - a / g.kalan()
	if g.kalan() - a < 0.02:
		a = g.kalan()
		oran = 0.0
	for j in 3:
		g.ambar[j] *= oran
	var gir := a
	if not sizinti.is_empty():
		var kac := a * float(_d["sizinti"]["kayip"])
		gir -= kac
		dokulen += kac
		sizinti["ton"] += kac
	if not vana.is_empty():
		# iki urun karisti: gelen mal degersizlesir
		q["kalite"] = (q["kalite"] * q["ton"] + 0.15 * gir) / maxf(q["ton"] + gir, 0.001)
		vana["ton"] += gir
		kirlenen += gir
	else:
		var kal := 1.0
		if q["ton"] <= 0.01 and kirli(q, g.yuk):
			q["kir"] = _kir(g.yuk, q["son"])
			sim.bildirim.emit("BILDIRIM_KIRLI_TANK", [int(roundf(q["kir"] * 100.0))], "uyari")
		elif q["ton"] <= 0.01:
			q["kir"] = 0.0
		kal = 1.0 - float(q.get("kir", 0.0))
		q["kalite"] = (q["kalite"] * q["ton"] + kal * gir) / maxf(q["ton"] + gir, 0.001)
		q["yuk"] = g.yuk
		q["son"] = g.yuk
	q["ton"] += gir
	g.kazanc += gir * sim.fiyat(q["yuk"]) * (kal_son(q))
	toplam += a
	sim.toplam_ton += a
	sim._isle("isletme", -a * float(_d["ton_enerji"]))
	sim.olay.emit("sivi_ton", a)
	sim.xp_ekle(a * float(_d["tecrube"]["ton"]))
	asinma += a / omur
	if sizinti.is_empty() and asinma >= _esik:
		if sim.uzakta:
			# oyuncu yokken vardiya bakim yaptirir
			asinma = 0.0
			sim._isle("isletme", -float(_d["sizinti"]["bakim_ucret"]))
		else:
			_siz_say += 1
			sizinti = {"t": 0.0, "yer": sim.rng.randi() % _yer_n, "ton": 0.0}
			sim.bildirim.emit("BILDIRIM_SIZINTI", [], "kotu")
			sim.olay.emit("sizinti", 1)


func kal_son(q: Dictionary) -> float:
	return 0.15 if not vana.is_empty() else 1.0 - float(q.get("kir", 0.0))


func _vana(g: Gemi, dogru: int, dt: float, sim: LimanSim) -> void:
	if not vana.is_empty():
		vana["t"] += dt
		var q: Dictionary = tanklar[vana["tank"]]
		if vana["t"] >= float(_d["vana"]["oto_sn" if oto else "pencere_sn"]) or q["ton"] >= kap() - 0.01 or q["ton"] <= 0.01 or sim.uzakta:
			sim.bildirim.emit("BILDIRIM_VANA_OTO", [vana["ton"]], "uyari")
			vana = {}
		return
	if not _vana_plan or sim.uzakta:
		return
	_vana_t -= dt
	if _vana_t > 0.0:
		return
	# icinde baska urun olan tank
	var l := []
	for i in tanklar.size():
		var q: Dictionary = tanklar[i]
		if i != dogru and q["ton"] > 20.0 and q["yuk"] != g.yuk and q["yik"] <= 0.0 and kap() - q["ton"] > 150.0:
			l.append(i)
	if l.is_empty():
		return
	_vana_plan = false
	vana = {"t": 0.0, "tank": l[sim.rng.randi() % l.size()], "ton": 0.0}
	sim.bildirim.emit("BILDIRIM_VANA", [vana["tank"] + 1], "kotu")
	sim.olay.emit("yanlis_vana", 1)


# ------------------------------------------------------------------ cikis (tanker kamyonu, tren)
## Satilik urunler arasindan secim: haric verilen urun atlanir, tank tikaliysa en az kalan once bosalir.
func satilik_yuk(sim: LimanSim, haric := "") -> String:
	var en := ""
	for id in _y:
		if id == haric or sim.piyasa.tut[id]:
			continue
		var t := stok(id)
		if t > 0.5 and (en == "" or (t < stok(en) if neden == "SV_DOLU" else t > stok(en))):
			en = id
	return en


## Tanklardan mal ceker; en az dolu tank once bosalir. [ton, kalite] dondurur.
func cek(yuk: String, m: float) -> Array:
	var al := 0.0
	var kal := 0.0
	while m - al > 0.0001:
		var en := -1
		for i in tanklar.size():
			if tanklar[i]["yuk"] == yuk and tanklar[i]["ton"] > 0.0 and i != hedef and (en < 0 or tanklar[i]["ton"] < tanklar[en]["ton"]):
				en = i
		if en < 0 and hedef >= 0 and tanklar[hedef]["yuk"] == yuk and tanklar[hedef]["ton"] > 0.0:
			en = hedef
		if en < 0:
			break
		var q: Dictionary = tanklar[en]
		var a := minf(q["ton"], m - al)
		if q["ton"] - a < 0.01:
			a = q["ton"]
		kal = (kal * al + q["kalite"] * a) / (al + a)
		al += a
		q["ton"] -= a
		if q["ton"] <= 0.0:
			q["ton"] = 0.0
			q["yuk"] = ""
			q["kalite"] = 1.0
	return [al, kal]


# ------------------------------------------------------------------ kayit
func kaydet() -> Dictionary:
	var d := LimanSim._al(self, SAKLA)
	d["tanklar"] = tanklar.duplicate(true)
	d["vana"] = vana.duplicate()
	d["sizinti"] = sizinti.duplicate()
	return d


func yukle(d: Dictionary) -> void:
	LimanSim._koy(self, d, SAKLA)
	for i in mini(tanklar.size(), d["tanklar"].size()):
		tanklar[i] = d["tanklar"][i].duplicate()
