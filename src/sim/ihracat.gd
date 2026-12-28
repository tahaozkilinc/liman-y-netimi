class_name Ihracat
extends RefCounted
## Dokme ihracat: siparis gelir, silodaki mal biriktirilir, bos gemi yanasir ve yukleyici doldurur.
## siparis: {"yuk", "ton", "fiyat", "t", "asama": teklif | topla | gemi, "gemi": ad}

const RIHTIM := 5             ## 6. rihtim yalniz ihracat icindir
## Yukleme sirasi: gemi dengede kalsin diye once ortaya, sonra uclara yarim pasa; ikinci turda ambarlar tamamlanir.
const PASO := [[1, 0.5], [0, 0.5], [2, 1.0], [1, 1.0], [0, 1.0]]
const SAKLA := ["siparis", "hedef", "_bekle", "z", "kol", "hazirlik", "toplam", "toplam_gemi", "_bos_t", "paso"]

var acik := false
var siparis := {}
var yeni := false            ## oyuncu teklifi henuz gormedi
var z := 0.0                 ## yukleyicinin rihtim boyundaki yeri
var kol := 0.0               ## 0 kalkik, 1 ambarin ustunde
var hazirlik := 0.0          ## bant silodan gemiye dogru doluyor (0..1)
var paso := 0                ## PASO sirasindaki yer
var akis := 0.0              ## o an gemiye akan ton/sn
var hedef := -1              ## doldurulan ambar
var neden := "IH_BOS"
var toplam := 0.0
var toplam_gemi := 0
var ton_sn := 0.0
var _bekle := 0.0
var _bos_t := 0.0
var _d: Dictionary
var _az: Array
var _rz := 0.0
var _park := 0.0


func kur(d: Dictionary, h: Dictionary) -> void:
	_d = d
	_az = h["ambar_z"]
	_rz = h["rihtimlar"][RIHTIM]["z"]
	_park = float(h["yukleyici"]["park_z"])
	z = _park
	_bekle = float(d["ilk_sn"])


func uygula(gl: Gelistirme) -> void:
	acik = gl.deger("ihracat", "acik") > 0.0
	ton_sn = gl.deger("ihracat", "ton_sn")


## Siparis icin ayrilan, kamyonlara verilmeyecek mal.
func ayrilan(yuk: String, sim: LimanSim) -> float:
	if siparis.is_empty() or siparis["yuk"] != yuk or siparis["asama"] == "teklif":
		return 0.0
	# silolar tikandiysa liman durmasin: mal satisa acilir
	if sim._dolu_t > (4.0 if siparis["asama"] == "topla" else 25.0):
		return 0.0
	var g := gemi(sim)
	return float(siparis["ton"]) if g == null else g.kalan()


## Yuklenen ya da yuklenmeyi bekleyen gemi.
func gemi(sim: LimanSim) -> Gemi:
	for g in sim.gemiler:
		if g.yukle and not g.kacti and g.durum < Gemi.Durum.KAPAMA:
			return g
	return null


func ilerlet(dt: float, vt: float, sim: LimanSim) -> void:
	akis = 0.0
	if not acik:
		return
	if siparis.is_empty():
		_bekle -= dt
		if _bekle <= 0.0 and not sim.uzakta:
			_teklif(sim)
	else:
		siparis["t"] += dt
		match siparis["asama"]:
			"teklif":
				if siparis["t"] > float(_d["teklif_sn"]):
					reddet()
			"topla":
				if sim.stok(siparis["yuk"]) >= float(siparis["ton"]) - 0.01:
					siparis["asama"] = "hazir"
				elif siparis["t"] > float(_d["topla_sn"]):
					_kapat(sim)
					sim.itibar_degis(float(_d["itibar_iptal"]))
					sim.bildirim.emit("BILDIRIM_IHRACAT_IPTAL", [], "kotu")
	_yukle(dt, vt, sim)


func _teklif(sim: LimanSim) -> void:
	var yuk := ""
	# elde duran maldan istenmesi daha olasi
	for id in sim.acik_yukler():
		if sim.stok(id) > 200.0 and sim.rng.randf() < 0.6:
			yuk = id
	if yuk == "":
		yuk = sim.rastgele_yuk()
	var ton := roundf(minf(sim.ortalama_ton() * sim.rng.randf_range(_d["ton_c"][0], _d["ton_c"][1]), sim.silo_kapasite() * float(_d["silo_pay"])) / 10.0) * 10.0
	siparis = {"yuk": yuk, "ton": ton, "fiyat": sim.taban_fiyat(yuk) * sim.rng.randf_range(_d["fiyat_c"][0], _d["fiyat_c"][1]), "t": 0.0, "asama": "teklif", "gemi": ""}
	yeni = true
	sim.bildirim.emit("BILDIRIM_IHRACAT_TEKLIF", [ton, "@" + sim._y[yuk]["ad"]], "bilgi")


func kabul(sim: LimanSim) -> bool:
	if siparis.is_empty() or siparis["asama"] != "teklif":
		return false
	siparis["asama"] = "topla"
	siparis["t"] = 0.0
	yeni = false
	sim.olay.emit("ihracat_kabul", 1)
	return true


func reddet() -> void:
	siparis = {}
	yeni = false
	_bekle = float(_d["ara_sn"]) * 0.5


func _kapat(sim: LimanSim) -> void:
	siparis = {}
	_bekle = float(_d["ara_sn"]) * sim.rng.randf_range(0.7, 1.3)


