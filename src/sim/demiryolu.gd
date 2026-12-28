class_name Demiryolu
extends RefCounted
## Demiryolu istasyonu: sivi vagon katari (dolum koprusu) ve konteyner katari (ray vinci).
## Katar batidan lokomotif onde gelir, yuklenir, geldigi yoldan geri itilir. x: katarin dogu ucu.
##
## Katar: {"tur", "durum" 0 yok 1 geliyor 2 yukleniyor 3 gidiyor, "x", "v", "n" vagon, "yuk", "t", "yolla", "dolu": [ton ya da kutular], "kalite", "kapali"}

const SAKLA := ["izin", "_bekle", "_no", "toplam_tren", "toplam_vagon"]

var acik := false
var izin := {"sivi": true, "kutu": true}      ## oyuncu treni durdurabilir
var katar := {"sivi": {}, "kutu": {}}
var vinc := {"x": 62.0, "z": 105.0, "y": 14.0, "kutu": {}, "faz": "bos", "tir": -1, "yuva": -1, "t": 0.0, "tasinan": 0}
var kapali := [false, false]                  ## hemzemin gecitler
var bariyer := [0.0, 0.0]                     ## 0 acik, 1 kapali
var toplam_tren := 0
var toplam_vagon := 0
var hiz := 1.0
var ton_sn := 10.0
var vinc_hiz := 1.0
var vagon := {"sivi": 6, "kutu": 4}

var _d: Dictionary
var _h: Dictionary
var _bekle := {"sivi": 0.0, "kutu": 0.0}
var _no := 0


func kur(d: Dictionary, h: Dictionary) -> void:
	_d = d
	_h = h
	vinc["x"] = float(h["vinc"]["park"])
	for a in katar:
		katar[a] = _bos(a)


func _bos(tur: String) -> Dictionary:
	return {"tur": tur, "no": 0, "durum": 0, "x": float(_h["dogus_x"]), "v": 0.0, "n": int(vagon[tur]), "yuk": "", "t": 0.0, "yolla": false, "dolu": [], "kalite": 1.0, "kapali": false, "ton": 0.0}


func uygula(gl: Gelistirme) -> void:
	acik = gl.deger("demiryolu", "acik") > 0.0
	vagon = {"sivi": int(gl.deger("vagon", "sivi")), "kutu": int(gl.deger("vagon", "kutu"))}
	hiz = gl.deger("lokomotif", "hiz")
	ton_sn = gl.deger("istasyon", "ton_sn")
	vinc_hiz = gl.deger("istasyon", "vinc")


# ------------------------------------------------------------------ olculer
func boy(k: Dictionary) -> float:
	return float(_h["lok_boy"]) + k["n"] * float(_h["vagon_boy"])


func vagon_x(k: Dictionary, i: int) -> float:
	return k["x"] - float(_h["lok_boy"]) - (i + 0.5) * float(_h["vagon_boy"])


func kapasite(k: Dictionary) -> float:
	return k["n"] * (float(_d["sivi"]["vagon_ton"]) if k["tur"] == "sivi" else float(_d["kutu"]["kat"]))


func yuklu(k: Dictionary) -> float:
	return k["ton"] if k["tur"] == "sivi" else float(k["dolu"].size())


## Konteyner yuvasinin yeri: once alt sira dolar, dogudan batiya.
func yuva(k: Dictionary, i: int) -> Vector3:
	var n: int = k["n"]
	return Vector3(vagon_x(k, i % n), float(_h["vagon_y"]) + (i / n) * KonteynerSahasi.Y, float(_h["ray_z"]["kutu"]))


## Yuklemede olan katarlardaki sivi (kutle denetimi).
func sivi_ton() -> float:
	return katar["sivi"]["ton"] if katar["sivi"]["durum"] == 2 else 0.0


# ------------------------------------------------------------------ oyuncu kararlari
func yolla(tur: String) -> bool:
	var k: Dictionary = katar[tur]
	if k["durum"] != 2 or k["yolla"] or yuklu(k) <= 0.0:
		return false
	k["yolla"] = true
	return true


