class_name LimanSim
extends RefCounted
## Liman benzetimi. Hicbir gorsel dugume bagli degildir; ekransiz calisir.

signal olay(ad: String, miktar: float)
signal para_geldi(miktar: float, yer: Vector3)
signal bildirim(anahtar: String, args: Array, tur: String)
signal kepce_bosaldi(rihtim: int, vinc: int)
signal seviye_atladi(sv: int, odul: float)
signal insaat_bitti(id: String)
signal sozlesme_bitti(ozet: Dictionary)
signal satildi(s: Dictionary)          ## bir kamyon mal satildi: yuk, ton, fiyat, kalite, tutar, taban, rihtim
signal gun_bitti(g: Dictionary)

const KUME := 1.0 / 15.0
const KUME_UZAK := 0.25                ## uygulama kapaliyken gecen surenin adimi: sonuc ayni, hesap 4 kat hizli
const SAKLA := ["kutu_gemisi", "zaman", "para", "toplam_ton", "satilan_ton", "gelen_ton", "biten_gemi", "bant_kayma", "bant_artik", "hava", "hava_sure",
	"hava_ilk", "yagmur", "bulut", "ruzgar", "yagmurda_devam", "mudur_acik", "xp", "liman_seviyesi", "defter", "gunler", "toplam_gelir",
	"gelir_dk", "_dk_net", "_dk_t", "_gun", "_gemi_no", "_kamyon_no", "_gemi_bekle", "_son_adlar", "_sozlesme_sira", "_dolu_t", "_sira_t", "bant_dolu_sebep",
	"itibar", "kacan_gemi", "satislar", "satis_gun", "gemi_gun", "_gemi_bekle_k", "_gemi_bekle_s", "_gemi_bekle_d",
	"ek_fiyat", "ozel_gemi", "alinan_islem"]
## Kasa defteri kalemleri.
const GELIR := ["satis", "ihracat", "sivi", "konteyner", "demiryolu", "derin", "yolcu", "prim", "sozlesme", "odul", "cevrimdisi"]
const GIDER := ["demuraj", "kira", "isletme", "olay", "ceza", "yatirim"]

var rng := RandomNumberGenerator.new()
var zaman := 0.0
var para := 0.0
var toplam_ton := 0.0
var satilan_ton := 0.0
var gelen_ton := 0.0
var toplam_gelir := 0.0
var biten_gemi := 0

var gemiler: Array[Gemi] = []
var iskeleler: Array[Iskele] = []
var hatlar: Array[KamyonHatti] = []
var piyasa := Piyasa.new()
var gl := Gelistirme.new()
var sozlesme := Sozlesmeler.new()
var gorev := Gorevler.new()
var konteyner := KonteynerSahasi.new()
var sivi := SiviTerminali.new()
var demiryolu := Demiryolu.new()
var derin := DerinSu.new()
var fabrika := Fabrika.new()
var yolcu := YolcuTerminali.new()
var hikaye := Hikaye.new()
var ihracat := Ihracat.new()
var olaylar := Olaylar.new()
var ekip := Ekip.new()
var hedef := Hedefler.new()

var bant: PackedFloat32Array = []
var bant_islak: PackedFloat32Array = []
var bant_kayma := 0.0
var kutu_gemisi := 0          ## isi biten konteyner gemisi
var bant_artik := 0.0
var bant_ton_sn := 3.0
var bant_calisiyor := false
var bant_dolu_sebep := false            ## uygun silo yok, bant durdu
var silolar: Array[Dictionary] = []     ## 0: kuleye en yakin

var hava := "acik"
var hava_sure := 0.0
var hava_ilk := true
var yagmur := 0.0
var bulut := 0.0
var ruzgar := 1.0
var yagmurda_devam := false

var xp := 0.0
var liman_seviyesi := 1
var mudur_acik := true
var defter := {}                        ## bugunun kalemleri
var gunler: Array = []                  ## bitmis gunler: {gun, kalemler}
var gelir_dk: PackedFloat32Array = []   ## son dakikalarin net geliri (cevrimdisi hesap icin)
var gelir_gecmisi: Array[Vector2] = []  ## (zaman, tutar), ekrandaki hiz gostergesi

var itibar := 60.0
var kacan_gemi := 0
var satislar: Array = []                ## son satislar, yenisi sonda
var satis_gun := {}                     ## yuk -> {ton, tutar}, bugun
var gemi_gun := {}                      ## bugun: zamaninda, gec, kacan
var ek_fiyat := {}                      ## yuk -> [carpan, kalan sure]: firsat ya da ekip hatasi
var ozel_gemi := false                  ## haftanin gemisi cagrildi, siradaki gemi odur
var bonus := {"gelir": 0, "xp": 0, "indirim": 0}   ## devredilen limanlardan kalan kalici bonus kademeleri
var alinan_islem: Array = []            ## bu kayda islenmis satin alma numaralari
var uzakta := false                     ## uygulama kapaliyken gecen sure isleniyor: demirdeki gemi sabirsizlanmaz

var _dk_net := 0.0
var _dk_t := 0.0
var _gun := 0
var _gemi_no := 0
var _kamyon_no := 0
var _gemi_bekle := 0.0
var _gemi_bekle_k := 0.0
var _gemi_bekle_s := 0.0
var _gemi_bekle_d := 0.0
var _sozlesme_sira := 0
var _bant_giris_z := 0.0
var _hucre_rihtim := 0
var _son_adlar := []           ## son gelen gemilerin adlari; hemen tekrarlanmaz
var _dolu_t := 0.0
var _sira_t := 0.0          ## bekleme parasi haberinin arasi
var _d: Dictionary
var _e: Dictionary
var _h: Dictionary
var _g: Dictionary
var _hv: Dictionary
var _y: Dictionary
var _sv: Dictionary
var _p: Dictionary


func _init(veri: Object, tohum := 0) -> void:
	_d = veri.denge
	_e = veri.ekipman
	_h = veri.harita
	_g = veri.gemiler
	_hv = veri.hava
	_y = veri.yukler
	_sv = veri.seviyeler
	_p = veri.piyasa
	if tohum == 0:
		rng.randomize()
	else:
		rng.seed = tohum
	para = _d["baslangic_parasi"]
	itibar = _d["itibar"]["ilk"]
	_gemi_bekle = _d["ilk_gemi_gecikme_sn"]
	for i in 2:
		var isk := Iskele.new()
		isk.kur(i, _h["rihtimlar"][i], _e["vinc" if i == 0 else "vinc2"], _e["bunker" if i == 0 else "bunker2"]["kapasite"], _h["ambar_z"],
			_h["vinc"]["z_baslangic"] if i == 0 else _h["vinc2"]["z"])
		isk.acik = i == 0
		iskeleler.append(isk)
		var hat := KamyonHatti.new()
		hat.kur(i, _h["kamyon_yolu" if i == 0 else "kamyon_yolu_2"], _e["kamyon"])
		hatlar.append(hat)
	var th := KamyonHatti.new()
	th.kur(2, _h["kamyon_yolu_3"], _e["kamyon"])
	hatlar.append(th)
	for h in hatlar:
		h.rng = rng
	var dy: Dictionary = _h["demiryolu"]
	for q in dy["gecit"]:
		hatlar[int(q["hat"])].gecit_kur(q["x"], q["yari"], dy["z"][0], dy["z"][1])
	var b: Dictionary = _h["bant"]
	var rb: float = absf(b["rihtim"]["z1"] - b["rihtim"]["z0"])
	var eb: float = Vector2(b["egik"]["x1"] - b["egik"]["x0"], b["egik"]["y1"] - b["egik"]["y0"]).length()
	var hb: float = _e["bant"]["hucre_boy"]
	_hucre_rihtim = int(rb / hb)
	bant.resize(int((rb + eb + _e["bant"]["asansor_boy"]) / hb))
	bant.fill(0.0)
	bant_islak.resize(bant.size())
	bant_islak.fill(0.0)
	hava = _hv["ilk"]
	hava_sure = _hv["ilk_sure"]
	var mallar := {}
	for id in _y:
		if not _y[id].get("kutu", false):
			mallar[id] = _y[id]
	piyasa.kur(_p, mallar, _d["gun_suresi_sn"])
	konteyner.kur(veri.konteyner, _h["konteyner"])
	sivi.kur(veri.sivi, _h["sivi"], _y)
	demiryolu.kur(veri.demiryolu, dy)
	derin.kur(veri.derin, _h["derin"], _h["rihtimlar"][4], _y)
	fabrika.kur(veri.fabrika)
	yolcu.kur(veri.yolcu, _h["yolcu"])
	ihracat.kur(veri.ihracat, _h)
	olaylar.kur(veri.olaylar)
	ekip.kur(veri.ekip)
	hedef.kur(veri.hedefler)
	hikaye.kur(veri.hikaye, veri.liman)
	gl.kur(veri.gelistirmeler)
	sozlesme.kur(veri.sozlesmeler)
	gorev.liste = veri.gorevler
	olay.connect(gorev.olay)
	gorev.tamamlandi.connect(_gorev_odul)
	_uygula()
	var stok: Dictionary = _d["baslangic_stok"]
	silolar[0] = {"yuk": stok["yuk"], "ton": float(stok["ton"]), "kalite": 1.0}
	gelen_ton += float(stok["ton"])


## Gelistirme seviyelerini ekipmana yansitir.
func _uygula() -> void:
	for i in 2:
		var v := "vinc1" if i == 0 else "vinc2"
		if i == 0 and gl.deger("vinc1b", "acik") > 0.0:
			iskeleler[0].ikinci_vinc()
		for w in iskeleler[i].vincler:
			w.kapasite = gl.deger(v, "kepce")
		iskeleler[i].cevrim_sn = gl.deger(v, "cevrim")
		hatlar[i].azami = int(gl.deger("kamyon1" if i == 0 else "kamyon2", "azami"))
	hatlar[0].agiz = int(gl.deger("dolum", "agiz"))
	bant_ton_sn = gl.deger("bant", "ton_sn") * gl.deger("vinc1b", "bant_c")
	iskeleler[1].acik = gl.deger("rihtim2", "acik") > 0.0
	while silolar.size() < int(gl.deger("silo", "adet")):
		silolar.append({"yuk": "", "ton": 0.0, "kalite": 1.0})
	ihracat.uygula(gl)
	konteyner.uygula(gl)
	sivi.uygula(gl)
	demiryolu.uygula(gl)
	derin.uygula(gl)
	fabrika.uygula(gl)
	yolcu.uygula(gl)
	hatlar[2].azami = int(gl.deger("kamyon3", "azami"))
	hatlar[2].agiz = int(gl.deger("kamyon3", "kol"))


