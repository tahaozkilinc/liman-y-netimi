class_name LimanSim
extends RefCounted
## Liman benzetimi. Hicbir gorsel dugume bagli degildir; ekransiz calisir.

signal olay(ad: String, miktar: float)
signal para_geldi(miktar: float, yer: Vector3)
signal bildirim(anahtar: String, args: Array, tur: String)
signal kepce_bosaldi

const KUME := 1.0 / 15.0

var rng := RandomNumberGenerator.new()
var zaman := 0.0
var para := 0.0
var toplam_ton := 0.0
var satilan_ton := 0.0
var gelen_ton := 0.0
var biten_gemi := 0

var gemiler: Array[Gemi] = []
var vinc := Vinc.new()
var bunker := 0.0
var bunker_islak := 0.0
var hat_yuk := ""                       ## bunker + bant uzerindeki mal turu
var bant: PackedFloat32Array = []
var bant_islak: PackedFloat32Array = []
var bant_kayma := 0.0
var bant_artik := 0.0
var bant_calisiyor := false
var bant_dolu_sebep := false
var silolar: Array[Dictionary] = []
var kamyonlar: Array[Kamyon] = []
var yol: Yol
var kapi_kapali := false

var hava := "acik"
var hava_sure := 0.0
var hava_ilk := true
var yagmur := 0.0
var bulut := 0.0
var ruzgar := 1.0
var yagmurda_devam := false

var gelir_gecmisi: Array[Vector2] = []  ## (zaman, tutar)

var _gemi_no := 0
var _kamyon_no := 0
var _gemi_bekle := 0.0
var _kamyon_bekle := 0.0
var _s_tarti1 := 0.0
var _s_tarti2 := 0.0
var _s_bekle := 0.0
var _s_dolum: Array[float] = []
var _bant_giris_z := 0.0
var _hucre_rihtim := 0
var _d: Dictionary
var _e: Dictionary
var _h: Dictionary
var _g: Dictionary
var _hv: Dictionary
var _y: Dictionary
var _son_ad := ""


func _init(veri: Object, tohum := 0) -> void:
	_d = veri.denge
	_e = veri.ekipman
	_h = veri.harita
	_g = veri.gemiler
	_hv = veri.hava
	_y = veri.yukler
	if tohum == 0:
		rng.randomize()
	else:
		rng.seed = tohum
	para = _d["baslangic_parasi"]
	_gemi_bekle = _d["ilk_gemi_gecikme_sn"]
	vinc.z = _h["vinc"]["z_baslangic"]
	vinc.kapasite = _e["vinc"]["kepce_ton"]
	var b: Dictionary = _h["bant"]
	var rb: float = absf(b["rihtim"]["z1"] - b["rihtim"]["z0"])
	var eb: float = Vector2(b["egik"]["x1"] - b["egik"]["x0"], b["egik"]["y1"] - b["egik"]["y0"]).length()
	var hb: float = _e["bant"]["hucre_boy"]
	_hucre_rihtim = int(rb / hb)
	bant.resize(int((rb + eb + _e["bant"]["asansor_boy"]) / hb))
	bant.fill(0.0)
	bant_islak.resize(bant.size())
	bant_islak.fill(0.0)
	for i in int(_e["silo"]["adet"]):
		silolar.append({"yuk": "", "ton": 0.0, "kalite": 1.0})
	var stok: Dictionary = _d["baslangic_stok"]
	silolar[-1] = {"yuk": stok["yuk"], "ton": float(stok["ton"]), "kalite": 1.0}
	gelen_ton += float(stok["ton"])
	var k: Dictionary = _h["kamyon_yolu"]
	yol = Yol.kur(k["noktalar"], k["kose_yaricap"])
	_s_tarti1 = yol.en_yakin(Vector2(-34, k["kantar_giris_z"])) + 1.9
	_s_bekle = yol.en_yakin(Vector2(k["bekleme_x"], -160))
	for x in k["dolum_x"]:
		_s_dolum.append(yol.en_yakin(Vector2(x, -160)) + 3.9)
	_s_tarti2 = yol.en_yakin(Vector2(-42, k["kantar_cikis_z"]), _s_dolum[0]) + 1.9
	hava = _hv["ilk"]
	hava_sure = _hv["ilk_sure"]