func izin_ver(tur: String, a: bool) -> void:
	izin[tur] = a


# ------------------------------------------------------------------ adim
func ilerlet(dt: float, sim: LimanSim) -> void:
	if not acik:
		return
	_gecitler(dt, sim)
	for tur in katar:
		var k: Dictionary = katar[tur]
		k["t"] += dt
		match k["durum"]:
			0:
				_bekle[tur] -= dt
				if _bekle[tur] <= 0.0 and izin[tur] and (_sivi_var(sim) if tur == "sivi" else _kutu_var(sim)):
					_no += 1
					k = _bos(tur)
					k["no"] = _no
					k["durum"] = 1
					k["v"] = float(_d["hiz"]) * hiz
					katar[tur] = k
			1:
				_sur(k, float(_h["dur"][tur]), 1.0, dt, sim)
				if k["x"] >= float(_h["dur"][tur]) - 0.05:
					k["x"] = float(_h["dur"][tur])
					k["v"] = 0.0
					k["durum"] = 2
					k["t"] = 0.0
			2 when sim.olaylar.bozuk.has("tren"):
				pass          # makine arizali: istasyonda bekler
			2:
				if tur == "sivi":
					_dolum(k, dt, sim)
				else:
					_kutu_bekle(k, sim)
			3:
				_sur(k, float(_h["dogus_x"]), -1.0, dt, sim)
				if k["x"] <= float(_h["dogus_x"]) + 1.0:
					katar[tur] = _bos(tur)
					_bekle[tur] = float(_d[tur]["ara_sn"])
	_vinc(dt, sim)


## Katari hedefe surer; kapanmakta olan gecitte arac varsa onunde durur.
func _sur(k: Dictionary, dur: float, yon: float, dt: float, sim: LimanSim) -> void:
	var uc: float = k["x"] if yon > 0.0 else k["x"] - boy(k)
	var mes: float = (dur - k["x"]) * yon
	for i in _h["gecit"].size():
		var g: Dictionary = _h["gecit"][i]
		var on := (float(g["x"]) - yon * float(g["yari"]) - uc) * yon - 6.0
		if on > mes:
			continue
		if on > -5.0 and (sim.hatlar[int(g["hat"])].gecitte() or not kapali[i]):
			mes = minf(mes, maxf(on, 0.0))
	var iv := float(_d["ivme"]) * hiz
	k["v"] = minf(minf(float(_d["hiz"]) * hiz, sqrt(2.0 * iv * maxf(mes, 0.0))), k["v"] + iv * dt)
	k["x"] += yon * minf(k["v"] * dt, maxf(mes, 0.0))


func _gecitler(dt: float, sim: LimanSim) -> void:
	for i in _h["gecit"].size():
		var g: Dictionary = _h["gecit"][i]
		var uy := float(_d["gecit"]["uyari_m"]) * hiz
		var kap := false
		for tur in katar:
			var k: Dictionary = katar[tur]
			if k["durum"] != 1 and k["durum"] != 3:
				continue
			var on: float = k["x"] + (uy if k["durum"] == 1 else 0.0)
			var arka: float = k["x"] - boy(k) - (uy if k["durum"] == 3 else 0.0)
			# yalniz bu gecide varan katar sayilir
			if k["durum"] == 1 and float(_h["dur"][tur]) < float(g["x"]) - float(g["yari"]):
				continue
			if k["durum"] == 3 and k["x"] < float(g["x"]) - float(g["yari"]):
				continue
			if on > float(g["x"]) - float(g["yari"]) and arka < float(g["x"]) + float(g["yari"]):
				kap = true
		kapali[i] = kap
		bariyer[i] = move_toward(bariyer[i], 1.0 if kap else 0.0, dt / float(_d["gecit"]["kapanma_sn"]))
		sim.hatlar[int(g["hat"])].gecit_kapali = kap


func _kalk(k: Dictionary, sim: LimanSim) -> void:
	k["durum"] = 3
	k["t"] = 0.0
	k["v"] = 0.0
	toplam_tren += 1
	toplam_vagon += k["n"]
	sim.olay.emit("tren_cikti", 1)
	sim.olay.emit("sivi_treni" if k["tur"] == "sivi" else "kutu_treni", 1)
	sim.xp_ekle(float(_d["tecrube"]["tren"]))
	sim._isle("isletme", -float(_d[k["tur"]]["sefer"]))