# ------------------------------------------------------------------ genel
func ilerlet(dt: float) -> void:
	while dt > 0.0:
		var a := minf(dt, KUME_UZAK if uzakta else KUME)
		_adim(a)
		dt -= a


func _adim(dt: float) -> void:
	zaman += dt
	_hava(dt)
	_insaatlar(dt)
	piyasa.ilerlet(dt, rng)
	sozlesme.ilerlet(dt, self)
	for id in ek_fiyat.keys():
		ek_fiyat[id][1] -= dt
		if ek_fiyat[id][1] <= 0.0:
			ek_fiyat.erase(id)
	olaylar.ilerlet(dt, self)
	_gemiler(dt)
	for isk in iskeleler:
		var vt := olaylar.vinc_dt(isk.no, dt)
		if isk.acik and vt > 0.0:
			for v in isk.vincler:
				_vinc(isk, v, vt)
	_bant(dt)
	_huni2(dt)
	_kamyonlar(dt)
	ihracat.ilerlet(dt, olaylar.vinc_dt(Ihracat.RIHTIM, dt), self)
	konteyner.ilerlet(olaylar.vinc_dt(2, dt), self)
	sivi.ilerlet(dt, self)
	derin.ilerlet(olaylar.vinc_dt(4, dt), dt, self)
	demiryolu.ilerlet(dt, self)
	fabrika.ilerlet(dt, self)
	yolcu.ilerlet(dt, self)
	ekip.ilerlet(dt, self)
	hedef.ilerlet(dt, self)
	hikaye.ilerlet(dt, self)
	_kasa(dt)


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


func taban_fiyat(id: String) -> float:
	return float(_y[id]["gelir_ton"]) * gelir_carpani()


## Devirlerden kalan kalici gelir bonusu.
func gelir_carpani() -> float:
	return 1.0 + bonus["gelir"] * float(hedef._d["devir"]["secim"]["gelir"]["c"])


## Devirlerden kalan kalici bonuslari uygular; yeni limanda baslangic parasi da artar.
func bonus_ayarla(b: Dictionary, yeni_oyun := false) -> void:
	for k in bonus:
		bonus[k] = int(b.get(k, 0))
	var dv: Dictionary = hedef._d["devir"]
	gl.indirim = minf(bonus["indirim"] * float(dv["secim"]["indirim"]["c"]), float(dv["indirim_azami"]))
	if yeni_oyun:
		para += float(dv["para"]) * int(b.get("devir", 0))


## Bu liman devredilirse kazanilacak bonus kademesi; 0: henuz devredilemez.
func devir_puani() -> int:
	var dv: Dictionary = hedef._d["devir"]
	return 1 + (liman_seviyesi - int(dv["sv"])) / int(dv["puan_ara"]) if liman_seviyesi >= int(dv["sv"]) and derin.acik else 0


## O anki piyasa fiyati ($/t).
func fiyat(id: String) -> float:
	return taban_fiyat(id) * float(piyasa.carpan.get(id, 1.0)) * (float(ek_fiyat[id][0]) if ek_fiyat.has(id) else 1.0)


func islak_carpani() -> float:
	return 1.0 - gl.deger("ortu", "islak") / 100.0


func seviye_verisi(ad: String) -> float:
	var a: Array = _sv[ad]
	return a[clampi(liman_seviyesi, 1, a.size()) - 1]


func ortalama_ton() -> float:
	return seviye_verisi("gemi_ton") * (1.0 + gl.deger("acente", "tonaj") / 100.0) * itibar_carpani()


func ortalama_sivi() -> float:
	return minf(seviye_verisi("sivi_ton") * (1.0 + gl.deger("acente", "tonaj") / 200.0) * itibar_carpani(), sivi.kapasite() * 0.6)


## Tankerin serbest suresi: beklenen pompa hizi, eldeki pompadan cok kopmaz.
func sivi_serbest(ton: float, yuk: String, tip: String) -> float:
	return sozlesme.serbest_sure(ton, minf(seviye_verisi("sivi_sn") * float(sivi._d["akis"][yuk]), sivi.hiz(yuk) * 1.3), tip) + 25.0


func sivi_mi(id: String) -> bool:
	return _y[id].get("sivi", false)


func derin_mi(id: String) -> bool:
	return _y[id].get("derin", false)


## Gemiyle gelmeyen, limanda uretilen mal (yem).
func uretim_mi(id: String) -> bool:
	return _y[id].get("uretim", false)


## Itibarin gemi yukune ve ikramiyeye etkisi.
func itibar_carpani() -> float:
	var c: Array = _d["itibar"]["carpan"]
	return lerpf(c[0], c[1], itibar / 100.0)


## Itibar kazanmak yukseldikce zorlasir; dibe yaklastikca kayip yavaslar.
func itibar_degis(x: float) -> void:
	if x > 0.0:
		x *= minf(pow((100.0 - itibar) / 50.0, float(_d["itibar"]["zorluk"])), 1.0)
	else:
		x *= clampf(itibar / 50.0, 0.3, 1.0)
	itibar = clampf(itibar + x, 0.0, 100.0)


func _itibar_ekle(neden: String) -> void:
	itibar_degis(float(_d["itibar"][neden]))


func _gemi_say(tur: String) -> void:
	gemi_gun[tur] = int(gemi_gun.get(tur, 0)) + 1
	_itibar_ekle(tur)


func norm_hizi() -> float:
	return seviye_verisi("norm")


func acik_yukler() -> Array:
	return _y.keys().filter(func(id: String) -> bool: return int(_y[id]["sv"]) <= liman_seviyesi and not _y[id].get("kutu", false) and not sivi_mi(id) and not derin_mi(id) and not uretim_mi(id))


func rastgele_yuk() -> String:
	var ay := {}
	for id in acik_yukler():
		ay[id] = _y[id]["agirlik"]
	return _agirlikli(ay)


# ------------------------------------------------------------------ kasa
## Kasaya islem yazar; gider kasadakinden cok olamaz. Yazilan tutari dondurur.
func _isle(kalem: String, tutar: float) -> float:
	if tutar < 0.0:
		tutar = -minf(-tutar, para)
	para += tutar
	defter[kalem] = float(defter.get(kalem, 0.0)) + tutar
	if kalem in GELIR:
		toplam_gelir += tutar
	if not kalem in ["yatirim", "odul", "cevrimdisi", "destek"]:
		_dk_net += tutar
	return tutar


func _kasa(dt: float) -> void:
	var gun: float = _d["gun_suresi_sn"]
	var gi: Dictionary = _d["gider"]
	_isle("isletme", -(float(gi["gun"]) + float(gi["gelistirme_gun"]) * gl.toplam() + ekip.maas(self)) * dt / gun)
	_isle("kira", -(silo_toplam() + sivi.ton() + fabrika.stok) * float(_p["kira_ton_gun"]) * dt / gun)
	_isle("kira", -derin.ton() * float(_p["kira_ton_gun"]) * 0.5 * dt / gun)
	_dk_t += dt
	if _dk_t >= 60.0:
		gelir_dk.append(_dk_net)
		while gelir_dk.size() > int(_d["cevrimdisi"]["pencere_dk"]):
			gelir_dk.remove_at(0)
		_dk_t = 0.0
		_dk_net = 0.0
	if gecen_gun() != _gun:
		gunler.append({"gun": _gun, "kalem": defter, "satis": satis_gun, "gemi": gemi_gun, "itibar": itibar})
		while gunler.size() > 14:
			gunler.pop_front()
		var net := 0.0
		for k in defter:
			net += defter[k]
		bildirim.emit("BILDIRIM_GUN_BITTI", ["$%s" % Tema.sayi(net) if net >= 0.0 else "-$%s" % Tema.sayi(-net)], "iyi" if net >= 0.0 else "bilgi")
		gun_bitti.emit(gunler[-1])
		defter = {}
		satis_gun = {}
		gemi_gun = {}
		_gun = gecen_gun()


## Cevrimdisi hesapta kullanilan dakikalik ortalama net gelir.
func ortalama_dk() -> float:
	var ilk: float = _d["cevrimdisi"]["ilk_dk_gelir"]
	if gelir_dk.size() < 3:
		return ilk
	var t := 0.0
	for x in gelir_dk:
		t += x
	return maxf(t / gelir_dk.size(), ilk * 0.5)


func cevrimdisi_saatlik() -> float:
	return ortalama_dk() * 60.0 * gl.deger("mudur", "cevrimdisi") / 100.0


## Uygulama kapaliyken gecen sure icin gelir ekler. {"sn", "tutar"} dondurur; kisa surelerde bos.
func cevrimdisi(sn: float) -> Dictionary:
	var c: Dictionary = _d["cevrimdisi"]
	if sn < float(c["asgari_dk"]) * 60.0:
		return {}
	sn = minf(sn, float(c["azami_saat"]) * 3600.0)
	var t := roundf(cevrimdisi_saatlik() * sn / 3600.0)
	_isle("cevrimdisi", t)
	return {"sn": sn, "tutar": t}


## Uygulama kapali ya da arka plandayken gecen sure: once liman birebir ilerler, kalani cevrimdisi gelir ve insaat olarak islenir.
func uzakta_ilerle(sn: float) -> Dictionary:
	if sn <= 0.0:
		return {}
	var u := uzakta_basla(sn)
	while not uzakta_adim(u, 1000.0):
		pass
	return uzakta_bitir(u)


## Uzun hesap telefonu dondurmasin: ayni is parca parca yapilir (basla, bitene kadar adim, bitir).
func uzakta_basla(sn: float) -> Dictionary:
	var bas := minf(sn, float(_d["uzakta"]["sn"]))
	return {"sn": sn, "bas": bas, "kalan": bas, "gemi": biten_gemi, "para": para, "ton": satilan_ton}


func uzakta_uzat(u: Dictionary, sn: float) -> void:
	u["sn"] += sn
	var bas := minf(u["sn"], float(_d["uzakta"]["sn"]))
	u["kalan"] += bas - u["bas"]
	u["bas"] = bas


## En cok ms kadar calisir; bitince true.
func uzakta_adim(u: Dictionary, ms: float) -> bool:
	var t := Time.get_ticks_usec()
	uzakta = true
	while u["kalan"] > 0.0 and Time.get_ticks_usec() - t < ms * 1000.0:
		var a := minf(u["kalan"], KUME_UZAK)
		_adim(a)
		u["kalan"] = u["kalan"] - a if u["kalan"] > a else 0.0
	uzakta = false
	return u["kalan"] <= 0.0


