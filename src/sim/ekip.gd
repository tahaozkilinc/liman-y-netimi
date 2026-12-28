class_name Ekip
extends RefCounted
## Limani oyuncu yerine yoneten ekip. Her gorevlinin zeka seviyesi vardir: dusukken sik hata yapar ve para kaybettirir,
## egitildikce daha dogru ve daha cabuk karar verir. Gorevliler mudur ofisi buyudukce ise baslar.

const ROL := ["operasyon", "satis", "teknik", "sozlesme"]
const SAKLA := ["zeka", "izin", "egitim", "zarar", "hata_say", "karar_say", "elle", "_plan", "_satis_t", "_iste"]

var zeka := {}                  ## rol -> 1..10
var izin := {}                  ## rol -> oyuncu bu isi kendisi yapiyor
var egitim := {}                ## rol -> {"t", "sure"}
var zarar := {}                 ## rol -> hatalarin toplam maliyeti
var hata_say := {}
var karar_say := {}
var elle := {}                  ## yuk -> oyuncunun kendi kararina uyulan sure
var _plan := {}                 ## bekleyen is -> {"t", "hata"}
var _satis_t := 0.0
var _iste := {}                 ## ise basladigi haber verilen roller
var _duyuru := {}
var _d: Dictionary


func kur(d: Dictionary) -> void:
	_d = d
	for r in ROL:
		zeka[r] = 1
		izin[r] = false
		zarar[r] = 0.0
		hata_say[r] = 0
		karar_say[r] = 0


## Gorevli ise alindi mi? (mudur ofisi seviyesi)
func var_mi(rol: String, sim: LimanSim) -> bool:
	return sim.gl.seviye["mudur"] >= ROL.find(rol) + 1


## Oyuncunun kendine ayirdigi isi de oyun kapaliyken ekip yapar.
func calisiyor(rol: String, sim: LimanSim) -> bool:
	return (not izin[rol] or sim.uzakta) and var_mi(rol, sim)


func hata_orani(rol: String) -> float:
	return float(_d["hata"][zeka[rol] - 1])


## Karar vermeden once dusundugu sure.
func _dusunme(rol: String) -> float:
	return lerpf(_d["dusunme_sn"][0], _d["dusunme_sn"][1], (zeka[rol] - 1) / 9.0)


func maas(sim: LimanSim) -> float:
	var t := 0.0
	for r in ROL:
		if var_mi(r, sim):
			t += float(_d["maas_gun"]) * pow(float(_d["maas_c"]), zeka[r] - 1)
	return t


# ------------------------------------------------------------------ egitim
func egitim_ucreti(rol: String) -> float:
	return float(_d["egitim_ucret"][zeka[rol] - 1]) if zeka[rol] < 10 else 0.0


func egitim_suresi(rol: String) -> float:
	return float(_d["egitim_sn"][zeka[rol] - 1]) if zeka[rol] < 10 else 0.0


## "": egitilebilir; "yok", "bitti", "suruyor", "seviye", "para": neden olmaz.
func egitim_durumu(rol: String, sim: LimanSim) -> String:
	if not var_mi(rol, sim):
		return "yok"
	if zeka[rol] >= 10:
		return "bitti"
	if egitim.has(rol):
		return "suruyor"
	if sim.liman_seviyesi < egitim_seviyesi(rol):
		return "seviye"
	return "" if sim.para >= egitim_ucreti(rol) else "para"


func egitim_seviyesi(rol: String) -> int:
	return int(_d["egitim_sv"][zeka[rol] - 1]) if zeka[rol] < 10 else 0


func egit(rol: String, sim: LimanSim) -> bool:
	if egitim_durumu(rol, sim) != "":
		return false
	sim._isle("yatirim", -egitim_ucreti(rol))
	egitim[rol] = {"t": 0.0, "sure": egitim_suresi(rol)}
	sim.olay.emit("egitim_basladi", 1)
	return true


func egitim_ilerlet(sn: float, sim: LimanSim) -> void:
	for r in egitim.keys():
		egitim[r]["t"] += sn
		if egitim[r]["t"] >= egitim[r]["sure"]:
			egitim.erase(r)
			zeka[r] += 1
			sim.bildirim.emit("BILDIRIM_EGITIM", ["@EKIP_" + r.to_upper(), zeka[r]], "iyi")
			sim.olay.emit("egitim", 1)


# ------------------------------------------------------------------ karar
## Bir isi dusunur. Bitince {"hata": bool}, henuz karar yoksa bos doner.
func _dusun(rol: String, is_adi: String, dt: float, sim: LimanSim) -> Dictionary:
	if not _plan.has(is_adi):
		_plan[is_adi] = {"t": _dusunme(rol) * sim.rng.randf_range(0.7, 1.3), "hata": sim.rng.randf() < hata_orani(rol) and not sim.uzakta}
	_plan[is_adi]["t"] -= dt
	if _plan[is_adi]["t"] > 0.0:
		return {}
	var p: Dictionary = _plan[is_adi]
	_plan.erase(is_adi)
	karar_say[rol] += 1
	return p