# ------------------------------------------------------------------ sivi katari
func _sivi_var(sim: LimanSim) -> bool:
	var id := sim.sivi.satilik_yuk(sim)
	return id != "" and sim.sivi.stok(id) >= vagon["sivi"] * float(_d["sivi"]["vagon_ton"]) * float(_d["sivi"]["en_az"])


func _dolum(k: Dictionary, dt: float, sim: LimanSim) -> void:
	var c: Dictionary = _d["sivi"]
	if k["yuk"] == "":
		k["yuk"] = sim.sivi.satilik_yuk(sim)
	var kap := kapasite(k)
	if k["yuk"] != "" and k["ton"] < kap - 0.01 and not k["yolla"]:
		var r := sim.sivi.cek(k["yuk"], minf(ton_sn * dt, kap - k["ton"]))
		if r[0] > 0.0:
			k["kalite"] = (k["kalite"] * k["ton"] + r[1] * r[0]) / (k["ton"] + r[0])
			k["ton"] += r[0]
	var bitti: bool = k["ton"] >= kap - 0.01 or k["yolla"] or k["t"] > float(c["azami_bekleme_sn"])
	if not bitti and k["ton"] > kap * 0.3 and (k["yuk"] == "" or sim.sivi.stok(k["yuk"]) < 1.0) and k["t"] > 40.0:
		bitti = true
	if not bitti:
		return
	if k["ton"] > 0.5:
		var x := vagon_x(k, 1)
		sim.sat(k["yuk"], k["ton"], k["kalite"], "demiryolu", 3, Vector3(x, 7.0, float(_h["ray_z"]["sivi"])), float(c["prim_c"]))
		_kalk(k, sim)
	else:
		k["durum"] = 3


# ------------------------------------------------------------------ konteyner katari
func _kutu_var(sim: LimanSim) -> bool:
	return sim.konteyner.acik and sim.konteyner.ray_kutusu_sayisi() >= mini(int(_d["kutu"]["en_az"]), vagon["kutu"])


## Sahadan tren icin tir yollanabilir mi? Bos yuva numarasi ya da -1.
func ister(sim: LimanSim) -> int:
	var k: Dictionary = katar["kutu"]
	if not acik or k["kapali"] or k["yolla"] or not (k["durum"] == 2 or (k["durum"] == 1 and k["x"] > -260.0)):
		return -1
	var n: int = k["dolu"].size() + (0 if vinc["kutu"].is_empty() else 1) + sim.konteyner.ray_tirlari()
	return n if n < int(kapasite(k)) else -1


func _kutu_bekle(k: Dictionary, sim: LimanSim) -> void:
	var c: Dictionary = _d["kutu"]
	var yolda: bool = sim.konteyner.ray_tirlari() > 0 or not vinc["kutu"].is_empty()
	var dolu: bool = k["dolu"].size() >= int(kapasite(k))
	if not k["kapali"] and (k["yolla"] or k["t"] > float(c["azami_bekleme_sn"]) or (k["t"] > 45.0 and not yolda and sim.konteyner.ray_kutusu_sayisi() == 0)):
		k["kapali"] = true
	if not (dolu or k["kapali"]) or yolda or vinc["faz"] != "bos":
		return
	if k["dolu"].is_empty():
		k["durum"] = 3
		return
	var u: Dictionary = sim.konteyner._d["ucret"]
	var t := 0.0
	for q in k["dolu"]:
		t += float(u["ithal"]) * float(c["ucret_c"]) * (float(u["soguk"]) if q["sg"] else 1.0)
	t = roundf(t * sim.itibar_carpani() / 10.0) * 10.0
	sim._isle("demiryolu", t)
	sim.gelir_gecmisi.append(Vector2(sim.zaman, t))
	sim.para_geldi.emit(t, Vector3(vagon_x(k, k["n"] / 2), 9.0, float(_h["ray_z"]["kutu"])))
	sim.bildirim.emit("BILDIRIM_KUTU_TRENI", [k["dolu"].size(), "$" + Tema.sayi(t)], "iyi")
	sim.olay.emit("para_kazanildi", t)
	_kalk(k, sim)