func uzakta_bitir(u: Dictionary) -> Dictionary:
	var ek: float = u["sn"] - u["bas"]
	for id in gl.insaat:
		gl.insaat[id]["t"] += ek
	_insaatlar(0.0)
	ekip.egitim_ilerlet(ek, self)
	var r := cevrimdisi(ek)
	if not r.is_empty():
		r["sn"] = minf(u["sn"], float(_d["cevrimdisi"]["azami_saat"]) * 3600.0)
		r["tutar"] = maxf(r["tutar"], para - u["para"])      # canli gecen surenin kazanci da dahil
		r["gemi"] = biten_gemi - u["gemi"]
		r["ton"] = satilan_ton - u["ton"]
	return r


# ------------------------------------------------------------------ seviye ve gelistirme
func sonraki_xp() -> float:
	var a: Array = _sv["xp"]
	return a[liman_seviyesi] if liman_seviyesi < a.size() else INF


func xp_orani() -> float:
	var a: Array = _sv["xp"]
	if liman_seviyesi >= a.size():
		return 1.0
	return clampf((xp - a[liman_seviyesi - 1]) / maxf(a[liman_seviyesi] - a[liman_seviyesi - 1], 1.0), 0.0, 1.0)


func xp_ekle(m: float) -> void:
	xp += m * (1.0 + bonus["xp"] * float(hedef._d["devir"]["secim"]["xp"]["c"]))
	while xp >= sonraki_xp():
		liman_seviyesi += 1
		var o := seviye_verisi("odul")
		_isle("odul", o)
		seviye_atladi.emit(liman_seviyesi, o)
		olay.emit("seviye", 1)


## "": alinabilir; "bitti", "insaat", "gerek", "seviye", "para": alinamama nedeni.
func gelistirme_durumu(id: String) -> String:
	var s := gl.sonraki(id)
	if gl.insaat.has(id):
		return "insaat"
	if s.is_empty():
		return "bitti"
	if not gl.gerek_tamam(id):
		return "gerek"
	if int(s["sv"]) > liman_seviyesi:
		return "seviye"
	return "" if para >= s["maliyet"] else "para"


func gelistir(id: String) -> bool:
	if gelistirme_durumu(id) != "":
		return false
	var s := gl.sonraki(id)
	_isle("yatirim", -float(s["maliyet"]))
	gl.insaat[id] = {"t": 0.0, "sure": maxf(float(s["sure"]), float(_d["calisma_en_az_sn"]))}
	olay.emit("gelistirme", 1)
	olay.emit("gelistirme_" + id, 1)
	return true


func _insaatlar(dt: float) -> void:
	for id in gl.insaat.keys():
		gl.insaat[id]["t"] += dt
		if gl.insaat[id]["t"] >= gl.insaat[id]["sure"]:
			_insaat_bitir(id)


func _insaat_bitir(id: String) -> void:
	gl.insaat.erase(id)
	gl.seviye[id] += 1
	_uygula()
	insaat_bitti.emit(id)
	olay.emit("bitti_" + id, 1)


## Magazadan ya da odullu reklamdan gelen para; kazanc ortalamasina karismaz.
func destek_ekle(tutar: float, islem := "") -> void:
	_isle("destek", tutar)
	if islem != "":
		alinan_islem.append(islem)
		alinan_islem = alinan_islem.slice(-100)


## Suren insaat ve egitimleri hemen bitirir.
func isleri_bitir() -> void:
	for id in gl.insaat:
		gl.insaat[id]["t"] = gl.insaat[id]["sure"]
	_insaatlar(0.0)
	ekip.egitim_ilerlet(1.0e9, self)


func _gorev_odul(g: Dictionary) -> void:
	var o := float(g.get("odul", 0.0))
	if o > 0.0:
		_isle("odul", o)
	xp_ekle(float(g.get("xp", 0.0)))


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
func rihtimdaki_gemi(n: int) -> Gemi:
	for g in gemiler:
		if g.rihtim == n and g.durum >= Gemi.Durum.YANASMA and g.durum <= Gemi.Durum.KAPAMA:
			return g
	return null


## Demirdeki gemi; once rihtimi secilmemis olan.
func bekleyen_gemi() -> Gemi:
	var ilk: Gemi = null
	for g in gemiler:
		if g.durum == Gemi.Durum.DEMIR:
			if g.rihtim < 0:
				return g
			if ilk == null:
				ilk = g
	return ilk


func rihtim_acik(n: int) -> bool:
	match n:
		2:
			return konteyner.acik
		3:
			return sivi.acik
		4:
			return derin.acik
		Ihracat.RIHTIM:
			return ihracat.acik
	return iskeleler[n].acik


## Gemi bu rihtima yanasabilir mi? Konteyner gemisi yalniz 3., tanker yalniz 4., dev gemi yalniz 5. rihtima, bos gelen ihracat gemisi 6. rihtima, dokme gemiler ilk ikisine.
func rihtim_uygun(g: Gemi, n: int) -> bool:
	return rihtim_acik(n) and g.yukle == (n == Ihracat.RIHTIM) and g.konteyner() == (n == 2) and g.sivi() == (n == 3) and g.dev() == (n == 4)


func bolge_acik(id: String) -> bool:
	return id == "dokme" or (id == "ihracat" and ihracat.acik) or (id == "rihtim2" and iskeleler[1].acik) or (id == "konteyner" and konteyner.acik) or (id == "sivi" and sivi.acik) or (id == "demiryolu" and demiryolu.acik) or (id == "derin_su" and derin.acik) or (id == "kuzey" and fabrika.acik) or (id == "yolcu" and yolcu.acik)


func rihtim_bos(n: int) -> bool:
	if not rihtim_acik(n):
		return false
	for g in gemiler:
		if g.rihtim != n or g.durum < Gemi.Durum.YANASMA:
			continue
		if g.durum != Gemi.Durum.AYRILMA or g.ilerleme() < _d["ayrilirken_rihtim_bosalir_oran"]:
			return false
	return true


## Havuzda ayni anda tek gemi manevra yapar (iki romorkor var). Tanker iskelesi havuzun disindadir, kendi romorkoru vardir.
func manevra_bos(haric: Gemi) -> bool:
	for g in gemiler:
		if g == haric or g.sivi() != haric.sivi():
			continue
		if g.durum == Gemi.Durum.YANASMA or (g.durum == Gemi.Durum.AYRILMA and g.ilerleme() < _d["manevra_bosalir_oran"]):
			return false
	return true


## Demirdeki gemiye rihtim verir. Rihtim doluysa gemi siraya girer, bosalinca kendisi yanasir.
func rihtim_ver(g: Gemi, n := 0) -> bool:
	if g == null or g.durum != Gemi.Durum.DEMIR or not rihtim_uygun(g, n) or g.rihtim == n:
		return false
	g.rihtim = n
	olay.emit("rihtim_verildi", 1)
	olay.emit("rihtim_verildi_%d" % (n + 1), 1)
	if rihtim_bos(n):
		bildirim.emit("BILDIRIM_YANASIYOR", [g.ad, n + 1], "bilgi")
	else:
		bildirim.emit("BILDIRIM_SIRAYA", [g.ad, n + 1], "bilgi")
	return true


## Son 16 gemide kullanilmamis bir ad.
func _ad_sec(l: Array) -> String:
	var ad: String = l[rng.randi() % l.size()]
	while _son_adlar.has(ad):
		ad = l[rng.randi() % l.size()]
	_son_adlar.append(ad)
	if _son_adlar.size() > 16:
		_son_adlar.pop_front()
	return ad


func gemi_uret(kutulu := false) -> Gemi:
	if kutulu:
		return _konteyner_uret()
	var g := Gemi.new()
	_gemi_no += 1
	g.no = _gemi_no
	var ton := ortalama_ton() * rng.randf_range(1.0 - _d["gemi_ton_sapma"], 1.0 + _d["gemi_ton_sapma"])
	var tip := "spot"
	var a := sozlesme.aktif
	if _gemi_no == 1:
		g.ad = _g["adlar"][0]
		g.yuk = "misir"
		ton = _d["ilk_gemi_ton"]
	else:
		g.ad = _ad_sec(_g["adlar"])
		g.yuk = rastgele_yuk()
	if ozel_gemi and not derin.acik and _gemi_no > 1:
		ozel_gemi = false
		g.ozel = true
		ton = ortalama_ton() * float(hedef._d["haftalik"]["ton_c"])
	elif not a.is_empty() and a["yuk"] != "konteyner" and not sivi_mi(a["yuk"]) and int(a["gonderilen"]) < int(a["gemi"]):
		a["gonderilen"] += 1
		g.sozlesme = true
		g.yuk = a["yuk"]
		ton = a["ton"]
		tip = a["tip"]
	ton = roundf(ton / 10.0) * 10.0
	_ambar_bol(g, ton)
	g.deger = ton * taban_fiyat(g.yuk)
	g.serbest = a["serbest"] if g.sozlesme else sozlesme.serbest_sure(ton, norm_hizi(), tip) * (float(hedef._d["haftalik"]["sure_c"]) if g.ozel else 1.0)
	g.prim_c = sozlesme.tur(tip)["prim"]
	g.ceza_c = sozlesme.tur(tip)["ceza"]
	gelen_ton += g.toplam()
	g.gec(Gemi.Durum.GIRIS, _d["gemi_sureleri"]["giris"])
	if _gemi_no == 1:
		g.t = g.sure * float(_d["ilk_gemi_yol_orani"])
	gemiler.append(g)
	return g


## Siparisi almaya gelen bos dokme gemi.
func _ihracat_gemisi() -> Gemi:
	var s := ihracat.siparis
	var g := Gemi.new()
	_gemi_no += 1
	g.no = _gemi_no
	g.ad = _ad_sec(_g["adlar"])
	g.yuk = s["yuk"]
	g.yukle = true
	g.fiyat = s["fiyat"]
	_ambar_bol(g, s["ton"], false)
	g.deger = s["ton"] * s["fiyat"]
	g.serbest = sozlesme.serbest_sure(s["ton"], minf(norm_hizi(), ihracat.ton_sn), "spot") + 70.0
	g.prim_c = sozlesme.tur("spot")["prim"]
	g.ceza_c = sozlesme.tur("spot")["ceza"]
	g.gec(Gemi.Durum.GIRIS, _d["gemi_sureleri"]["giris"])
	gemiler.append(g)
	ihracat.gemi_bilgisi(g)
	return g


