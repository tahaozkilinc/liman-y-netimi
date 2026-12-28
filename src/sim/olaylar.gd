class_name Olaylar
extends RefCounted
## Liman olaylari: ariza, grev, firtina, gumruk kontrolu ve tuccar firsati. Ayni anda tek olay olur.
## aktif: {"tur", "asama" karar/surer, "t", "sure", "rihtim", "gemi", "yuk", "ucret": [a, b], "secim", "olcek"}

const SAKLA := ["aktif", "_bekle", "_son", "say", "durma", "tempo", "firtina", "bagli"]

var aktif := {}
var durma := {}                 ## rihtim -> vinclerin duracagi sure (sn)
var tempo := 1.0                ## butun vinclerin calisma hizi
var firtina := false
var bagli := false              ## vincler firtinaya karsi sabitlendi: gemilerin suresi islemez
var say := {}
var _bekle := 0.0
var _son := ""
var _d: Dictionary


func kur(d: Dictionary) -> void:
	_d = d
	_bekle = float(d["ilk_sn"])


func tanim(tur: String) -> Dictionary:
	return _d["turler"][tur]


func karar_bekliyor() -> bool:
	return not aktif.is_empty() and aktif["asama"] == "karar"


## Rihtimdaki vinclerin bu adimda calisacagi sure.
func vinc_dt(n: int, dt: float) -> float:
	return 0.0 if durma.has(n) else dt * tempo


func ilerlet(dt: float, sim: LimanSim) -> void:
	for n in durma.keys():
		durma[n] -= dt
		if durma[n] <= 0.0:
			durma.erase(n)
			sim.bildirim.emit("BILDIRIM_OLAY_DEVAM", [n + 1], "iyi")
	if aktif.is_empty():
		if sim.uzakta or sim.liman_seviyesi < int(_d["acilis_seviyesi"]):
			return
		_bekle -= dt
		if _bekle <= 0.0:
			_bekle = 20.0
			baslat(_sec(sim), sim)
		return
	aktif["t"] += dt
	if aktif["asama"] == "karar":
		if aktif["tur"] in ["ariza", "gumruk"]:
			durma[aktif["rihtim"]] = 9999.0
		elif aktif["tur"] == "tir" and _tir(sim):
			_tir(sim).ariza = 9999.0
		if aktif["t"] >= float(tanim(aktif["tur"])["karar_sn"]) or sim.uzakta:
			karar(int(tanim(aktif["tur"])["varsayilan"]), sim, "BILDIRIM_OLAY_GEC")
	elif aktif["t"] >= aktif["sure"]:
		_bitir(sim)


func _sec(sim: LimanSim) -> String:
	var l := {}
	for t in _d["turler"]:
		var q: Dictionary = _d["turler"][t]
		if t != _son and sim.liman_seviyesi >= int(q["sv"]) and _olur(t, sim):
			l[t] = float(q["agirlik"])
	return sim._agirlikli(l) if not l.is_empty() else ""


func _calisan(sim: LimanSim) -> Array:
	return sim.gemiler.filter(func(g: Gemi) -> bool: return g.durum == Gemi.Durum.CALISMA and g.oran() < 0.6 and not durma.has(g.rihtim))


## Tanker rihtiminda vinc yoktur, oraya vinc arizasi gelmez.
func _duracak(tur: String, sim: LimanSim) -> Array:
	return _calisan(sim).filter(func(g: Gemi) -> bool: return tur != "ariza" or not (g.sivi() or g.yukle))


## Yolda kalabilecek tirlar: kapiya gelen ya da yuklu cikan, hemzemin gecitte olmayan. [hat no, tir no]
func _tir_adayi(sim: LimanSim) -> Array:
	var l := []
	for h in sim.hatlar:
		for k in h.kamyonlar:
			var yolda := (k.durum == Kamyon.Durum.GELIYOR and k.s > 60.0) or (k.durum == Kamyon.Durum.GIDIYOR and k.s < h.s_tarti2 + 70.0) or k.durum == Kamyon.Durum.KANTARA
			if yolda and k.v > 4.0 and not h.gecit.any(func(g: Array) -> bool: return k.s > g[0] - 14.0 and k.s < g[1] + 14.0):
				l.append([h.no, k.no])
	return l