## Ray vinci: konteyneri cikis seridindeki tirdan alir, vagona koyar.
func _vinc(dt: float, sim: LimanSim) -> void:
	var v := vinc
	var a: Dictionary = _d["vinc"]
	var hv: Dictionary = _h["vinc"]
	var k: Dictionary = katar["kutu"]
	var ko := sim.konteyner
	var h := vinc_hiz * dt
	match v["faz"]:
		"bos":
			v["y"] = move_toward(v["y"], float(hv["tasima_y"]) + 2.0, float(a["kaldirma"]) * h)
			if k["durum"] != 2:
				return
			for t in ko.tirlar:
				if t.get("ray", -1) >= 0 and t["durum"] == 3 and not t["kutu"].is_empty():
					v["tir"] = t["no"]
					v["faz"] = "tira"
					return
		"tira":
			var t := ko._arac("tir", v["tir"])
			var x := ko.tir_yol.konum(t["s"] - 4.9).x
			v["y"] = move_toward(v["y"], float(hv["tasima_y"]) + 2.0, float(a["kaldirma"]) * h)
			v["x"] = move_toward(v["x"], x, float(a["surus"]) * h)
			v["z"] = move_toward(v["z"], float(hv["z_tir"]), float(a["araba"]) * h)
			if absf(v["x"] - x) < 0.02 and absf(v["z"] - float(hv["z_tir"])) < 0.02:
				v["faz"] = "in_al"
		"in_al":
			var alt := KonteynerSahasi.ARAC_Y + KonteynerSahasi.Y
			v["y"] = move_toward(v["y"], alt, float(a["kaldirma"]) * h)
			if v["y"] <= alt + 0.01:
				v["t"] += h
				if v["t"] >= float(a["kilit"]):
					var t := ko._arac("tir", v["tir"])
					v["t"] = 0.0
					v["kutu"] = t["kutu"]
					t["kutu"] = {}
					t["durum"] = 2
					v["yuva"] = k["dolu"].size()
					v["faz"] = "kaldir"
		"kaldir":
			v["y"] = move_toward(v["y"], float(hv["tasima_y"]) + 2.0, float(a["kaldirma"]) * h)
			if v["y"] >= float(hv["tasima_y"]) + 1.99:
				v["faz"] = "vagona"
		"vagona":
			var p := yuva(k, v["yuva"])
			v["x"] = move_toward(v["x"], p.x, float(a["surus"]) * h)
			v["z"] = move_toward(v["z"], p.z, float(a["araba"]) * h)
			if absf(v["x"] - p.x) < 0.02 and absf(v["z"] - p.z) < 0.02:
				v["faz"] = "in_koy"
		"in_koy":
			var p := yuva(k, v["yuva"])
			v["y"] = move_toward(v["y"], p.y + KonteynerSahasi.Y, float(a["kaldirma"]) * h)
			if v["y"] <= p.y + KonteynerSahasi.Y + 0.01:
				v["t"] += h
				if v["t"] >= float(a["kilit"]):
					v["t"] = 0.0
					k["dolu"].append(v["kutu"])
					v["kutu"] = {}
					v["tasinan"] += 1
					v["faz"] = "bos"
					sim.olay.emit("ray_kutusu", 1)


# ------------------------------------------------------------------ kayit
func kaydet() -> Dictionary:
	var d := LimanSim._al(self, SAKLA)
	d["izin"] = izin.duplicate()
	d["_bekle"] = _bekle.duplicate()
	d["katar"] = katar.duplicate(true)
	d["vinc"] = vinc.duplicate(true)
	d["bariyer"] = bariyer.duplicate()
	return d


func yukle(d: Dictionary) -> void:
	LimanSim._koy(self, d, SAKLA)
	katar = d["katar"].duplicate(true)
	vinc = d["vinc"].duplicate(true)
	bariyer = d["bariyer"].duplicate()