## Yuku tonaja gore bir, iki ya da uc ambara dagitir ve uygun boyda gemi secer.
func _ambar_bol(g: Gemi, ton: float, dolu := true) -> void:
	var sinir: Array = _d["ambar_ton"]
	var pay: Array = [0.0, 1.0, 0.0] if ton < float(sinir[0]) else ([0.5, 0.0, 0.5] if ton < float(sinir[1]) else _d["ambar_payi"])
	for i in 3:
		g.ambar_ilk[i] = ton * pay[i]
		g.ambar[i] = g.ambar_ilk[i] if dolu else 0.0
	g.model = _g["modeller"][(g.no - 1) % _g["modeller"].size()].replace("dokme", ["koster", "orta", "dokme"][g.ambar_say() - 1])


## Konteyner gemisi: ithal kutularla gelir, sahadaki ihrac kutularini alip gider.
func _konteyner_uret() -> Gemi:
	var g := Gemi.new()
	_gemi_no += 1
	g.no = _gemi_no
	g.model = _g["konteyner_modeller"][_gemi_no % _g["konteyner_modeller"].size()]
	g.yuk = "konteyner"
	g.ad = _ad_sec(_g["konteyner_adlar"])
	var n := ortalama_kutu() * rng.randf_range(1.0 - _d["gemi_ton_sapma"], 1.0 + _d["gemi_ton_sapma"])
	var tip := "spot"
	var a := sozlesme.aktif
	if not a.is_empty() and a["yuk"] == "konteyner" and int(a["gonderilen"]) < int(a["gemi"]):
		a["gonderilen"] += 1
		g.sozlesme = true
		n = a["ton"]
		tip = a["tip"]
	konteyner.gemi_yukle(g, int(roundf(n)), konteyner.ihrac_hedefi(self), self)
	g.deger = g.toplam() * taban_fiyat("konteyner")
	g.serbest = a["serbest"] if g.sozlesme else kutu_serbest(g.toplam(), tip)
	g.prim_c = sozlesme.tur(tip)["prim"]
	g.ceza_c = sozlesme.tur(tip)["ceza"]
	g.gec(Gemi.Durum.GIRIS, _d["gemi_sureleri"]["giris"])
	gemiler.append(g)
	return g


func _tanker_uret(q: Dictionary) -> Gemi:
	var g := Gemi.new()
	_gemi_no += 1
	g.no = _gemi_no
	g.tur = "sivi"
	g.yuk = q["yuk"]
	g.model = _g["sivi_modeller"][_gemi_no % _g["sivi_modeller"].size()]
	g.ad = _ad_sec(_g["sivi_adlar"])
	var ton := roundf(float(q["ton"]) / 10.0) * 10.0
	var tip := "spot"
	if q["sozlesme"]:
		sozlesme.aktif["gonderilen"] += 1
		g.sozlesme = true
		tip = sozlesme.aktif["tip"]
	for i in 3:
		g.ambar[i] = ton * _d["ambar_payi"][i]
		g.ambar_ilk[i] = g.ambar[i]
	g.deger = ton * taban_fiyat(g.yuk)
	g.serbest = sozlesme.aktif["serbest"] if g.sozlesme else sivi_serbest(ton, g.yuk, tip)
	g.prim_c = sozlesme.tur(tip)["prim"]
	g.ceza_c = sozlesme.tur(tip)["ceza"]
	gelen_ton += g.toplam()
	g.gec(Gemi.Durum.GIRIS, _d["gemi_sureleri"]["giris"])
	gemiler.append(g)
	return g


## Derin su rihtiminin dev gemisi.
func _dev_uret(q: Dictionary) -> Gemi:
	var g := Gemi.new()
	_gemi_no += 1
	g.no = _gemi_no
	g.tur = "dev"
	g.yuk = q["yuk"]
	g.model = _g["dev_modeller"][_gemi_no % _g["dev_modeller"].size()]
	g.ad = _ad_sec(_g["dev_adlar"])
	g.ozel = ozel_gemi
	ozel_gemi = false
	var ton := roundf(float(q["ton"]) / 10.0) * 10.0
	for i in 3:
		g.ambar[i] = ton * _d["ambar_payi"][i]
		g.ambar_ilk[i] = g.ambar[i]
	g.deger = ton * taban_fiyat(g.yuk)
	g.serbest = sozlesme.serbest_sure(ton, derin.hiz() * 0.8, "spot")
	g.prim_c = sozlesme.tur("spot")["prim"]
	g.ceza_c = sozlesme.tur("spot")["ceza"]
	gelen_ton += g.toplam()
	g.gec(Gemi.Durum.GIRIS, float(_d["gemi_sureleri"]["giris"]) * float(derin._d["giris_c"]))
	gemiler.append(g)
	return g


## Saha kuculdukce gemiler de kucuk gelir; yoksa sahaya sigmayan gemi hic cagrilamaz.
func ortalama_kutu() -> float:
	return minf(seviye_verisi("kutu") * itibar_carpani(), konteyner.kuru.size() * 3 * konteyner.kat * 0.6)


## Terminali gec kuran oyuncu da ilk gemilerini yetistirebilsin: sure, eldeki makinelerin hizindan cok kopmaz.
func kutu_serbest(hareket: float, tip: String) -> float:
	return sozlesme.serbest_sure(hareket, 1.0 / maxf(seviye_verisi("kutu_sn"), konteyner.hareket_sn() * 0.75), tip)


## Bitirme primi (+) ya da demuraj (-). Is surerken o anki duruma gore tahmindir.
func prim_hesabi(g: Gemi, ek_sure := 0.0) -> float:
	var s: Dictionary = sozlesme._s
	var o := (g.gecen + ek_sure) / maxf(g.serbest, 1.0)
	if o <= 1.0:
		return roundf(g.deger * s["prim_orani"] * g.prim_c * (1.0 - o))
	return -roundf(g.deger * s["ceza_orani"] * g.ceza_c * minf(o - 1.0, s["ceza_azami"]))