## Olaydaki tir; yoksa null.
func _tir(sim: LimanSim) -> Kamyon:
	if aktif.is_empty() or aktif["tur"] != "tir":
		return null
	for k in sim.hatlar[aktif["hat"]].kamyonlar:
		if k.no == aktif["tir"]:
			return k
	return null


func _olur(tur: String, sim: LimanSim) -> bool:
	match tur:
		"tir":
			return not _tir_adayi(sim).is_empty()
		"ariza", "gumruk":
			return not _duracak(tur, sim).is_empty()
		"firsat":
			return _bol_mal(sim) != ""
	return true


func _bol_mal(sim: LimanSim) -> String:
	var en := ""
	for id in sim.piyasa.tut:
		if sim.stok(id) > 150.0 and (en == "" or sim.stok(id) * sim.fiyat(id) > sim.stok(en) * sim.fiyat(en)):
			en = id
	return en


## Ucretler limanin o gunku kazancina gore belirlenir (dakikalik ortalama net gelir).
static func olcek(sim: LimanSim) -> float:
	return maxf(sim.ortalama_dk(), 2500.0)


func baslat(tur: String, sim: LimanSim) -> void:
	if tur == "" or not aktif.is_empty():
		return
	var q := tanim(tur)
	var o := olcek(sim)
	aktif = {"tur": tur, "asama": "karar", "t": 0.0, "sure": 0.0, "rihtim": -1, "gemi": "", "yuk": "", "secim": -1, "olcek": o,
		"ucret": q["ucret_dk"].map(func(x: float) -> float: return roundf(x * o / 100.0) * 100.0)}
	if tur in ["ariza", "gumruk"]:
		var l := _duracak(tur, sim)
		if l.is_empty():
			aktif = {}
			return
		var g: Gemi = l[sim.rng.randi() % l.size()]
		aktif["rihtim"] = g.rihtim
		aktif["gemi"] = g.ad
	elif tur == "tir":
		var l := _tir_adayi(sim)
		if l.is_empty():
			aktif = {}
			return
		var q2: Array = l[sim.rng.randi() % l.size()]
		aktif["hat"] = q2[0]
		aktif["tir"] = q2[1]
	elif tur == "firsat":
		aktif["yuk"] = _bol_mal(sim)
		if aktif["yuk"] == "":
			aktif = {}
			return
	_son = tur
	say[tur] = int(say.get(tur, 0)) + 1
	sim.bildirim.emit("OLAY_" + tur.to_upper(), [], "bilgi" if tur == "firsat" else "uyari")
	sim.olay.emit("olay_basladi", 1)