func _hata(rol: String, tutar: float, metin: String, arg: Array, sim: LimanSim) -> void:
	hata_say[rol] += 1
	var u := 0.0
	if tutar > 0.0:
		u = -sim._isle("olay", -roundf(tutar / 10.0) * 10.0)
	zarar[rol] += u
	# ayni gorevlinin hatalari ust uste yazilmaz; tutar yine deftere ve Ekip sayfasina islenir
	if sim.zaman - float(_duyuru.get(rol, -INF)) >= float(_d["duyuru_ara_sn"]):
		_duyuru[rol] = sim.zaman
		sim.bildirim.emit(metin, ["@EKIP_" + rol.to_upper(), "$" + Tema.sayi(u)] + arg, "kotu")
	sim.olay.emit("ekip_hatasi", 1)


func ilerlet(dt: float, sim: LimanSim) -> void:
	egitim_ilerlet(dt, sim)
	for id in elle.keys():
		elle[id] -= dt
		if elle[id] <= 0.0:
			elle.erase(id)
	for r in ROL:
		if var_mi(r, sim) and not _iste.has(r):
			_iste[r] = true
			sim.bildirim.emit("BILDIRIM_EKIP_GELDI", ["@EKIP_" + r.to_upper()], "iyi")
	if calisiyor("operasyon", sim):
		_operasyon(dt, sim)
	if calisiyor("satis", sim):
		_satis(dt, sim)
	if calisiyor("teknik", sim):
		_teknik(dt, sim)
	if calisiyor("sozlesme", sim):
		_sozlesme(dt, sim)


func _operasyon(dt: float, sim: LimanSim) -> void:
	for g in sim.gemiler:
		if g.durum != Gemi.Durum.DEMIR or g.rihtim >= 0:
			continue
		var k := _dusun("operasyon", "gemi_%d" % g.no, dt, sim)
		if k.is_empty():
			continue
		var n := sim.onerilen_rihtim(g)
		sim.rihtim_ver(g, n)
		if k["hata"]:
			# evraklari karistirdi: gemi suresinden yer, fazladan kilavuz parasi cikar
			g.gecen += float(_d["op_gecikme_sn"])
			_hata("operasyon", g.deger * float(_d["op_zarar"]), "BILDIRIM_HATA_OPERASYON", [g.ad], sim)


func _satis(dt: float, sim: LimanSim) -> void:
	# depo tikandiysa beklemeden satar
	var dolu := sim.bant_dolu_sebep or sim.silo_toplam() > sim.silo_kapasite() * 0.92
	for id in sim.piyasa.tut:
		if sim.piyasa.tut[id] and ((dolu and not sim.sivi_mi(id) and not sim.derin_mi(id) and not sim.uretim_mi(id)) or (sim.uretim_mi(id) and sim.fabrika.dolu()) or (sim.sivi_mi(id) and sim.sivi._dolu_t > 6.0) or (sim.derin_mi(id) and sim.derin._bekle > 4.0)):
			sim.piyasa.tut[id] = false
	_satis_t -= dt
	if _satis_t > 0.0:
		return
	_satis_t = float(_d["satis_ara_sn"])
	for id in sim.piyasa.tut:
		if elle.has(id) or sim.stok(id) < 20.0:
			continue
		var oran := sim.silo_toplam() / sim.silo_kapasite()
		if sim.sivi_mi(id):
			oran = sim.sivi.ton() / maxf(sim.sivi.kapasite(), 1.0)
		elif sim.uretim_mi(id):
			oran = sim.fabrika.stok / maxf(sim.fabrika.kapasite(), 1.0)
		elif sim.derin_mi(id):
			oran = sim.derin.ton() / maxf(sim.derin.kapasite(), 1.0)
		var dogru: bool = sim.piyasa.egilim(id) > 0 and sim.piyasa.carpan[id] < 1.15 and oran < 0.55
		var ata := sim.rng.randf() < hata_orani("satis") and not sim.uzakta
		karar_say["satis"] += 1
		if ata and not dogru and not sim.ek_fiyat.has(id):
			# acele satti: bir sure ucuza gider
			var kay := minf(sim.stok(id), float(_d["satis_ton"])) * sim.fiyat(id) * (1.0 - float(_d["satis_c"]))
			sim.ek_fiyat[id] = [float(_d["satis_c"]), float(_d["satis_ara_sn"])]
			sim.piyasa.tut[id] = false
			zarar["satis"] += kay
			_hata("satis", 0.0, "BILDIRIM_HATA_SATIS", ["@" + sim._y[id]["ad"]], sim)
		else:
			sim.piyasa.tut[id] = dogru != ata