func _gemiler(dt: float) -> void:
	var bekleyen := 0
	var bekleyen_k := 0
	var bekleyen_s := 0
	var dev_var := gemiler.any(func(q: Gemi) -> bool: return q.dev())
	var dev_manevra := gemiler.any(func(q: Gemi) -> bool: return q.dev() and (q.durum == Gemi.Durum.YANASMA or (q.durum == Gemi.Durum.AYRILMA and q.ilerleme() < 0.4 and not q.kacti)))
	var agiz_dolu := false      # liman agzinda ayni anda tek gemi olur
	for g in gemiler:
		if g.durum <= Gemi.Durum.DEMIR and not g.yukle:
			if g.konteyner():
				bekleyen_k += 1
			elif g.sivi():
				bekleyen_s += 1
			elif not g.dev():
				bekleyen += 1
		if g.sivi():
			if g.kacti:
				bekleyen_s += 1
			continue
		if g.dev():
			continue
		if (g.durum == Gemi.Durum.GIRIS and g.ilerleme() < 0.5 and not g.konteyner()) or (g.durum == Gemi.Durum.AYRILMA and g.ilerleme() > 0.57):
			agiz_dolu = true
	if ihracat.gemi_hazir() and not agiz_dolu:
		# mal hazir: bos gemi siradaki ithal gemisinin onune gecer
		var g := _ihracat_gemisi()
		agiz_dolu = true
		bildirim.emit("BILDIRIM_IHRACAT_GEMI", [g.ad, "@" + _y[g.yuk]["ad"]], "bilgi")
	if bekleyen < _gemi_ihtiyaci() and not agiz_dolu:
		_gemi_bekle -= dt
		if _gemi_bekle <= 0.0:
			var g := gemi_uret()
			_gemi_bekle = _d["gemi_araligi_sn"] * lerpf(_d["itibar"]["seyrek_c"], 1.0, clampf(itibar / 50.0, 0.0, 1.0))
			bildirim.emit("BILDIRIM_GEMI_GELIYOR", [g.ad, "@" + _y[g.yuk]["ad"]], "bilgi")
	# konteyner gemileri ayri demir yerine gelir, dokme siranin arkasinda beklemez
	if konteyner.acik and bekleyen_k == 0 and not gemiler.any(func(q: Gemi) -> bool: return q.konteyner() and q.kacti) and konteyner.yer_var(ortalama_kutu()):
		var r := rihtimdaki_gemi(2)
		if r == null or r.durum == Gemi.Durum.KAPAMA or (r.durum == Gemi.Durum.CALISMA and kalan_sure(r) < _d["gemi_cagirma_sn"]):
			_gemi_bekle_k -= dt
			if _gemi_bekle_k <= 0.0:
				var g := gemi_uret(true)
				_gemi_bekle_k = float(konteyner._d["gemi_ara_sn"])
				bildirim.emit("BILDIRIM_KGEMI_GELIYOR", [g.ad, g.kutular.size()], "bilgi")
	if sivi.acik and bekleyen_s == 0:
		var r := rihtimdaki_gemi(3)
		if r == null or r.durum == Gemi.Durum.KAPAMA or (r.durum == Gemi.Durum.CALISMA and kalan_sure(r) < _d["gemi_cagirma_sn"]):
			_gemi_bekle_s -= dt
			if _gemi_bekle_s <= 0.0:
				var q := sivi.siradaki_yuk(self)
				_gemi_bekle_s = 6.0
				if not q.is_empty():
					var g := _tanker_uret(q)
					_gemi_bekle_s = float(sivi._d["gemi_ara_sn"])
					bildirim.emit("BILDIRIM_GEMI_GELIYOR", [g.ad, "@" + _y[g.yuk]["ad"]], "bilgi")
	# dev gemi tek basina gelir: biri limandan uzaklasmadan yenisi cagrilmaz
	if derin.acik and not dev_var:
		_gemi_bekle_d -= dt
		if _gemi_bekle_d <= 0.0:
			var q := derin.siradaki_yuk(self)
			_gemi_bekle_d = 8.0
			if not q.is_empty():
				var g := _dev_uret(q)
				_gemi_bekle_d = float(derin._d["gemi_ara_sn"])
				bildirim.emit("BILDIRIM_DEV_GELIYOR", [g.ad, "@" + _y[g.yuk]["ad"]], "bilgi")
	var s: Dictionary = _d["gemi_sureleri"]
	for i in range(gemiler.size() - 1, -1, -1):
		var g := gemiler[i]
		g.t += dt
		if g.durum >= Gemi.Durum.DEMIR and g.durum <= Gemi.Durum.CALISMA and not (uzakta and g.durum == Gemi.Durum.DEMIR) and not olaylar.bagli:
			g.gecen += dt
		match g.durum:
			Gemi.Durum.GIRIS:
				# demir yeri doluysa liman agzinda bekler (yol orani yaklasik 0.3 = harita sira_orani)
				var agizda := g.ilerleme() >= 0.27 and g.ilerleme() <= 0.3
				g.sirada = agizda and (_onunde_var(g) or (dev_manevra and g.dokme()) or (g.dokme() and _kutu_donuyor()) or (g.konteyner() and _cikan_var()))
				if g.sirada:
					g.t -= dt
				if g.t >= g.sure:
					g.gec(Gemi.Durum.DEMIR, 1.0)
					bildirim.emit("BILDIRIM_DEMIRDE", [g.ad], "uyari")
					olay.emit("gemi_demirledi", 1)
			Gemi.Durum.DEMIR:
				if g.rihtim >= 0 and rihtim_bos(g.rihtim) and manevra_bos(g) and not olaylar.firtina and not olaylar.sis and not (g.dev() and _giriste_var()) and not (g.konteyner() and _cikan_var(0.0, 0.95, true)):
					if g.halat_bekler and not uzakta and g.halat_t < float(s["romorkor_azami"]):
						# romorkor daha geminin gececegi suda: cekilmesini bekler
						g.halat_t += dt
						continue
					g.halat_t = 0.0
					g.gec(Gemi.Durum.YANASMA, gl.deger("romorkor", "yanasma") * (float(derin._d["yanasma_c"]) if g.dev() else float(konteyner._d["yanasma_c"]) if g.konteyner() else (float(sivi._d["yanasma_c"]) if g.sivi() else 1.0)) * float(_h.get("manevra_c", [1, 1, 1, 1, 1, 1])[g.rihtim]))
				else:
					_sabir(g, dt)
			Gemi.Durum.YANASMA:
				if g.t >= g.sure:
					g.gec(Gemi.Durum.BAGLAMA, s["baglama"])
			Gemi.Durum.BAGLAMA:
				if g.dokme():
					_kapaklar(g, dt, g.t > g.sure * 0.35 and not _kapak_kapansin(g))
				if g.t >= g.sure:
					if g.konteyner():
						konteyner.gemi_basla(g)
					elif g.sivi():
						sivi.gemi_basla(g, self)
					g.gec(Gemi.Durum.CALISMA, 1.0)
					bildirim.emit("BILDIRIM_KGEMI_BASLADI" if g.konteyner() else ("BILDIRIM_POMPA_BASLADI" if g.sivi() else "BILDIRIM_YUKLEME_BASLADI" if g.yukle else "BILDIRIM_BOSALTMA_BASLADI"), [g.ad], "iyi")
			Gemi.Durum.CALISMA:
				if g.dokme():
					_kapaklar(g, dt, not _kapak_kapansin(g))
				if g.kalan() <= 0.001 and not olaylar.durma.has(g.rihtim) and (g.sivi() or (derin.bosta() if g.dev() else ihracat.kol < 0.6 if g.yukle else konteyner.bosta() if g.konteyner() else iskeleler[g.rihtim].bosta())):
					g.gec(Gemi.Durum.KAPAMA, float(s["kapama"]) + (float(s["romorkor"]) if g.konteyner() or g.yukle else 0.0))
					_gemi_tamam(g)
			Gemi.Durum.KAPAMA:
				if g.dokme():
					_kapaklar(g, dt, false)
				if g.kizgin and refakat_var():
					g.kizgin = false
					g.sure = minf(g.sure, g.t + 6.0)
				elif not g.kizgin and g.konteyner() and g.t >= float(s["kapama"]) and g.t - dt < float(s["kapama"]) and refakat_eksik():
					# refakat romorkoru yok: kilavuz tek tek romorkor arar, kaptan kizar
					g.kizgin = true
					g.sure += float(s["refakat_yok"])
					itibar_degis(float(_d["itibar"]["refakat_yok"]))
					bildirim.emit("BILDIRIM_REFAKAT_YOK", [g.ad], "kotu")
				var kalkar := g.t >= g.sure and manevra_bos(g) and not olaylar.sis and not (g.dokme() and _kutu_giriyor(float(s["ayrilma"]) * 0.5))
				if kalkar and g.halat_bekler and not uzakta and g.halat_t < float(s["romorkor_azami"]):
					# romorkorler yolda: halatlar baglanmadan kalkmaz
					g.halat_t += dt
				elif kalkar:
					g.gec(Gemi.Durum.AYRILMA, s["ayrilma"] * float(_h.get("ayrilma_c", 1.0)) * (float(derin._d["giris_c"]) if g.dev() else 1.0))
			Gemi.Durum.AYRILMA:
				if g.t >= g.sure:
					g.durum = Gemi.Durum.GITTI
					if not g.konteyner() and not g.yukle:
						gelen_ton -= g.kalan()
					gemiler.remove_at(i)


func refakat_var() -> bool:
	return gl.seviye["refakat"] > 0


## Ilk birkac konteyner gemisinden sonra kaptanlar refakat romorkoru ister.
func refakat_eksik() -> bool:
	return not refakat_var() and kutu_gemisi > int(_d["refakat_muaf"])


## Demirde bekleyen gemi sabirsizlanir; sabri bitince yukuyle birlikte gider.
func _sabir(g: Gemi, dt: float) -> void:
	var s: Dictionary = _d["sabir"]
	if uzakta or g.no <= int(s["muaf_gemi"]):
		return
	if g.sabir_ilk <= 0.0:
		g.sabir_ilk = float(s["sn"]) * (float(s["sozlesme_c"]) if g.sozlesme else 1.0)
		g.sabir = g.sabir_ilk
	g.sabir -= dt * (float(s["sira_c"]) if g.rihtim >= 0 else 1.0)
	if g.uyari < s["uyari"].size() and g.sabir_orani() <= float(s["uyari"][g.uyari]):
		g.uyari += 1
		bildirim.emit("BILDIRIM_SABIR_%d" % g.uyari, [g.ad], "uyari")
	if g.sabir <= 0.0 and manevra_bos(g) and not (g.konteyner() and _giriste_var()) and not (g.dokme() and _kutu_giriyor(6.0)):
		g.kacti = true
		g.rihtim = -1
		g.gec(Gemi.Durum.AYRILMA, _d["gemi_sureleri"]["ayrilma"] * float(_h.get("ayrilma_c", 1.0)))
		kacan_gemi += 1
		_gemi_say("kacan")
		if g.yukle:
			ihracat.gemi_kacti(self)
		bildirim.emit("BILDIRIM_KACTI_K" if g.konteyner() else "BILDIRIM_KACTI", [g.ad, "@" + _y[g.yuk]["ad"], g.kalan(), Tema.sayi(-float(_d["itibar"]["kacan"]) / 20.0, 1)], "kotu")
		olay.emit("gemi_kacti", 1)
		if g.ozel:
			hedef.hafta_bitti("kacti", self)
		_sozlesme_say(g, true, 0.0)


## Liman agzini gecip demir yerine yuruyen dokme gemi var mi? Dev gemi o sirada kanala girmez.
func _giriste_var() -> bool:
	return gemiler.any(func(q: Gemi) -> bool: return q.dokme() and not q.sirada and q.durum == Gemi.Durum.GIRIS and q.ilerleme() > 0.2)


## Vazgecen konteyner gemisi liman agzinda enine donerken dokme gemi yanindan gecemez.
func _kutu_donuyor() -> bool:
	return gemiler.any(func(q: Gemi) -> bool: return q.konteyner() and q.kacti and q.ilerleme() < 0.7)


## Liman agzindan cikan dokme gemi: gelen konteyner gemisi aciktaki sirada onu bekler.
func _cikan_var(bas := 0.3, son := 0.92, kutulu := false) -> bool:
	return gemiler.any(func(q: Gemi) -> bool: return (q.dokme() or (kutulu and q.konteyner())) and not q.dev() and q.durum == Gemi.Durum.AYRILMA and q.ilerleme() < son and (q.kacti or q.ilerleme() >= bas))


## Agizdan iceri girmis konteyner gemisi sn saniye sonra hala demir yerine varmamis mi olacak?
func _kutu_giriyor(sn: float) -> bool:
	return gemiler.any(func(q: Gemi) -> bool: return q.konteyner() and q.durum == Gemi.Durum.GIRIS and not q.sirada and q.ilerleme() > 0.3 and q.sure - q.t > sn)


## Demirden ayrilan (kacan) gemi demir yerini bosaltana kadar yenisi yanasmaz.
func _demirden_cikiyor(g: Gemi) -> bool:
	return g.kacti and g.ilerleme() < 0.49


## Bos ya da yakinda bosalacak rihtim sayisi: gemiler rihtim bosalirken gelir, demirde bosuna beklemez.
func _gemi_ihtiyaci() -> int:
	var n := 0
	for isk in iskeleler:
		if not isk.acik:
			continue
		if _rihtim_bosalacak(isk.no):
			n += 1
	return n


func _rihtim_bosalacak(n: int) -> bool:
	var g := rihtimdaki_gemi(n)
	return g == null or g.durum == Gemi.Durum.KAPAMA or (g.durum == Gemi.Durum.CALISMA and kalan_sure(g) < _d["gemi_cagirma_sn"])


func _onunde_var(g: Gemi) -> bool:
	for q in gemiler:
		if q.tur == g.tur and q.no < g.no and (q.durum <= Gemi.Durum.DEMIR or _demirden_cikiyor(q) or _yakin_donuyor(q)):
			return true
	return false


## Ihracat gemisi rihtimina donerken demir yerinin onunu kapatir.
func _yakin_donuyor(q: Gemi) -> bool:
	return q.yukle and q.durum == Gemi.Durum.YANASMA and q.ilerleme() < 0.62