## Oyuncunun ya da ekibin secimi: 0 birinci, 1 ikinci dugme. ek_ucret: ekip hatasinin carpani.
func karar(i: int, sim: LimanSim, neden := "", ucret_c := 1.0) -> void:
	if not karar_bekliyor():
		return
	var q := tanim(aktif["tur"])
	var u: float = aktif["ucret"][i] * ucret_c
	aktif["secim"] = i
	aktif["asama"] = "surer"
	aktif["t"] = 0.0
	if neden != "":
		sim.bildirim.emit(neden, ["@OLAY_" + aktif["tur"].to_upper()], "uyari")
	if u > 0.0:
		sim._isle("olay", -u)
	var sonuc := "BILDIRIM_%s_%d" % [aktif["tur"].to_upper(), i]
	match aktif["tur"]:
		"tir":
			aktif["sure"] = float(q["sure"][i]) * _atolye(sim)
			if _tir(sim):
				_tir(sim).ariza = aktif["sure"]
		"ariza", "gumruk":
			aktif["sure"] = float(q["sure"][i]) * (_atolye(sim) if aktif["tur"] == "ariza" else 1.0)
			durma[aktif["rihtim"]] = aktif["sure"]
			if aktif["tur"] == "gumruk" and i == 1 and sim.rng.randf() < float(q["risk"]):
				sim._isle("ceza", -roundf(aktif["olcek"] * float(q["ceza_dk"])))
				sonuc = "BILDIRIM_GUMRUK_CEZA"
		"elektrik":
			aktif["sure"] = float(q["sure"][i])
			if i == 1:
				tempo = float(q["tempo"])
		"denetim":
			var iyi := i == 0 or sim.rng.randf() < float(q["basari"])
			sim.itibar_degis(float(q["itibar_iyi" if iyi else "itibar"]))
			sonuc = "BILDIRIM_DENETIM_IYI" if iyi else "BILDIRIM_DENETIM_CEZA"
		"grev":
			aktif["sure"] = 0.0
			if i == 1:
				if sim.rng.randf() < float(q["basari"]):
					sonuc = "BILDIRIM_GREV_ANLASMA"
				else:
					aktif["sure"] = float(q["sure"][1])
					tempo = float(q["tempo"])
					sim.itibar_degis(float(q["itibar"]))
					sonuc = "BILDIRIM_GREV_BASLADI"
		"firtina":
			aktif["sure"] = float(q["sure"][i])
			firtina = true
			bagli = i == 0
			tempo = 0.0 if bagli else float(q["tempo"])
			sim.hava_degistir("yagmur")
			sim.hava_sure = aktif["sure"]
		"firsat":
			aktif["sure"] = float(q["sure"][i])
			if i == 0:
				sim.piyasa.tut[aktif["yuk"]] = false
				sim.ek_fiyat[aktif["yuk"]] = [float(q["fiyat_c"]), aktif["sure"]]
	sim.bildirim.emit(sonuc, [_ad(aktif, sim)], "kotu" if sonuc.ends_with("CEZA") or sonuc.ends_with("BASLADI") else "bilgi")
	sim.olay.emit("olay_cozuldu", 1)
	if aktif["sure"] <= 0.0:
		_bitir(sim)


## Bakim atolyesi onarimlari kisaltir.
static func _atolye(sim: LimanSim) -> float:
	return 1.0 - sim.gl.deger("atolye", "kisalma") / 100.0


func _ad(a: Dictionary, sim: LimanSim) -> Variant:
	if a["yuk"] != "":
		return "@" + sim._y[a["yuk"]]["ad"]
	return a["rihtim"] + 1


func _bitir(sim: LimanSim) -> void:
	var t: String = aktif["tur"]
	var q := tanim(t)
	if t == "firtina":
		firtina = false
		if not bagli and sim.rng.randf() < float(q["risk"]):
			sim._isle("olay", -roundf(aktif["olcek"] * float(q["hasar_dk"])))
			for g in _calisan(sim).slice(0, 1):
				durma[g.rihtim] = float(q["hasar_sn"])
			sim.bildirim.emit("BILDIRIM_FIRTINA_HASAR", ["$" + Tema.sayi(roundf(aktif["olcek"] * float(q["hasar_dk"])))], "kotu")
		else:
			sim.bildirim.emit("BILDIRIM_FIRTINA_BITTI", [], "iyi")
	elif t == "tir":
		sim.bildirim.emit("BILDIRIM_TIR_YOLDA", [], "iyi")
	elif t == "elektrik" and tempo < 1.0:
		sim.bildirim.emit("BILDIRIM_ELEKTRIK_GELDI", [], "iyi")
	elif t == "grev" and tempo < 1.0:
		sim.bildirim.emit("BILDIRIM_GREV_BITTI", [], "iyi")
	tempo = 1.0
	bagli = false
	aktif = {}
	_bekle = sim.rng.randf_range(_d["ara_sn"][0], _d["ara_sn"][1])


func kaydet() -> Dictionary:
	var d := {}
	for a in SAKLA:
		d[a] = get(a)
	return bytes_to_var(var_to_bytes(d))


func yukle(d: Dictionary) -> void:
	for a in SAKLA:
		if d.has(a):
			set(a, d[a])
	if not aktif.is_empty() and not _d["turler"].has(aktif["tur"]):
		aktif = {}