# ------------------------------------------------------------------ genel
func ilerlet(dt: float) -> void:
	while dt > 0.0:
		var a := minf(dt, KUME)
		_adim(a)
		dt -= a


func _adim(dt: float) -> void:
	zaman += dt
	_hava(dt)
	_gemiler(dt)
	_vinc(dt)
	_bant(dt)
	_kamyonlar(dt)


func gun_saati() -> float:
	return fposmod(_d["baslangic"]["saat"] + zaman / _d["gun_suresi_sn"] * 24.0, 24.0)


func gecen_gun() -> int:
	return int((_d["baslangic"]["saat"] + zaman / _d["gun_suresi_sn"] * 24.0) / 24.0)


func saat_carpani() -> float:
	## 1 gercek saniye kac oyun saati
	return 24.0 / _d["gun_suresi_sn"]


func dakikalik_gelir() -> float:
	var t := 0.0
	for g in gelir_gecmisi:
		t += g.y
	return t / minf(maxf(zaman, 20.0), 90.0) * 60.0


func yuk_geliri(id: String) -> float:
	return _y[id]["gelir_ton"]


# ------------------------------------------------------------------ hava
func _hava(dt: float) -> void:
	hava_sure -= dt
	if hava_sure <= 0.0:
		var yeni := ""
		if hava_ilk:
			yeni = _hv["ilk_sonraki"]
			hava_ilk = false
		else:
			yeni = _agirlikli(_hv["durumlar"][hava]["gecis"])
		hava_degistir(yeni)
	var h: Dictionary = _hv["durumlar"][hava]
	var k: float = dt / _hv["gecis_sn"]
	yagmur = move_toward(yagmur, h["yagmur"], k)
	bulut = move_toward(bulut, h["bulut"], k)
	ruzgar = move_toward(ruzgar, h["ruzgar"], k)


func hava_degistir(yeni: String) -> void:
	var eski := hava
	hava = yeni
	var s: Array = _hv["durumlar"][yeni]["sure"]
	hava_sure = rng.randf_range(s[0], s[1])
	if yeni == "yagmur" and eski != "yagmur":
		bildirim.emit("BILDIRIM_YAGMUR", [], "uyari")
	elif eski == "yagmur":
		bildirim.emit("BILDIRIM_YAGMUR_BITTI", [], "iyi")


func yagiyor() -> bool:
	return yagmur > _d["yagmur_esigi"]


func _agirlikli(d: Dictionary) -> String:
	var t := 0.0
	for k in d:
		t += d[k]
	var r := rng.randf() * t
	for k in d:
		r -= d[k]
		if r <= 0.0:
			return k
	return d.keys()[0]


# ------------------------------------------------------------------ gemiler
func rihtimdaki_gemi() -> Gemi:
	for g in gemiler:
		if g.rihtimda() or g.durum == Gemi.Durum.YANASMA:
			return g
	return null


func bekleyen_gemi() -> Gemi:
	for g in gemiler:
		if g.durum == Gemi.Durum.DEMIR:
			return g
	return null


func rihtim_bos() -> bool:
	if rihtimdaki_gemi() != null:
		return false
	for g in gemiler:
		if g.durum == Gemi.Durum.AYRILMA and g.ilerleme() < _d["ayrilirken_rihtim_bosalir_oran"]:
			return false
	return true


func rihtim_ver(g: Gemi) -> bool:
	if g == null or g.durum != Gemi.Durum.DEMIR or not rihtim_bos():
		return false
	g.gec(Gemi.Durum.YANASMA, _d["gemi_sureleri"]["yanasma"])
	olay.emit("rihtim_verildi", 1)
	bildirim.emit("BILDIRIM_YANASIYOR", [g.ad], "bilgi")
	return true


