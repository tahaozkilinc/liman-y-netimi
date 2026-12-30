extends Node
## Giris noktasi: benzetim, dunya ve arayuzu baglar; kayit, cevrimdisi gelir ve goruntu kalitesi.

const AYAR := "user://ayarlar.cfg"

var sim: LimanSim
var dunya: Dunya
var arayuz: Arayuz
var ses: Ses
var dukkan: Dukkan
var hiz := 1.0
var kayitli := true         ## deneme araclari kapatir

var _kademe := 0            ## otomatik kalite: 0 en iyi
var _olc_t := -3.0
var _olc_n := 0
var _kayit_t := 0.0
var _gun_t := 0.0
var _son_an := 0.0          ## son karenin duvar saati
var _plan_an := -INF        ## bildirim planinin kuruldugu an
var _tahmin: Bildirimler.Tahmin       ## son biten tahmin; sonraki kare kare hesaplanir
var _tahmin_yeni: Bildirimler.Tahmin
var _tahmin_t := 5.0
var _uzak := {}             ## islenmekte olan, uygulama kapaliyken gecen sure
var _uzak_t := 0.0
var _perde: Acilis
var _bildirim_ayar := ""    ## "" sorulmadi, acik, kapali

static var _limanlara := false  ## devirden sonra yeni liman secimi acilir
static var _acildi := false    ## acilis animasyonu uygulama basina bir kez oynar
static var _dogrudan := false   ## yeni oyundan sonra ana ekrana ugramadan baslar


func _ready() -> void:
	if OS.get_environment("LIMAN_KAPAT") != "":      # yalniz benzetici denemesi: yazilimla 3B cizim bir kareyi dakikalarca surdurur
		get_viewport().disable_3d = true
	Engine.max_fps = 60
	var c := ConfigFile.new()
	var ayar_var := c.load(AYAR) == OK
	dil_ayarla(c.get_value("oyun", "dil", "") if kayitli else OS.get_environment("DIL").rpad(1, "t").rpad(2, "r"))
	var acildi := true
	if kayitli:
		Kayit.hazir_limanlari_kaldir(Veri.limanlar)
		acildi = Veri.liman_sec(c.get_value("oyun", "liman", "ana"))
		Kayit.liman = Veri.liman
	Malzeme.bosalt()
	sim = LimanSim.new(Veri)
	var k := Kayit.oku() if kayitli else {}
	if k.has("sim"):
		sim.yukle(k["sim"])
	var bonus := Kayit.bonus_oku() if kayitli else {}
	sim.bonus_ayarla(bonus, not k.has("sim"))
	_gun_bak()
	dunya = Dunya.new()
	add_child(dunya)
	dunya.kur(sim)
	dukkan = Dukkan.new()
	add_child(dukkan)
	dukkan.kur(sim, _yaz_kayit)
	arayuz = Arayuz.new()
	add_child(arayuz)
	arayuz.dukkan = dukkan
	arayuz.dil = c.get_value("oyun", "dil", "")
	arayuz.dil_degisti.connect(_dil_sec)
	arayuz.kur(sim, dunya)
	ses = Ses.new()
	add_child(ses)
	ses.kur(sim, dunya, arayuz)
	arayuz.hiz_degisti.connect(func(h: float) -> void: hiz = h)
	arayuz.yeniden_baslat.connect(_bastan)
	arayuz.kaydet_iste.connect(kaydet)
	arayuz.devret.connect(_devret)
	sim.seviye_atladi.connect(func(_sv: int, _o: float) -> void: _gun_bak())
	arayuz.ana_ekran_iste.connect(func() -> void:
		kaydet()
		arayuz.menu_ac(true))
	arayuz.liman_sec.connect(_liman_sec)
	arayuz.menu_kapandi.connect(func() -> void:
		var b: Dictionary = dunya.bas_kamera()
		dunya.kamera.odakla(Vector3(b["x"], 0, b["z"]), b["uzaklik"], 1.4)
		kaydet())
	arayuz.bildirim_degisti.connect(_bildirim_sec)
	arayuz.ses_degisti.connect(func() -> void:
		_ses_uygula()
		_ayar_yaz())
	sim.olay.connect(_olay)
	dunya.kamera.dokunuldu.connect(arayuz.dokun)
	arayuz.sec_birak()
	if ayar_var:
		arayuz.kalite = c.get_value("goruntu", "kalite", "oto")
		arayuz.fps_sec(c.get_value("goruntu", "fps", false))
		_bildirim_ayar = c.get_value("oyun", "bildirim", "")
		arayuz.efekt = c.get_value("ses", "efekt", true)
		arayuz.ortam = c.get_value("ses", "ortam", true)
		arayuz.muzik = c.get_value("ses", "muzik", true)
		arayuz.titresim = c.get_value("ses", "titresim", true)
		_ses_uygula()
	Bildirimler.acik = _bildirim_ayar == "acik"
	Bildirimler.temizle()
	arayuz.ayar_tazele()
	_kalite_uygula()
	arayuz.kalite_degisti.connect(_kalite_degisti)
	_son_an = Time.get_unix_time_from_system()
	if kayitli and not _dogrudan:
		arayuz.menu_ac(k.has("sim"))
		if _limanlara:
			arayuz.limanlar.ac()
		elif not _acildi:
			_perde = arayuz.acilis_oynat()
	_acildi = true
	_limanlara = false
	_dogrudan = false
	if k.has("an"):
		_kapaliyken(_son_an - float(k["an"]))
	if k.get("yedekten", false):
		arayuz.bildir(tr("KAYIT_YEDEKTEN" if k.has("sim") else "KAYIT_BOZUK"), "uyari")
	elif kayitli and not OS.is_userfs_persistent():
		arayuz.bildir(tr("KAYIT_KALICI_DEGIL"), "uyari")
	if not acildi:
		arayuz.bildir(tr("LIMAN_ACILMADI"), "uyari")
		_ayar_yaz()