func _gemi_tamam(g: Gemi) -> void:
	biten_gemi += 1
	var gec := g.gecen > g.serbest
	var p := _isle("demuraj" if gec else "prim", prim_hesabi(g))
	var r: Dictionary = _h["rihtimlar"][g.rihtim]
	para_geldi.emit(p, Vector3(r["x"], 14.0, r["z"]))
	bildirim.emit("BILDIRIM_GEMI_GEC" if gec else "BILDIRIM_GEMI_BITTI", [g.ad, "$" + Tema.sayi(absf(p))], "uyari" if gec else "iyi")
	_gemi_say("gec" if gec else "zamaninda")
	olay.emit("gemi_tamamlandi", 1)
	if not gec:
		olay.emit("gemi_zamaninda", 1)
	if g.yukle:
		ihracat.gemi_bitti(g, self)
	elif g.konteyner():
		kutu_gemisi += 1
		olay.emit("konteyner_gemisi", 1)
		if not gec:
			olay.emit("konteyner_zamaninda", 1)
	elif g.sivi():
		olay.emit("tanker_gemisi", 1)
		if not gec:
			olay.emit("tanker_zamaninda", 1)
	elif g.dev():
		derin.toplam_gemi += 1
		olay.emit("dev_gemisi", 1)
	if g.ozel:
		hedef.hafta_bitti("gec" if gec else "zamaninda", self)
	var x: Dictionary = _d["tecrube"]
	xp_ekle(float(x["gemi"]) + (0.0 if gec else float(x["zamaninda"])))
	_sozlesme_say(g, gec, p)


func _sozlesme_say(g: Gemi, gec: bool, p: float) -> void:
	if g.sozlesme and not sozlesme.aktif.is_empty():
		var o := sozlesme.gemi_bitti(gec, p)
		if o >= 0.0:
			_isle("sozlesme", o)
			var a := sozlesme.aktif
			a["odenen"] = o
			sozlesme.aktif = {}
			sozlesme.yenile(self)
			sozlesme_bitti.emit(a)
			olay.emit("sozlesme_bitti", 1)
			bildirim.emit("BILDIRIM_SOZLESME_BITTI", ["$" + Tema.sayi(o)], "iyi")
			xp_ekle(float(_d["tecrube"]["sozlesme"]))
			if int(a["geciken"]) == 0:
				_itibar_ekle("sozlesme")


func sozlesme_imzala(i: int) -> bool:
	if not sozlesme.imzala(i):
		return false
	olay.emit("sozlesme_imzalandi", 1)
	bildirim.emit("BILDIRIM_SOZLESME", [], "iyi")
	return true


func _kapak_kapansin(g: Gemi) -> bool:
	if g.yukle:
		return yagiyor() and not yagmurda_devam and ihracat.kol < 0.6
	return yagiyor() and not yagmurda_devam and iskeleler[g.rihtim].vincler.all(func(v: Vinc) -> bool: return v.faz <= Vinc.Faz.KOPRU or v.faz >= Vinc.Faz.TASIMA)


func _kapaklar(g: Gemi, dt: float, acik: bool) -> void:
	var k: float = dt / _e["kapak_suresi_sn"]
	for i in 3:
		var a := acik and (g.ambar[i] < g.ambar_ilk[i] - 0.001 or ihracat.hedef == i if g.yukle else g.ambar[i] > 0.001 or iskeleler[g.rihtim].vincler.any(func(v: Vinc) -> bool: return v.hedef == i))
		g.kapak[i] = move_toward(g.kapak[i], 1.0 if a else 0.0, k)


# ------------------------------------------------------------------ vinc
func _vinc(isk: Iskele, v: Vinc, dt: float) -> void:
	var g := rihtimdaki_gemi(isk.no)
	if g != null:
		isk.ambar_z = g.ambar_yeri(_h["ambar_z"])
	var calisir := g != null and g.durum == Gemi.Durum.CALISMA and not g.yukle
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
			if isk.hat_yuk != "" and isk.hat_yuk != g.yuk:
				v.faz = Vinc.Faz.BEKLE
				v.neden = "BEKLE_DEPO" if isk.no == 0 and bant_dolu_sebep else "BEKLE_HAT"
				return
			if g.kalan() <= 0.001:
				v.neden = "BEKLE_BITTI"
				v.faz = Vinc.Faz.BEKLE
				return
			if v.hedef < 0 or g.ambar[v.hedef] <= 0.001 or not isk.ulasir(v, v.hedef):
				v.hedef = _ambar_sec(isk, v, g)
			if v.hedef < 0:
				# kalan ambarda diger vinc calisiyor
				v.neden = "BEKLE_DIGER"
				v.faz = Vinc.Faz.BEKLE
				# ortada durup digerinin yolunu kapatmasin, kendi ucuna cekilir
				if isk.kopru_hizi > 0.0:
					var uc := move_toward(v.z, isk.ambar_yeri(0 if v == isk.vinc else 2, v), isk.kopru_hizi * dt)
					if isk.yol_acik(v, uc):
						v.z = uc
				return
			var hz := isk.ambar_yeri(v.hedef, v)
			if isk.kopru_hizi > 0.0 and absf(v.z - hz) > 0.01:
				v.faz = Vinc.Faz.KOPRU
				v.neden = "KOPRU"
				var yz := move_toward(v.z, hz, isk.kopru_hizi * dt)
				if isk.yol_acik(v, yz):
					v.z = yz
				return
			if g.kapak[v.hedef] < 0.98:
				v.neden = "BEKLE_KAPAK"
				v.faz = Vinc.Faz.BEKLE
				return
			v.neden = "CALISIYOR"
			v.gec(Vinc.Faz.INIS, isk.parca("inis"))
		Vinc.Faz.INIS:
			if v.t >= v.sure:
				v.gec(Vinc.Faz.KAPMA, isk.parca("kapma"))
		Vinc.Faz.KAPMA:
			if v.t >= v.sure:
				var m := minf(v.kapasite, g.ambar[v.hedef]) if g != null else 0.0
				if g != null:
					# son avucta kirinti kalmasin
					if g.ambar[v.hedef] - m < v.kapasite * 0.12:
						m = g.ambar[v.hedef]
					g.ambar[v.hedef] = maxf(0.0, g.ambar[v.hedef] - m)
					g.kazanc += m * fiyat(g.yuk) * (islak_carpani() if yagiyor() else 1.0)
				v.kepce = m
				v.gec(Vinc.Faz.KALDIRMA, isk.parca("kaldirma"))
		Vinc.Faz.KALDIRMA:
			if v.t >= v.sure:
				v.gec(Vinc.Faz.TASIMA, isk.parca("tasima"))
		Vinc.Faz.TASIMA:
			if v.t >= v.sure:
				v.gec(Vinc.Faz.BOSALTMA, isk.parca("bosaltma"))
		Vinc.Faz.BOSALTMA:
			if v.kepce > 0.0:
				if isk.bunker + v.kepce > isk.bunker_kap:
					v.t = 0.0
					v.neden = "BEKLE_DEPO" if isk.no == 0 and bant_dolu_sebep else ("BEKLE_BUNKER" if isk.no == 0 else "BEKLE_KAMYON")
				elif v.t >= v.sure * 0.35:
					isk.hat_yuk = g.yuk if g != null else isk.hat_yuk
					isk.bunker += v.kepce
					if yagiyor():
						isk.bunker_islak += v.kepce
					toplam_ton += v.kepce
					v.tasinan += v.kepce
					v.hiz_olcum += v.kepce / 14.0
					_isle("isletme", -v.kepce * float(_d["gider"]["ton_enerji"]))
					olay.emit("ton_bosaltildi", v.kepce)
					xp_ekle(v.kepce * float(_d["tecrube"]["ton"]))
					kepce_bosaldi.emit(isk.no, isk.vincler.find(v))
					v.kepce = 0.0
					v.cevrim += 1
					v.neden = "CALISIYOR"
			elif v.t >= v.sure:
				v.gec(Vinc.Faz.DONUS, isk.parca("donus"))
		Vinc.Faz.DONUS:
			if v.t >= v.sure:
				if g != null and v.hedef >= 0:
					var en := _ambar_sec(isk, v, g)
					if en < 0:
						v.hedef = -1
					elif g.ambar[v.hedef] <= 0.001 or g.ambar[en] - g.ambar[v.hedef] > isk.fark:
						v.hedef = en
				v.faz = Vinc.Faz.BEKLE
				v.neden = "CALISIYOR"


## Gemiyi dengede tutmak icin en dolu ambari secer; esitlikte yakin olani. Vincin alacagi ambar kalmadiysa -1.
func _ambar_sec(isk: Iskele, v: Vinc, g: Gemi) -> int:
	var iyi := -1
	var puan := -INF
	for i in 3:
		if g.ambar[i] <= 0.001 or not isk.ulasir(v, i):
			continue
		var p := g.ambar[i] - absf(isk.ambar_yeri(i, v) - v.z) * (3.0 if isk.kopru_hizi > 0.0 else 0.0)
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


func stok(yuk: String) -> float:
	if uretim_mi(yuk):
		return fabrika.stok
	if derin_mi(yuk):
		return derin.stok(yuk)
	if sivi_mi(yuk):
		return sivi.stok(yuk)
	var t := 0.0
	for s in silolar:
		if s["yuk"] == yuk:
			t += s["ton"]
	return t


func stok_kalite(yuk: String) -> float:
	if uretim_mi(yuk):
		return fabrika.kalite
	if derin_mi(yuk):
		return 1.0
	if sivi_mi(yuk):
		return sivi.stok_kalite(yuk)
	var t := 0.0
	var k := 0.0
	for s in silolar:
		if s["yuk"] == yuk:
			t += s["ton"]
			k += s["ton"] * s["kalite"]
	return k / t if t > 0.01 else 1.0


func tut(yuk: String, a: bool) -> void:
	if piyasa.tut[yuk] != a:
		piyasa.tut[yuk] = a
		ekip.elle[yuk] = float(ekip._d.get("elle_sn", 240.0))
		olay.emit("tut_karari", 1)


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
	var isk := iskeleler[0]
	var be: Dictionary = _e["bant"]
	var hb: float = be["hucre_boy"]
	var n := bant.size()
	bant_calisiyor = false
	if isk.hat_yuk == "" or olaylar.bozuk.has("bant"):
		bant_dolu_sebep = false
		return
	var hedef := _silo_sec(isk.hat_yuk)
	if hedef < 0:
		_dolu_t += dt
		# kisa tikanmalar kendiliginden acilir; uzarsa haber ver
		if not bant_dolu_sebep and _dolu_t > 6.0:
			bant_dolu_sebep = true
			bildirim.emit("BILDIRIM_DEPO_DOLU", [], "uyari")
		return
	bant_dolu_sebep = false
	_dolu_t = 0.0
	bant_calisiyor = true
	var adim: float = be["hiz"] * dt
	bant_kayma += adim
	bant_artik += adim
	while bant_artik >= hb:
		bant_artik -= hb
		_siloya(isk.hat_yuk, bant[n - 1], bant_islak[n - 1], hedef)
		for i in range(n - 1, 0, -1):
			bant[i] = bant[i - 1]
			bant_islak[i] = bant_islak[i - 1]
		bant[0] = 0.0
		bant_islak[0] = 0.0
	# huniden banda akis
	if isk.bunker > 0.0:
		var a := minf(isk.bunker, bant_ton_sn * dt)
		var gz: float = _h["bant"]["rihtim"]["z0"]
		var isl := isk.bunker_islak * a / isk.bunker
		var pay := 1.0 / isk.vincler.size()
		for v in isk.vincler:
			var c := clampi(int((gz - v.z) / hb), 0, _hucre_rihtim - 1)
			bant[c] += a * pay
			bant_islak[c] += isl * pay
		isk.bunker -= a
		isk.bunker_islak -= isl
		if isk.bunker < 0.0001:
			isk.bunker = 0.0
			isk.bunker_islak = 0.0
	elif bant_yuku() < 0.0001 and isk.kepcede() <= 0.0:
		isk.hat_yuk = ""


