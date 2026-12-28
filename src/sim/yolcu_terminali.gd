class_name YolcuTerminali
extends RefCounted
## Yolcu terminali: kruvaziyer gelir, yolcular iner, carsida para harcar, biner ve gemi gider.
## Gemi kendi manevra yapar; liman agzini ve romorkorleri kullanmaz.

enum {BOS, GELIYOR, BAGLANIYOR, INIYOR, GEZI, BINIYOR, GIDIYOR}

const SAKLA := ["durum", "t", "sure", "ad", "kisi", "sayac", "gecen", "memnun", "tur", "kazanc", "toplam_gemi", "toplam_kisi", "_bekle", "_son_ad"]

var acik := false
var durum := BOS
var t := 0.0
var sure := 1.0                  ## manevranin ya da gezinin suresi
var ad := ""
var kisi := 0
var sayac := 0.0                 ## bu asamada inen ya da binen yolcu
var gecen := 0.0                 ## baglandiktan sonra gecen sure
var memnun := 1.0
var tur := false                 ## sehir turu duzenlendi
var kazanc := 0.0
var toplam_gemi := 0
var toplam_kisi := 0.0
var azami := 1500.0
var hiz := 30.0                  ## yolcu / sn
var harcama := 90.0

var _bekle := 0.0
var _son_ad := ""
var _d: Dictionary
var _h: Dictionary


func kur(d: Dictionary, h: Dictionary) -> void:
	_d = d
	_h = h
	_bekle = float(d["ilk_sn"])


func uygula(gl: Gelistirme) -> void:
	acik = gl.deger("yolcu", "acik") > 0.0
	azami = gl.deger("ysalon", "kisi")
	hiz = gl.deger("ysalon", "hiz")
	harcama = gl.deger("ycarsi", "harcama")


func bagli() -> bool:
	return durum >= BAGLANIYOR and durum <= BINIYOR


func gemi_var() -> bool:
	return durum != BOS


func ilerleme() -> float:
	return clampf(t / maxf(sure, 0.001), 0.0, 1.0)


## Bagliyken isin tamamindaki yeri, 0-1.
func oran() -> float:
	match durum:
		INIYOR:
			return 0.4 * sayac / maxf(kisi, 1.0)
		GEZI:
			return 0.4 + 0.2 * ilerleme()
		BINIYOR:
			return 0.6 + 0.4 * sayac / maxf(kisi, 1.0)
		GIDIYOR:
			return 1.0
	return 0.0


## Tarifedeki kalis suresi.
func plan_sn() -> float:
	return 2.0 * kisi / float(_d["plan_hiz"]) + float(_d["gezi_sn"]) + (float(_d["tur"]["gezi_sn"]) if tur else 0.0)


func kalan_sn() -> float:
	match durum:
		INIYOR:
			return (2.0 * kisi - sayac) / hiz + _gezi_sn()
		GEZI:
			return sure - t + kisi / hiz
		BINIYOR:
			return (kisi - sayac) / hiz
	return maxf(sure - t, 0.0)


func _gezi_sn() -> float:
	return float(_d["gezi_sn"]) + (float(_d["tur"]["gezi_sn"]) if tur else 0.0)


func tur_ucreti(sim: LimanSim) -> float:
	return roundf(kisi * harcama * sim.gelir_carpani() * float(_d["tur"]["ucret_c"]) / 100.0) * 100.0


func tur_olur(sim: LimanSim) -> bool:
	return not tur and durum >= GELIYOR and durum <= INIYOR and sim.para >= tur_ucreti(sim)


## Yolculara sehir turu: carsida ve sehirde daha cok harcarlar, gemi biraz daha uzun kalir.
func tur_duzenle(sim: LimanSim) -> bool:
	if not tur_olur(sim):
		return false
	kazanc += sim._isle("yolcu", -tur_ucreti(sim))
	tur = true
	sim.olay.emit("sehir_turu", 1)
	return true


func _gec(d: int, s: float) -> void:
	durum = d
	t = 0.0
	sure = s
	sayac = 0.0