func gemi_uret() -> Gemi:
	var g := Gemi.new()
	_gemi_no += 1
	g.no = _gemi_no
	var tip: Dictionary = {}
	if _gemi_no == 1:
		for q in _g["tipler"]:
			if q.get("ilk", false):
				tip = q
	else:
		var ag := {}
		for q in _g["tipler"]:
			ag[q["id"]] = q["agirlik"]
		var sec := _agirlikli(ag)
		for q in _g["tipler"]:
			if q["id"] == sec:
				tip = q
	for i in 3:
		g.ambar[i] = tip["ambar"][i]
		g.ambar_ilk[i] = tip["ambar"][i]
	if _gemi_no == 1:
		g.ad = _g["adlar"][0]
		g.yuk = "misir"
		g.model = _g["modeller"][0]
	else:
		while g.ad == "" or g.ad == _son_ad:
			g.ad = _g["adlar"][rng.randi() % _g["adlar"].size()]
		var ay := {}
		for id in _y:
			ay[id] = _y[id]["agirlik"]
		g.yuk = _agirlikli(ay)
		g.model = _g["modeller"][(_gemi_no - 1) % _g["modeller"].size()]
	_son_ad = g.ad
	gelen_ton += g.toplam()
	g.gec(Gemi.Durum.GIRIS, _d["gemi_sureleri"]["giris"])
	if _gemi_no == 1:
		g.t = g.sure * float(_d["ilk_gemi_yol_orani"])
	gemiler.append(g)
	return g


func _gemiler(dt: float) -> void:
	var bekleyen := false
	for g in gemiler:
		if g.durum == Gemi.Durum.GIRIS or g.durum == Gemi.Durum.DEMIR:
			bekleyen = true
	if not bekleyen:
		_gemi_bekle -= dt
		if _gemi_bekle <= 0.0:
			var g := gemi_uret()
			_gemi_bekle = _d["gemi_araligi_sn"]
			bildirim.emit("BILDIRIM_GEMI_GELIYOR", [g.ad, "@" + _y[g.yuk]["ad"]], "bilgi")
	var s: Dictionary = _d["gemi_sureleri"]
	for i in range(gemiler.size() - 1, -1, -1):
		var g := gemiler[i]
		g.t += dt
		match g.durum:
			Gemi.Durum.GIRIS:
				if g.t >= g.sure:
					g.gec(Gemi.Durum.DEMIR, 1.0)
					bildirim.emit("BILDIRIM_DEMIRDE", [g.ad], "uyari")
					olay.emit("gemi_demirledi", 1)
			Gemi.Durum.YANASMA:
				if g.t >= g.sure:
					g.gec(Gemi.Durum.BAGLAMA, s["baglama"])
			Gemi.Durum.BAGLAMA:
				_kapaklar(g, dt, g.t > g.sure * 0.35 and not _kapak_kapansin())
				if g.t >= g.sure:
					g.gec(Gemi.Durum.CALISMA, 1.0)
					bildirim.emit("BILDIRIM_BOSALTMA_BASLADI", [g.ad], "iyi")
			Gemi.Durum.CALISMA:
				g.bosaltma_suresi += dt
				_kapaklar(g, dt, not _kapak_kapansin())
				if g.kalan() <= 0.001 and vinc.kepce <= 0.0 and vinc.faz <= Vinc.Faz.KOPRU:
					g.gec(Gemi.Durum.KAPAMA, s["kapama"])
					biten_gemi += 1
					olay.emit("gemi_tamamlandi", 1)
					bildirim.emit("BILDIRIM_GEMI_BITTI", [g.ad, g.toplam()], "iyi")
			Gemi.Durum.KAPAMA:
				_kapaklar(g, dt, false)
				if g.t >= g.sure:
					g.gec(Gemi.Durum.AYRILMA, s["ayrilma"])
			Gemi.Durum.AYRILMA:
				if g.t >= g.sure:
					g.durum = Gemi.Durum.GITTI
					gemiler.remove_at(i)