func _siloya(yuk: String, ton: float, islak: float, i: int) -> void:
	if ton <= 0.0:
		return
	var s := silolar[i]
	var kal: float = 1.0 - (islak / ton) * (1.0 - islak_carpani())
	s["kalite"] = (s["kalite"] * s["ton"] + kal * ton) / (s["ton"] + ton) if s["ton"] > 0.01 else kal
	s["yuk"] = yuk
	s["ton"] += ton


func _huni2(_dt: float) -> void:
	var isk := iskeleler[1]
	if isk.hat_yuk != "" and isk.bunker <= 0.0 and isk.kepcede() <= 0.0:
		isk.hat_yuk = ""


# ------------------------------------------------------------------ kamyonlar
func _satilik_stok() -> float:
	var t := 0.0
	for s in silolar:
		if s["yuk"] != "" and not piyasa.tut[s["yuk"]]:
			t += s["ton"]
	if not piyasa.tut["yem"]:
		t += fabrika.stok
	var a := ihracat.siparis
	if not a.is_empty() and not piyasa.tut[a["yuk"]]:
		t -= minf(ihracat.ayrilan(a["yuk"], self), stok(a["yuk"]))
	return t


## Ihracata ayrilan disinda kamyonlara verilebilecek mal.
func _serbest_stok(yuk: String) -> float:
	return stok(yuk) - ihracat.ayrilan(yuk, self)


## Siloda duran maldan alir: [ton, kalite]
func silodan_al(yuk: String, ton: float) -> Array:
	var i := -1
	for j in silolar.size():
		if silolar[j]["yuk"] == yuk and silolar[j]["ton"] > 0.0 and (i < 0 or silolar[j]["ton"] < silolar[i]["ton"]):
			i = j
	if i < 0:
		return [0.0, 1.0]
	var s := silolar[i]
	var a := minf(ton, s["ton"])
	if s["ton"] - a < 0.01:
		a = s["ton"]
	s["ton"] -= a
	var k: float = s["kalite"]
	if s["ton"] <= 0.0:
		s["yuk"] = ""
	return [a, k]


## Yuklemeye acilacak silo: normalde en dolu; bant tikaliysa en cabuk bosalacak olan.
func _dolum_silosu() -> int:
	var iyi := -1
	for i in silolar.size():
		var s := silolar[i]
		if s["ton"] <= 0.01 or piyasa.tut[s["yuk"]] or _serbest_stok(s["yuk"]) <= 0.5:
			continue
		if iyi < 0 or (s["ton"] < silolar[iyi]["ton"] if _dolu_t > 0.0 else s["ton"] > silolar[iyi]["ton"]):
			iyi = i
	return iyi


func _kamyonlar(dt: float) -> void:
	var ke: Dictionary = _e["kamyon"]
	var h0 := hatlar[0]
	var satilik := _satilik_stok()
	if satilik - h0.ayrilan() >= ke["asgari_yuk"] or (satilik > 0.5 and h0.kamyonlar.is_empty() and iskeleler[0].hat_yuk == ""):
		if h0.yolla(_kamyon_no + 1):
			_kamyon_no += 1
	for q in hatlar:
		q.tarti_ek = float(olaylar.tanim("kantar")["tarti_sn"]) if olaylar.bozuk.has("kantar") else 0.0
	h0.ilerlet(dt, _doldur_silo, _kamyon_sat)
	var isk := iskeleler[1]
	if isk.acik:
		var g := rihtimdaki_gemi(1)
		var is_yuku := isk.bunker + isk.vinc.kepce
		if g and g.durum == Gemi.Durum.CALISMA and not (yagiyor() and not yagmurda_devam):
			is_yuku += g.kalan()
		if is_yuku - hatlar[1].ayrilan() >= ke["asgari_yuk"] or (is_yuku > 0.5 and hatlar[1].kamyonlar.is_empty()):
			if hatlar[1].yolla(_kamyon_no + 1):
				_kamyon_no += 1
		hatlar[1].ilerlet(dt, _doldur_huni, _kamyon_sat)
	if sivi.acik:
		var h2 := hatlar[2]
		var sv := 0.0
		for id in sivi._y:
			if not piyasa.tut[id]:
				sv += sivi.stok(id)
		if sv - h2.ayrilan() >= ke["asgari_yuk"] or (sv > 0.5 and h2.kamyonlar.is_empty()):
			if h2.yolla(_kamyon_no + 1):
				_kamyon_no += 1
		h2.ilerlet(dt, _doldur_tanker, _kamyon_sat)
	# kapida fazla bekleyen sofor bekleme parasi ister
	_sira_t -= dt
	var n := 0
	for h in hatlar:
		n += h.bekleme_ucreti
	if n > 0 and not uzakta:
		var u := -_isle("olay", -roundf(Olaylar.olcek(self) * float(ke["ucret_dk"]) * n / 10.0) * 10.0)
		if _sira_t <= 0.0 and u > 0.0:
			_sira_t = 240.0
			bildirim.emit("BILDIRIM_TIR_BEKLEDI", ["$" + Tema.sayi(u)], "uyari")


func _doldur_tanker(k: Kamyon, dt: float) -> bool:
	var ke: Dictionary = _e["kamyon"]
	if k.yuk == "":
		# trenin yukledigi urunu olabildigince trene birak
		var tr: Dictionary = demiryolu.katar["sivi"]
		k.yuk = sivi.satilik_yuk(self, tr["yuk"] if tr["durum"] == 2 else "")
		if k.yuk == "":
			k.yuk = sivi.satilik_yuk(self)
	if k.yuk == "":
		return k.t > 40.0
	var r := sivi.cek(k.yuk, minf(float(sivi._d["tanker"]["kol_ton_sn"]) * dt, ke["kapasite"] - k.ton))
	if r[0] <= 0.0:
		return k.ton >= ke["asgari_yuk"] or (k.ton > 0.0 and k.t > 9.0) or k.t > 40.0
	k.kalite = (k.kalite * k.ton + r[1] * r[0]) / (k.ton + r[0])
	k.ton += r[0]
	return k.ton >= ke["kapasite"] - 0.001


func _doldur_silo(k: Kamyon, dt: float) -> bool:
	var ke: Dictionary = _e["kamyon"]
	var i := -1
	if k.yuk == "":
		# bir kamyonluk yem hazirsa once o gider, tahil arkasindan
		if fabrika.stok >= ke["kapasite"] and not piyasa.tut["yem"]:
			k.yuk = "yem"
		else:
			i = _dolum_silosu()
			if i >= 0:
				k.yuk = silolar[i]["yuk"]
			elif fabrika.stok > ke["asgari_yuk"] and not piyasa.tut["yem"]:
				k.yuk = "yem"
	if k.yuk == "yem":
		var y := fabrika.al(minf(gl.deger("dolum", "ton_sn") * dt, ke["kapasite"] - k.ton))
		k.kalite = (k.kalite * k.ton + fabrika.kalite * y) / maxf(k.ton + y, 0.0001)
		k.ton += y
		return k.ton >= ke["kapasite"] - 0.001 or (y <= 0.0 and (k.ton >= ke["asgari_yuk"] or k.t > 9.0))
	if i < 0 and k.yuk != "":
		for j in silolar.size():
			if silolar[j]["yuk"] == k.yuk and silolar[j]["ton"] > 0.01 and (i < 0 or silolar[j]["ton"] < silolar[i]["ton"]):
				i = j
	if i < 0 or _serbest_stok(k.yuk) <= 0.0:
		# silo bitti ya da kalan mal ihracata ayrildi: yeterli yuk varsa yola cik, yoksa biraz bekle
		return k.ton >= ke["asgari_yuk"] or (k.ton > 0.0 and k.t > 9.0) or k.t > 40.0
	var s := silolar[i]
	var a := minf(minf(s["ton"], gl.deger("dolum", "ton_sn") * dt), ke["kapasite"] - k.ton)
	k.kalite = (k.kalite * k.ton + s["kalite"] * a) / maxf(k.ton + a, 0.0001)
	k.ton += a
	s["ton"] -= a
	if s["ton"] < 0.01:
		k.ton += s["ton"]
		s["ton"] = 0.0
		s["yuk"] = ""
	return k.ton >= ke["kapasite"] - 0.001


func _doldur_huni(k: Kamyon, dt: float) -> bool:
	var ke: Dictionary = _e["kamyon"]
	var isk := iskeleler[1]
	if isk.bunker > 0.0 and (k.yuk == "" or k.yuk == isk.hat_yuk):
		k.yuk = isk.hat_yuk
		var a := minf(minf(isk.bunker, float(ke["huni_ton_sn"]) * dt), ke["kapasite"] - k.ton)
		var isl := isk.bunker_islak * a / isk.bunker
		var kal := 1.0 - (isl / a) * (1.0 - islak_carpani()) if a > 0.0 else 1.0
		k.kalite = (k.kalite * k.ton + kal * a) / maxf(k.ton + a, 0.0001)
		k.ton += a
		isk.bunker -= a
		isk.bunker_islak -= isl
		if isk.bunker < 0.0001:
			k.ton += isk.bunker
			isk.bunker = 0.0
			isk.bunker_islak = 0.0
		k.t = 1.0
		return k.ton >= ke["kapasite"] - 0.001
	# huni bos: gemi bitti ya da mal degistiyse eldekiyle yola cik
	var g := rihtimdaki_gemi(1)
	var gelecek := g != null and g.durum == Gemi.Durum.CALISMA and (g.kalan() > 0.0 or isk.vinc.kepce > 0.0) and (k.yuk == "" or g.yuk == k.yuk)
	if gelecek:
		return k.t > 90.0
	return k.t > 3.0