func _process(dt: float) -> void:
	_olc(dt)
	# uygulama arka plandayken gecen sure de cevrimdisi sayilir
	var an := Time.get_unix_time_from_system()
	if kayitli and an - _son_an > 3.0:
		_kapaliyken(an - _son_an)
	_son_an = an
	dt = minf(dt, 0.1)
	if not _uzak.is_empty():
		_uzak_isle(dt)
		return
	var sdt := dt * hiz if not arayuz.menude() and not dukkan.gosteriliyor and not arayuz.pencere.hikayede() else 0.0
	dukkan.guncelle(dt)
	AudioServer.set_bus_mute(0, dukkan.gosteriliyor)
	if sdt > 0.0:
		sim.ilerlet(sdt)
	dunya.guncelle(dt, sdt)
	arayuz.guncelle(dt)
	ses.guncelle(dt, sdt)
	_tahmin_isle(dt)
	_gun_t += dt
	if _gun_t > 5.0:
		_gun_bak()
	_kayit_t += dt
	if _kayit_t > float(Veri.denge["kayit_sn"]):
		kaydet()


## Gunluk gorevler ve haftanin gemisi telefonun yerel takvimiyle yenilenir.
func _gun_bak() -> void:
	_gun_t = 0.0
	sim.hedef.gun_ayarla(int(Bildirimler.yerel_an() / 86400.0), sim)


## Liman devredilir: kalici bonus yazilir, bu limanin kaydi silinir, yeni liman secimi acilir.
func _devret(secim: String) -> void:
	var p := sim.devir_puani()
	if p <= 0:
		return
	var b := Kayit.bonus_oku()
	b[secim] = int(b.get(secim, 0)) + p
	b["devir"] = int(b.get("devir", 0)) + 1
	if not Kayit.bonus_yaz(b):
		arayuz.bildir(tr("DEVIR_YAZILAMADI"), "kotu")
		return
	Kayit.sil()
	_limanlara = true
	kayitli = false
	get_tree().reload_current_scene()