func _kapak_kapansin() -> bool:
	return yagiyor() and not yagmurda_devam and (vinc.faz <= Vinc.Faz.KOPRU or vinc.faz >= Vinc.Faz.TASIMA)


func _kapaklar(g: Gemi, dt: float, acik: bool) -> void:
	var k: float = dt / _e["kapak_suresi_sn"]
	for i in 3:
		var a := acik and (g.ambar[i] > 0.001 or i == vinc.hedef)
		g.kapak[i] = move_toward(g.kapak[i], 1.0 if a else 0.0, k)


# ------------------------------------------------------------------ vinc
func ambar_z(i: int) -> float:
	return _h["rihtimlar"][0]["z"] + _h["ambar_z"][i]


func _vinc(dt: float) -> void:
	var v := vinc
	var ve: Dictionary = _e["vinc"]
	var su: Dictionary = ve["sure"]
	var g := rihtimdaki_gemi()
	var calisir := g != null and g.durum == Gemi.Durum.CALISMA
	v.hiz_olcum = lerpf(v.hiz_olcum, 0.0, dt / 14.0)
	v.t += dt
	match v.faz:
		Vinc.Faz.BEKLE, Vinc.Faz.KOPRU:
			if not calisir:
				v.faz = Vinc.Faz.BEKLE
				v.hedef = -1
				v.neden = "BEKLE_GEMI"
				return
			if yagiyor() and not yagmurda_devam:
				v.faz = Vinc.Faz.BEKLE
				v.neden = "BEKLE_YAGMUR"
				return
			if hat_yuk != "" and hat_yuk != g.yuk:
				v.faz = Vinc.Faz.BEKLE
				v.neden = "BEKLE_HAT"
				return
			if g.kalan() <= 0.001:
				v.neden = "BEKLE_BITTI"
				v.faz = Vinc.Faz.BEKLE
				return
			if v.hedef < 0 or g.ambar[v.hedef] <= 0.001:
				v.hedef = _ambar_sec(g)
			var hz := ambar_z(v.hedef)
			if absf(v.z - hz) > 0.01:
				v.faz = Vinc.Faz.KOPRU
				v.neden = "KOPRU"
				v.z = move_toward(v.z, hz, ve["kopru_hizi"] * dt)
				return
			if g.kapak[v.hedef] < 0.98:
				v.neden = "BEKLE_KAPAK"
				v.faz = Vinc.Faz.BEKLE
				return
			v.gec(Vinc.Faz.INIS, su["inis"])
		Vinc.Faz.INIS:
			if v.t >= v.sure:
				v.gec(Vinc.Faz.KAPMA, su["kapma"])
		Vinc.Faz.KAPMA:
			if v.t >= v.sure:
				var m := minf(v.kapasite, g.ambar[v.hedef]) if g != null else 0.0
				if g != null:
					g.ambar[v.hedef] = maxf(0.0, g.ambar[v.hedef] - m)
					var kal: float = _d["islak_yuk_deger_carpani"] if yagiyor() else 1.0
					g.kazanc += m * yuk_geliri(g.yuk) * kal
				v.kepce = m
				v.gec(Vinc.Faz.KALDIRMA, su["kaldirma"])
		Vinc.Faz.KALDIRMA:
			if v.t >= v.sure:
				v.gec(Vinc.Faz.TASIMA, su["tasima"])
		Vinc.Faz.TASIMA:
			if v.t >= v.sure:
				v.gec(Vinc.Faz.BOSALTMA, su["bosaltma"])
		Vinc.Faz.BOSALTMA:
			if v.kepce > 0.0:
				if bunker + v.kepce > _e["bunker"]["kapasite"]:
					v.t = 0.0
					v.neden = "BEKLE_BUNKER"
				elif v.t >= v.sure * 0.35:
					hat_yuk = g.yuk if g != null else hat_yuk
					bunker += v.kepce
					if yagiyor():
						bunker_islak += v.kepce
					toplam_ton += v.kepce
					v.tasinan += v.kepce
					v.hiz_olcum += v.kepce / 14.0
					olay.emit("ton_bosaltildi", v.kepce)
					kepce_bosaldi.emit()
					v.kepce = 0.0
					v.cevrim += 1
					v.neden = "CALISIYOR"
			elif v.t >= v.sure:
				v.gec(Vinc.Faz.DONUS, su["donus"])
		Vinc.Faz.DONUS:
			if v.t >= v.sure:
				if g != null and v.hedef >= 0:
					var en := _ambar_sec(g)
					if g.ambar[v.hedef] <= 0.001 or g.ambar[en] - g.ambar[v.hedef] > ve["ambar_degistirme_farki_ton"]:
						v.hedef = en if g.kalan() > 0.001 else -1
				v.faz = Vinc.Faz.BEKLE
				v.neden = "CALISIYOR"