func ilerlet(dt: float, sim: LimanSim) -> void:
	if not acik:
		return
	if bagli():
		gecen += dt
		if sim.olaylar.firtina:
			memnun -= dt * float(_d["firtina_kayip_sn"])
	match durum:
		BOS:
			_bekle -= dt
			if _bekle <= 0.0 and not sim.olaylar.firtina:
				_cagir(sim)
		GELIYOR:
			t += dt
			if t >= sure:
				_gec(BAGLANIYOR, float(_d["baglama_sn"]))
		BAGLANIYOR:
			t += dt
			if t >= sure:
				_gec(INIYOR, 1.0)
				sim.bildirim.emit("BILDIRIM_YOLCU_INIYOR", [ad, float(kisi)], "iyi")
		INIYOR:
			var a := minf(hiz * dt, kisi - sayac)
			sayac += a
			_gelir(a * float(_d["ucret"]), sim)
			sim.olay.emit("yolcu", a)
			sim.xp_ekle(a * float(_d["xp_kisi"]))
			if sayac >= kisi - 0.001:
				sim.para_geldi.emit(kazanc, _yer())
				_gec(GEZI, _gezi_sn())
		GEZI:
			t += dt
			_gelir(kisi * harcama * (float(_d["tur"]["harcama_c"]) if tur else 1.0) * minf(dt, sure - t + dt) / sure, sim)
			if t >= sure:
				_gec(BINIYOR, 1.0)
		BINIYOR:
			sayac += minf(hiz * dt, kisi - sayac)
			if sayac >= kisi - 0.001:
				_bitir(sim)
		GIDIYOR:
			t += dt
			if t >= sure:
				_gec(BOS, 1.0)
				_bekle = float(_d["ara_sn"])


func _yer() -> Vector3:
	return Vector3(_h["salon"][0], 16.0, _h["salon"][1])


func _gelir(x: float, sim: LimanSim) -> void:
	kazanc += sim._isle("yolcu", x * memnun_carpani() * sim.gelir_carpani())


func memnun_carpani() -> float:
	return clampf(memnun, float(_d["memnun"][0]), float(_d["memnun"][1]))


func _cagir(sim: LimanSim) -> void:
	var l: Array = _d["adlar"]
	while ad == _son_ad or ad == "":
		ad = l[sim.rng.randi() % l.size()]
		if l.size() < 2:
			break
	_son_ad = ad
	kisi = int(azami * sim.itibar_carpani() * sim.rng.randf_range(1.0 - float(_d["sapma"]), 1.0))
	tur = false
	kazanc = 0.0
	gecen = 0.0
	# iyi limana gelen yolcu bastan keyiflidir
	memnun = lerpf(0.9, 1.1, sim.itibar / 100.0)
	_gec(GELIYOR, float(_d["giris_sn"]))
	sim.bildirim.emit("BILDIRIM_YOLCU_GELIYOR", [ad, float(kisi)], "bilgi")


func _bitir(sim: LimanSim) -> void:
	# tarifeden erken biten kalis yolcuyu sevindirir, gecikme kizdirir
	var o := gecen / maxf(plan_sn(), 1.0)
	memnun = memnun_carpani() + clampf((1.0 - o) * 0.5, -0.3, 0.15)
	var ek := kisi * float(_d["ucret"]) * (memnun_carpani() - 1.0)
	if absf(ek) >= 1.0:
		kazanc += sim._isle("yolcu" if ek > 0.0 else "ceza", roundf(ek * sim.gelir_carpani()))
	sim.itibar_degis(float(_d["itibar"]) if memnun >= float(_d["itibar_esik"]) else -float(_d["itibar"]))
	toplam_gemi += 1
	toplam_kisi += kisi
	sim.olay.emit("yolcu_gemisi", 1)
	if memnun >= float(_d["itibar_esik"]):
		sim.olay.emit("yolcu_mutlu", 1)
	sim.para_geldi.emit(kazanc, _yer())
	sim.bildirim.emit("BILDIRIM_YOLCU_GITTI", [ad, "$" + Tema.sayi(kazanc)], "iyi" if memnun >= 1.0 else "uyari")
	_gec(GIDIYOR, float(_d["ayrilma_sn"]))


func kaydet() -> Dictionary:
	return LimanSim._al(self, SAKLA)


func yukle(d: Dictionary) -> void:
	LimanSim._koy(self, d, SAKLA)