## Kapaliyken gecen sure kare kare islenir; uzun surerse simge ve ilerleme cizgisi gorunur.
func _kapaliyken(sn: float) -> void:
	if sn <= 0.0:
		return
	if _uzak.is_empty():
		_uzak = sim.uzakta_basla(sn)
		_uzak_t = 0.0
	else:
		sim.uzakta_uzat(_uzak, sn)


func _uzak_isle(dt: float) -> void:
	_uzak_t += dt
	var bitti := sim.uzakta_adim(_uzak, 24.0)
	if not is_instance_valid(_perde) and not bitti and _uzak_t > 0.25:
		_perde = arayuz.acilis_oynat()
	if is_instance_valid(_perde):
		_perde.oran = 1.0 if bitti else 1.0 - _uzak["kalan"] / _uzak["bas"]
	if not bitti:
		return
	var sn: float = _uzak["sn"]
	var gemi: int = sim.biten_gemi - _uzak["gemi"]
	var ton: float = sim.satilan_ton - _uzak["ton"]
	var r := sim.uzakta_bitir(_uzak)
	_uzak = {}
	if arayuz.menude():
		arayuz.ana_ekran.ac(arayuz.ana_ekran.kayit_var)
	if not r.is_empty():
		dukkan.kapali_tutar = r["tutar"]
		arayuz.hosgeldin(r["sn"], r["tutar"], gemi, ton)
	elif sn > 30.0 and (gemi > 0 or ton >= 1.0):
		arayuz.bildir(tr("HOSGELDIN_IS").format([gemi, Tema.sayi(ton)]), "bilgi")
	if sn > 30.0:
		kaydet()


# ------------------------------------------------------------------ telefon bildirimleri
## Ilk gemi bitince bir kez sorulur; telefonun kendi izin penceresi ancak "evet" denirse acilir.
func _olay(ad: String, _m: float) -> void:
	if ad == "gemi_tamamlandi" and _bildirim_ayar == "" and kayitli and not sim.uzakta and Bildirimler.destek():
		get_tree().create_timer(4.0).timeout.connect(func() -> void:
			if _bildirim_ayar == "" and not arayuz.pencere.visible and not arayuz.menude():
				arayuz.pencere.soru("bilgi", tr("BILDIRIM_SOR_BASLIK"), tr("BILDIRIM_SOR"), tr("BILDIRIM_EVET"), tr("BILDIRIM_HAYIR"), _bildirim_sec))


func _bildirim_sec(acik: bool) -> void:
	_bildirim_ayar = "acik" if acik else "kapali"
	Bildirimler.acik = acik
	_ayar_yaz()
	if acik:
		Bildirimler.izin_iste()


func _tahmin_isle(dt: float) -> void:
	if not Bildirimler.acik or not Bildirimler.destek():
		return
	if _tahmin_yeni:
		if _tahmin_yeni.adim():
			_tahmin = _tahmin_yeni
			_tahmin_yeni = null
			_tahmin_t = 60.0
	else:
		_tahmin_t -= dt
		if _tahmin_t <= 0.0:
			_tahmin_yeni = Bildirimler.Tahmin.new(sim)


func _bildirim_kur() -> void:
	var an := Time.get_ticks_msec() / 1000.0
	if kayitli and an - _plan_an > 5.0:
		_plan_an = an
		Bildirimler.kur(sim, _tahmin)


func kaydet() -> void:
	_kayit_t = 0.0
	if kayitli and sim and not _yaz_kayit():
		push_warning("kayit yazilamadi")


func _yaz_kayit() -> bool:
	return Kayit.yaz(sim, _uzak["sn"] - _uzak["bas"] + _uzak["kalan"] if not _uzak.is_empty() else 0.0) if kayitli else false


func _ses_uygula() -> void:
	for a in ["efekt", "ortam", "muzik", "titresim"]:
		ses.set(a, arayuz.get(a))