## Gemiyi dengede tutmak icin en dolu ambari secer; esitlikte yakin olani.
func _ambar_sec(g: Gemi) -> int:
	var iyi := 0
	var puan := -INF
	for i in 3:
		if g.ambar[i] <= 0.001:
			continue
		var p := g.ambar[i] - absf(ambar_z(i) - vinc.z) * 3.0
		if p > puan:
			puan = p
			iyi = i
	return iyi


# ------------------------------------------------------------------ bant ve silo
func bant_yuku() -> float:
	var t := 0.0
	for q in bant:
		t += q
	return t


func silo_toplam() -> float:
	var t := 0.0
	for s in silolar:
		t += s["ton"]
	return t


func silo_kapasite() -> float:
	return silolar.size() * float(_e["silo"]["kapasite"])


func _silo_sec(yuk: String) -> int:
	var kap: float = _e["silo"]["kapasite"]
	var bos := -1
	for i in silolar.size():
		var s := silolar[i]
		if s["yuk"] == yuk and s["ton"] < kap - 0.01:
			return i
		if bos < 0 and s["ton"] <= 0.01:
			bos = i
	return bos


func _bant(dt: float) -> void:
	var be: Dictionary = _e["bant"]
	var hb: float = be["hucre_boy"]
	var n := bant.size()
	bant_calisiyor = false
	if hat_yuk == "":
		return
	var hedef := _silo_sec(hat_yuk)
	if hedef < 0:
		if not bant_dolu_sebep:
			bildirim.emit("BILDIRIM_DEPO_DOLU", [], "uyari")
		bant_dolu_sebep = true
		return
	bant_dolu_sebep = false
	bant_calisiyor = true
	var adim: float = be["hiz"] * dt
	bant_kayma += adim
	bant_artik += adim
	while bant_artik >= hb:
		bant_artik -= hb
		_siloya(bant[n - 1], bant_islak[n - 1], hedef)
		for i in range(n - 1, 0, -1):
			bant[i] = bant[i - 1]
			bant_islak[i] = bant_islak[i - 1]
		bant[0] = 0.0
		bant_islak[0] = 0.0
	# bunkerden banda akis
	if bunker > 0.0:
		var a := minf(bunker, be["ton_sn"] * dt)
		var gz: float = _h["bant"]["rihtim"]["z0"]
		var c := clampi(int((gz - vinc.z) / hb), 0, _hucre_rihtim - 1)
		var isl := bunker_islak * a / bunker
		bant[c] += a
		bant_islak[c] += isl
		bunker -= a
		bunker_islak -= isl
		if bunker < 0.0001:
			bunker = 0.0
			bunker_islak = 0.0
	elif bant_yuku() < 0.0001 and vinc.kepce <= 0.0:
		hat_yuk = ""