func gemi_hazir() -> bool:
	return acik and not siparis.is_empty() and siparis["asama"] == "hazir"


## Bos gemi: kapaklari dolana kadar ambarlari siparis kadar mal alir.
func gemi_bilgisi(g: Gemi) -> void:
	siparis["asama"] = "gemi"
	siparis["gemi"] = g.ad


func gemi_bitti(g: Gemi, sim: LimanSim) -> void:
	toplam_gemi += 1
	sim.sat(g.yuk, g.toplam(), g.kalite, "ihracat", 0, Vector3(23.0, 14.0, _rz), g.fiyat / maxf(sim.fiyat(g.yuk), 0.001))
	sim.olay.emit("ihracat_gemisi", 1)
	_kapat(sim)


func gemi_kacti(sim: LimanSim) -> void:
	_kapat(sim)


## Ambarin rihtim boyundaki yeri. Gemi bu rihtima pruvasi denize donuk baglanir.
func ambar_z(g: Gemi, i: int) -> float:
	return _rz - float(g.ambar_yeri(_az)[i])


## Sirada doldurulacak ambar ve bu turda ulasacagi doluluk: [ambar, ton]; is bittiyse [-1, 0].
func _siradaki(g: Gemi) -> Array:
	while paso < PASO.size():
		var q: Array = PASO[paso]
		var son: float = g.ambar_ilk[q[0]] * float(q[1])
		if g.ambar[q[0]] < son - 0.001:
			return [q[0], son]
		paso += 1
	for i in 3:
		if g.ambar[i] < g.ambar_ilk[i] - 0.001:
			return [i, g.ambar_ilk[i]]
	return [-1, 0.0]


func _yukle(dt: float, vt: float, sim: LimanSim) -> void:
	var g := sim.rihtimdaki_gemi(RIHTIM)
	var calis := g != null and g.durum == Gemi.Durum.CALISMA
	if not calis or g.kalan() <= 0.001:
		hedef = -1
		paso = 0
		neden = "IH_BOS" if siparis.is_empty() or not calis else "IH_BITTI"
		kol = move_toward(kol, 0.0, dt / float(_d["kol_sn"]))
		# gemi yanasirken kol havada, yukleyici ortada bekler
		if kol <= 0.0 and not calis:
			z = move_toward(z, _park, float(_d["hiz"]) * dt)
		hazirlik = maxf(0.0, hazirlik - dt / float(_d["bant_sn"]))
		return
	if vt <= 0.0:
		neden = "IH_DURDU"
		return
	if sim.yagiyor() and not sim.yagmurda_devam:
		neden = "BEKLE_YAGMUR"
		kol = move_toward(kol, 0.0, vt / float(_d["kol_sn"]))
		return
	hazirlik = minf(1.0, hazirlik + vt / float(_d["bant_sn"]))
	var s := _siradaki(g)
	hedef = s[0]
	if hedef < 0:
		return
	var hz := ambar_z(g, hedef)
	if absf(z - hz) > 0.05:
		neden = "IH_YURUYOR"
		# komsu ambara gecerken boru ambardan cikacak kadar kalkar
		kol = move_toward(kol, float(_d["kol_ara"]), vt / float(_d["kol_sn"]))
		if kol <= float(_d["kol_ara"]) + 0.001:
			z = move_toward(z, hz, float(_d["hiz"]) * vt)
		return
	if g.kapak[hedef] < 0.98:
		neden = "BEKLE_KAPAK"
		return
	kol = move_toward(kol, 1.0, vt / float(_d["kol_sn"]))
	if kol < 1.0 or hazirlik < 1.0:
		neden = "IH_HAZIRLIK"
		return
	var r := sim.silodan_al(g.yuk, minf(ton_sn * vt, float(s[1]) - g.ambar[hedef]))
	if r[0] <= 0.0:
		neden = "IH_MAL_YOK"
		_bos_t += dt
		if _bos_t > float(_d["mal_yok_sn"]):
			# silolar bosaldi: gemi eldekiyle kalkar
			_bos_t = 0.0
			for i in 3:
				g.ambar_ilk[i] = g.ambar[i]
		return
	_bos_t = 0.0
	neden = "IH_YUKLUYOR"
	akis = r[0] / vt
	var once := g.icinde()
	g.kalite = (g.kalite * once + r[1] * r[0]) / (once + r[0])
	g.ambar[hedef] += r[0]
	if g.ambar_ilk[hedef] - g.ambar[hedef] < 0.001:
		g.ambar_ilk[hedef] = g.ambar[hedef]
	g.kazanc += r[0] * g.fiyat * r[1]
	toplam += r[0]
	sim._isle("isletme", -r[0] * float(sim._d["gider"]["ton_enerji"]))
	sim.olay.emit("ihracat_ton", r[0])
	sim.xp_ekle(r[0] * float(sim._d["tecrube"]["ton"]))


func kaydet() -> Dictionary:
	var d := {}
	for a in SAKLA:
		d[a] = get(a)
	return bytes_to_var(var_to_bytes(d))


func yukle(d: Dictionary) -> void:
	for a in SAKLA:
		if d.has(a):
			set(a, d[a])
	if not d.has("paso"):
		# eski kayitta yukleyici 1. rihtimdaydi
		z = _park
		kol = 0.0
		hedef = -1