func _bastan() -> void:
	Kayit.sil()
	_dogrudan = true
	kayitli = false     # sahne yenilenirken eski oyun yeniden yazilmasin
	get_tree().reload_current_scene()


## Bos dil telefonun dilidir; cevirisi olmayan dillerde Ingilizce acilir.
static func dil_ayarla(d: String) -> void:
	var t := OS.get_locale_language()
	TranslationServer.set_locale(d if d != "" else (t if Arayuz.DILLER.has(t) else "en"))


func _dil_sec(d: String) -> void:
	arayuz.dil = d
	_dogrudan = not arayuz.menude()
	kaydet()
	_ayar_yaz()
	kayitli = false
	get_tree().reload_current_scene()


## Baska limana gecer: bu liman kaydedilir, sahne o limanla yeniden kurulur.
func _liman_sec(id: String) -> void:
	kaydet()
	_ayar_yaz(id)
	kayitli = false
	_dogrudan = true
	get_tree().reload_current_scene()


func _notification(ne: int) -> void:
	match ne:
		NOTIFICATION_APPLICATION_RESUMED, NOTIFICATION_APPLICATION_FOCUS_IN:
			_olc_t = -2.0
			_olc_n = 0
			if arayuz:
				_plan_an = -INF
				Bildirimler.temizle()
				arayuz.ayar_tazele()
		NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_CLOSE_REQUEST:
			if arayuz:
				kaydet()
				_bildirim_kur()
		NOTIFICATION_WM_GO_BACK_REQUEST:
			if arayuz and not arayuz.geri():
				kaydet()
				_bildirim_kur()
				get_tree().quit()


# ------------------------------------------------------------------ goruntu kalitesi
func _kalite_degisti(_k: String) -> void:
	_kademe = 0
	_olc_t = -1.0
	_ayar_yaz()
	_kalite_uygula()


func _ayar_yaz(liman := "") -> void:
	if not kayitli:
		return
	var c := ConfigFile.new()
	c.set_value("goruntu", "kalite", arayuz.kalite)
	c.set_value("goruntu", "fps", arayuz.fps_goster)
	c.set_value("oyun", "bildirim", _bildirim_ayar)
	c.set_value("ses", "efekt", arayuz.efekt)
	c.set_value("ses", "ortam", arayuz.ortam)
	c.set_value("ses", "muzik", arayuz.muzik)
	c.set_value("ses", "titresim", arayuz.titresim)
	c.set_value("oyun", "dil", arayuz.dil)
	c.set_value("oyun", "liman", liman if liman != "" else Veri.liman)
	c.save(AYAR)


## 3D goruntunun kisa kenari hedef piksele indirilir; arayuz her zaman tam cozunurluktedir.
func _kalite_uygula() -> void:
	var kisa := float(mini(get_window().size.x, get_window().size.y))
	var hedef: float = {"yuksek": 1440.0, "dusuk": 560.0}.get(arayuz.kalite, [900.0, 720.0, 600.0, 540.0][_kademe])
	var golge: bool = arayuz.kalite != "dusuk" and _kademe < 3
	dunya.kalite(golge, clampf(hedef / maxf(kisa, 1.0), 0.4, 1.0), arayuz.kalite != "dusuk" and _kademe < 2)
	get_viewport().msaa_3d = Viewport.MSAA_2X if arayuz.kalite != "dusuk" and _kademe < 2 else Viewport.MSAA_DISABLED


## Otomatik kalite: 2 saniyelik olcumde 34 FPS altina dusunce bir kademe iner.
func _olc(dt: float) -> void:
	if arayuz.kalite != "oto":
		return
	_olc_t += dt
	if _olc_t < 0.0:
		return
	_olc_n += 1
	if _olc_t >= 2.0:
		var fps := _olc_n / _olc_t
		_olc_t = 0.0
		_olc_n = 0
		if fps < 34.0 and _kademe < 3:
			_kademe += 1
			_olc_t = -0.7
			_kalite_uygula()