func _siloya(ton: float, islak: float, i: int) -> void:
	if ton <= 0.0:
		return
	var s := silolar[i]
	var kal: float = 1.0 - (islak / ton) * (1.0 - float(_d["islak_yuk_deger_carpani"]))
	s["kalite"] = (s["kalite"] * s["ton"] + kal * ton) / (s["ton"] + ton) if s["ton"] > 0.01 else kal
	s["yuk"] = hat_yuk
	s["ton"] += ton


# ------------------------------------------------------------------ kamyonlar
func _bekleyen_yuk() -> float:
	var t := silo_toplam()
	for k in kamyonlar:
		if k.durum < Kamyon.Durum.DOLUM:
			t -= _e["kamyon"]["kapasite"]
		elif k.durum == Kamyon.Durum.DOLUM:
			t -= _e["kamyon"]["kapasite"] - k.ton
	return t


func _dolum_silosu() -> int:
	var iyi := -1
	for i in silolar.size():
		if silolar[i]["ton"] > 0.01 and (iyi < 0 or silolar[i]["ton"] > silolar[iyi]["ton"]):
			iyi = i
	return iyi


func dolum_akiyor(agiz: int) -> Kamyon:
	for k in kamyonlar:
		if k.durum == Kamyon.Durum.DOLUM and k.agiz == agiz and k.t > 0.4 and k.yuk != "":
			return k
	return null


func _kamyonlar(dt: float) -> void:
	var ke: Dictionary = _e["kamyon"]
	_kamyon_bekle -= dt
	if _kamyon_bekle <= 0.0 and kamyonlar.size() < int(ke["azami"]):
		if _bekleyen_yuk() >= ke["asgari_yuk"] or (silo_toplam() > 0.5 and kamyonlar.is_empty() and hat_yuk == ""):
			var y := Kamyon.new()
			_kamyon_no += 1
			y.no = _kamyon_no
			y.v = ke["hiz"]
			kamyonlar.append(y)
			_kamyon_bekle = ke["cikis_araligi_sn"]
	var on_s := INF
	for i in kamyonlar.size():
		var k := kamyonlar[i]
		var hedef := INF
		k.t += dt
		match k.durum:
			Kamyon.Durum.GELIYOR:
				hedef = _s_tarti1
				if k.s >= _s_tarti1 - 0.15:
					k.durum = Kamyon.Durum.TARTI_BOS
					k.t = 0.0
			Kamyon.Durum.TARTI_BOS:
				hedef = _s_tarti1
				if k.t >= ke["tarti_sn"]:
					k.durum = Kamyon.Durum.DOLUMA
			Kamyon.Durum.DOLUMA:
				if k.agiz < 0:
					hedef = _s_bekle
					if k.s > _s_bekle - 14.0:
						var dolu := [false, false]
						for q in kamyonlar:
							if q != k and q.agiz >= 0 and q.durum <= Kamyon.Durum.KANTARA:
								if q.durum <= Kamyon.Durum.DOLUM or q.s < _s_dolum[q.agiz] + 13.0:
									dolu[q.agiz] = true
						if not dolu[1]:
							k.agiz = 1 if dolu[0] else 0
				if k.agiz >= 0:
					hedef = _s_dolum[k.agiz]
					if k.s >= hedef - 0.15:
						k.durum = Kamyon.Durum.DOLUM
						k.t = 0.0
			Kamyon.Durum.DOLUM:
				hedef = _s_dolum[k.agiz]
				if k.t > 0.4:
					_doldur(k, dt, ke)
			Kamyon.Durum.KANTARA:
				hedef = _s_tarti2
				if k.s >= _s_tarti2 - 0.15:
					k.durum = Kamyon.Durum.TARTI_DOLU
					k.t = 0.0
			Kamyon.Durum.TARTI_DOLU:
				hedef = _s_tarti2
				if k.t >= ke["tarti_sn"]:
					_kamyon_sat(k)
					k.durum = Kamyon.Durum.GIDIYOR
		# hareket: hedefte dur, onundekini takip et
		var son := minf(hedef, on_s - float(ke["takip"]))
		var mes := maxf(0.0, son - k.s)
		var v_izin := minf(ke["hiz"], sqrt(2.0 * ke["ivme"] * mes))
		k.v = minf(v_izin, k.v + ke["ivme"] * dt)
		k.s = minf(k.s + k.v * dt, maxf(son, k.s))
		if mes < 0.12:
			k.v = 0.0
			k.s = maxf(k.s, son) if son < INF else k.s
		on_s = k.s
	if not kamyonlar.is_empty() and kamyonlar[0].s >= yol.uzunluk - 0.5:
		kamyonlar.remove_at(0)