func _kamyon_sat(k: Kamyon) -> void:
	if k.ton <= 0.0:
		return
	var h := hatlar[0]
	for q in hatlar:
		if q.kamyonlar.has(k):
			h = q
	var p := h.yol.konum(k.s)
	sat(k.yuk, k.ton, k.kalite, "sivi" if h.no == 2 else "satis", h.no, Vector3(p.x, 5.0, p.y), fabrika.carpan if uretim_mi(k.yuk) else 1.0)
	olay.emit("kamyon_cikti", 1)
	if h.no == 2:
		olay.emit("tanker_cikti", 1)


## Mal satisi: kasa, gunluk ozet ve ekrandaki satis bildirimi. yer: 0 ve 1 kamyon hatlari, 2 tanker kamyonu, 3 tren.
func sat(yuk: String, ton: float, kalite: float, kalem: String, hat: int, yer: Vector3, carpan := 1.0) -> void:
	var f := fiyat(yuk) * carpan
	var tutar := roundf(ton * f * kalite)
	_isle(kalem, tutar)
	satilan_ton += ton
	gelir_gecmisi.append(Vector2(zaman, tutar))
	while gelir_gecmisi.size() > 0 and gelir_gecmisi[0].x < zaman - 90.0:
		gelir_gecmisi.pop_front()
	var s := {"zaman": zaman, "yuk": yuk, "ton": ton, "fiyat": f, "kalite": kalite, "tutar": tutar, "taban": taban_fiyat(yuk), "rihtim": hat, "yer": yer}
	satislar.append(s)
	while satislar.size() > 12:
		satislar.pop_front()
	if not satis_gun.has(yuk):
		satis_gun[yuk] = {"ton": 0.0, "tutar": 0.0}
	satis_gun[yuk]["ton"] += ton
	satis_gun[yuk]["tutar"] += tutar
	satildi.emit(s)
	olay.emit("para_kazanildi", tutar)


# ------------------------------------------------------------------ mudur
## Ekip gemileri kendisi yanastiriyor mu?
func mudur_var() -> bool:
	return ekip.calisiyor("operasyon", self)


## Mudurun secimi: bos rihtim; ikisi de bossa silolar dolmadikca 1. rihtim; ikisi de doluysa once bosalacak olan.
func onerilen_rihtim(g: Gemi) -> int:
	if g.konteyner():
		return 2
	if g.sivi():
		return 3
	if g.dev():
		return 4
	if g.yukle:
		return Ihracat.RIHTIM
	if not iskeleler[1].acik:
		return 0
	var b0 := rihtim_bos(0)
	var b1 := rihtim_bos(1)
	if b0 and (not b1 or silo_toplam() < silo_kapasite() * 0.75):
		return 0
	if b1:
		return 1
	var g0 := rihtimdaki_gemi(0)
	var g1 := rihtimdaki_gemi(1)
	return 0 if (kalan_sure(g0) if g0 else 0.0) <= (kalan_sure(g1) if g1 else 0.0) else 1


# ------------------------------------------------------------------ gosterge yardimcilari
## Gemi bosaltmasinin kalan suresi (gercek saniye, 1x hizda).
func kalan_sure(g: Gemi, n := -1) -> float:
	if g.yukle:
		return g.kalan() / maxf(ihracat.ton_sn, 0.1) + 14.0 * maxi(Ihracat.PASO.size() - 1 - ihracat.paso, 0)
	if g.konteyner():
		return g.kalan() * konteyner.hareket_sn()
	if g.sivi():
		return g.kalan() / sivi.hiz(g.yuk)
	if g.dev():
		return g.kalan() / derin.hiz()
	n = g.rihtim if n < 0 else n
	return g.kalan() / bosaltma_hizi(maxi(n, 0))


## Rihtimin surekli bosaltma hizi (ton/sn): vinc ile arkasindaki hattin yavas olani.
func bosaltma_hizi(n: int) -> float:
	var v := iskeleler[n].ton_sn()
	if n == 0:
		return minf(v, bant_ton_sn)
	var ke: Dictionary = _e["kamyon"]
	var tur: float = hatlar[1].yol.uzunluk / ke["hiz"] + 12.0
	return minf(v, hatlar[1].azami * float(ke["kapasite"]) / tur)


func vinc_hizi_saat(n: int) -> float:
	## ton / oyun saati; iskele nesnesi olmayan rihtim derin sudur
	if n >= iskeleler.size():
		return derin.hiz() / saat_carpani()
	return iskeleler[n].hiz_olcum() / saat_carpani()


## Kutle korunumu denetimi: gelen - (gemide + kepcede + hunide + bantta + siloda + kamyonda + satilan)
func kutle_hatasi() -> float:
	var t := bant_yuku() + silo_toplam() + satilan_ton + sivi.ton() + sivi.dokulen + demiryolu.sivi_ton() + derin.kutle() + fabrika.stok
	for isk in iskeleler:
		t += isk.kepcede() + isk.bunker
	for g in gemiler:
		if g.yukle:
			t += g.icinde() if g.durum < Gemi.Durum.KAPAMA else 0.0
		elif not g.konteyner():
			t += g.kalan()
	for h in hatlar:
		for k in h.kamyonlar:
			if k.durum < Kamyon.Durum.GIDIYOR:
				t += k.ton
	return gelen_ton - t


# ------------------------------------------------------------------ kayit
static func _al(o: Object, alanlar: Array) -> Dictionary:
	var d := {}
	for a in alanlar:
		d[a] = o.get(a)
	return d


static func _koy(o: Object, d: Dictionary, alanlar: Array) -> void:
	for a in alanlar:
		if d.has(a):
			o.set(a, d[a])


func kaydet() -> Dictionary:
	var d := _al(self, SAKLA)
	d["bant"] = bant
	d["bant_islak"] = bant_islak
	d["silolar"] = silolar.duplicate(true)
	d["rng"] = [rng.seed, rng.state]
	d["piyasa"] = piyasa.kaydet()
	d["gelistirme"] = gl.kaydet()
	d["sozlesme"] = sozlesme.kaydet()
	d["gorev"] = gorev.kaydet()
	d["konteyner"] = konteyner.kaydet()
	d["sivi"] = sivi.kaydet()
	d["ihracat"] = ihracat.kaydet()
	d["demiryolu"] = demiryolu.kaydet()
	d["derin"] = derin.kaydet()
	d["fabrika"] = fabrika.kaydet()
	d["yolcu"] = yolcu.kaydet()
	d["hikaye"] = hikaye.kaydet()
	d["olaylar"] = olaylar.kaydet()
	d["ekip"] = ekip.kaydet()
	d["hedef"] = hedef.kaydet()
	d["gemiler"] = gemiler.map(func(g: Gemi) -> Dictionary: return _al(g, Gemi.SAKLA))
	d["iskeleler"] = iskeleler.map(func(i: Iskele) -> Dictionary: return {"i": _al(i, Iskele.SAKLA), "v": _al(i.vinc, Vinc.SAKLA), "v2": _al(i.vincler[1], Vinc.SAKLA) if i.vincler.size() > 1 else {}})
	d["hat_bekle"] = hatlar.map(func(h: KamyonHatti) -> float: return h._bekle)
	d["kamyonlar"] = hatlar.map(func(h: KamyonHatti) -> Array: return h.kamyonlar.map(func(k: Kamyon) -> Dictionary: return _al(k, Kamyon.SAKLA)))
	return d


func yukle(d: Dictionary) -> void:
	_koy(self, d, SAKLA)
	xp = maxf(xp, _sv["xp"][clampi(liman_seviyesi, 1, _sv["xp"].size()) - 1])      # esikler yukselince eski kayit seviye kaybetmez
	piyasa.yukle(d["piyasa"])
	gl.yukle(d["gelistirme"])
	sozlesme.yukle(d["sozlesme"])
	gorev.yukle(d["gorev"])
	rng.seed = d["rng"][0]
	rng.state = d["rng"][1]
	if d["bant"].size() == bant.size():
		bant = d["bant"]
		bant_islak = d["bant_islak"]
	elif not d["bant"].is_empty():
		# hat boyu degistiyse uzerindeki mal bandin sonuna toplanir
		for i in d["bant"].size():
			bant[-1] += d["bant"][i]
			bant_islak[-1] += d["bant_islak"][i]
	silolar.clear()
	for s in d["silolar"]:
		silolar.append(s)
	_uygula()
	if d.has("konteyner"):
		konteyner.yukle(d["konteyner"])
	if d.has("ihracat"):
		ihracat.yukle(d["ihracat"])
	if d.has("sivi"):
		sivi.yukle(d["sivi"])
		demiryolu.yukle(d["demiryolu"])
	if d.has("derin"):
		derin.yukle(d["derin"])
		olaylar.yukle(d["olaylar"])
		ekip.yukle(d["ekip"])
		hedef.yukle(d["hedef"])
	elif not mudur_acik:
		ekip.izin["operasyon"] = true          # eski kayitta mudur kapatilmisti
	if d.has("fabrika"):
		fabrika.yukle(d["fabrika"])
		yolcu.yukle(d["yolcu"])
	if d.has("hikaye"):
		hikaye.yukle(d["hikaye"])
	gemiler.clear()
	for q in d["gemiler"]:
		var g := Gemi.new()
		_koy(g, q, Gemi.SAKLA)
		if g.yukle and g.rihtim == 0:
			g.rihtim = Ihracat.RIHTIM      # eski kayitta ihracat 1. rihtimdan yuklenirdi
		gemiler.append(g)
	for i in mini(iskeleler.size(), d["iskeleler"].size()):
		_koy(iskeleler[i], d["iskeleler"][i]["i"], Iskele.SAKLA)
		_koy(iskeleler[i].vinc, d["iskeleler"][i]["v"], Vinc.SAKLA)
		if iskeleler[i].vincler.size() > 1:
			_koy(iskeleler[i].vincler[1], d["iskeleler"][i].get("v2", {}), Vinc.SAKLA)
	for i in mini(hatlar.size(), d["kamyonlar"].size()):
		hatlar[i].kamyonlar.clear()
		hatlar[i]._bekle = d["hat_bekle"][i]
		for q in d["kamyonlar"][i]:
			var k := Kamyon.new()
			_koy(k, q, Kamyon.SAKLA)
			hatlar[i].kamyonlar.append(k)