func _teknik(dt: float, sim: LimanSim) -> void:
	var o := sim.olaylar
	if o.karar_bekliyor() and o.aktif["t"] > 6.0:
		var k := _dusun("teknik", "olay", dt, sim)
		if not k.is_empty():
			var iyi := _en_iyi_secim(o.aktif, sim)
			var tur: String = o.aktif["tur"]
			if k["hata"]:
				var u: float = o.aktif["olcek"] * float(_d["teknik_zarar_dk"])
				o.karar(1 - iyi, sim)
				_hata("teknik", u, "BILDIRIM_HATA_TEKNIK", ["@OLAY_" + tur.to_upper()], sim)
			else:
				o.karar(iyi, sim, "BILDIRIM_EKIP_COZDU")
	elif not o.karar_bekliyor():
		_plan.erase("olay")
	if sim.sivi.acik:
		if not sim.sivi.vana.is_empty():
			var k := _dusun("teknik", "vana", dt, sim)
			if not k.is_empty() and not k["hata"]:
				sim.sivi.vana_kapat(sim)
		if not sim.sivi.sizinti.is_empty() and sim.sivi.onarim <= 0.0:
			var k := _dusun("teknik", "sizinti", dt, sim)
			if not k.is_empty() and not k["hata"]:
				sim.sivi.onar(sim)
		elif zeka["teknik"] >= int(_d["bakim_zeka"]) and sim.sivi.boru_sagligi() < 0.2:
			sim.sivi.bakim_yap(sim)
	if sim.konteyner.acik and not sim.konteyner.yanlislar().is_empty():
		var k := _dusun("teknik", "istif", dt, sim)
		if not k.is_empty() and not k["hata"]:
			sim.konteyner.duzelt_iste()


## Usta bir amirin secimi.
func _en_iyi_secim(a: Dictionary, sim: LimanSim) -> int:
	match a["tur"]:
		"firtina", "firsat", "grev", "elektrik", "denetim", "silo", "kaza", "sis":
			return 0
		"tir":
			# arkasinda kuyruk varsa cekici cagirir
			return 0 if sim.hatlar[a["hat"]].kamyonlar.size() > 5 else 1
	if a["tur"] in ["kalmar", "cekici"]:
		return 0 if sim.rihtimdaki_gemi(2) else 1
	if a["rihtim"] < 0:
		return 1
	# ariza, gumruk: gemi yetismeyecekse hizlisina para ver
	var g := sim.rihtimdaki_gemi(a["rihtim"])
	return 0 if g and g.gecen + sim.kalan_sure(g) + 60.0 > g.serbest and g.deger * 0.05 > a["ucret"][0] * 0.5 else 1


func _sozlesme(dt: float, sim: LimanSim) -> void:
	var ih := sim.ihracat
	if not ih.siparis.is_empty() and ih.siparis["asama"] == "teklif":
		var q := _dusun("sozlesme", "ihracat", dt, sim)
		if not q.is_empty():
			# hatada siparisi kacirir
			if q["hata"]:
				ih.reddet()
				_hata("sozlesme", 0.0, "BILDIRIM_HATA_IHRACAT", [], sim)
			else:
				ih.kabul(sim)
	else:
		_plan.erase("ihracat")
	var s := sim.sozlesme
	if not s.aktif.is_empty() or s.teklifler.is_empty():
		_plan.erase("sozlesme")
		return
	var k := _dusun("sozlesme", "sozlesme", dt, sim)
	if k.is_empty():
		return
	if k["hata"]:
		# kosullari okumadan imzaladi
		var i := s.teklifler.size() - 1
		var u: float = s.teklifler[i]["ton"] * sim.taban_fiyat(s.teklifler[i]["yuk"]) * float(_d["sozlesme_zarar"])
		if sim.sozlesme_imzala(i):
			_hata("sozlesme", u, "BILDIRIM_HATA_SOZLESME", [], sim)
		return
	# gecmis basariya gore: guvenli, dengeli ya da riskli
	var z := float(sim.gorev.sayac.get("gemi_zamaninda", 0.0)) / maxf(sim.biten_gemi, 1.0)
	sim.sozlesme_imzala(mini(0 if z < 0.55 else (1 if z < 0.92 else 2), s.teklifler.size() - 1))


func kaydet() -> Dictionary:
	var d := {}
	for a in SAKLA:
		d[a] = get(a)
	return bytes_to_var(var_to_bytes(d))


func yukle(d: Dictionary) -> void:
	for a in SAKLA:
		if d.has(a):
			set(a, d[a])