func _doldur(k: Kamyon, dt: float, ke: Dictionary) -> void:
	var i := -1
	if k.yuk == "":
		i = _dolum_silosu()
		if i >= 0:
			k.yuk = silolar[i]["yuk"]
	else:
		for j in silolar.size():
			if silolar[j]["yuk"] == k.yuk and silolar[j]["ton"] > 0.01 and (i < 0 or silolar[j]["ton"] > silolar[i]["ton"]):
				i = j
	var bitti := false
	if i >= 0:
		var s := silolar[i]
		var a := minf(minf(s["ton"], ke["dolum_ton_sn"] * dt), ke["kapasite"] - k.ton)
		k.kalite = (k.kalite * k.ton + s["kalite"] * a) / maxf(k.ton + a, 0.0001)
		k.ton += a
		s["ton"] -= a
		if s["ton"] < 0.01:
			k.ton += s["ton"]
			s["ton"] = 0.0
			s["yuk"] = ""
		bitti = k.ton >= ke["kapasite"] - 0.001
	else:
		# silo bitti: yeterli yuk varsa yola cik, yoksa biraz bekle
		bitti = k.ton >= ke["asgari_yuk"] or (k.ton > 0.0 and k.t > 9.0) or k.t > 40.0
	if bitti:
		k.durum = Kamyon.Durum.KANTARA


func _kamyon_sat(k: Kamyon) -> void:
	if k.ton <= 0.0:
		return
	var tutar := roundf(k.ton * yuk_geliri(k.yuk) * k.kalite)
	para += tutar
	satilan_ton += k.ton
	gelir_gecmisi.append(Vector2(zaman, tutar))
	while gelir_gecmisi.size() > 0 and gelir_gecmisi[0].x < zaman - 90.0:
		gelir_gecmisi.pop_front()
	var p := yol.konum(k.s)
	para_geldi.emit(tutar, Vector3(p.x, 5.0, p.y))
	olay.emit("para_kazanildi", tutar)
	olay.emit("kamyon_cikti", 1)


## Kutle korunumu denetimi: gelen - (gemide + kepcede + bunkerde + bantta + siloda + kamyonda + satilan)
func kutle_hatasi() -> float:
	var t := vinc.kepce + bunker + bant_yuku() + silo_toplam() + satilan_ton
	for g in gemiler:
		t += g.kalan()
	for k in kamyonlar:
		if k.durum < Kamyon.Durum.GIDIYOR:
			t += k.ton
	return gelen_ton - t


# ------------------------------------------------------------------ gosterge yardimcilari
## Gemi bosaltmasinin kalan suresi (gercek saniye, 1x hizda).
func kalan_sure(g: Gemi) -> float:
	var su: Dictionary = _e["vinc"]["sure"]
	var c := 0.0
	for k in su:
		c += su[k]
	var hiz := minf(vinc.kapasite / c, _e["bant"]["ton_sn"])
	return g.kalan() / hiz


func vinc_hizi_saat() -> float:
	## ton / oyun saati
	return vinc.hiz_olcum / saat_carpani()
