class_name Ses
extends Node
## Oyunun sesleri: deniz, yagmur, liman ugultusu ve olay sesleri. Butun sesler araclar/ses/uret.py ile uretilir.

const YOL := "res://assets/ses/%s.wav"
const KANAL := 8                  ## ayni anda calan en cok olay sesi
## ses: [duzey dB, iki calis arasi en az sn]
const EFEKT := {
	"dokun": [-14.0, 0.05], "para": [-13.0, 0.6], "kepce": [-16.0, 0.5], "kutu": [-13.0, 0.5],
	"gemi": [-6.0, 4.0], "gemi_iki": [-6.0, 4.0], "romorkor": [-13.0, 5.0], "tren": [-9.0, 5.0],
	"insaat": [-8.0, 1.0], "iyi": [-10.0, 1.0], "uyari": [-9.0, 2.5], "seviye": [-5.0, 1.0], "marti": [-19.0, 3.0],
	"gok": [-6.0, 2.0], "odul": [-7.0, 1.0], "patlama": [-15.0, 0.2],
}

var sim: LimanSim
var dunya: Dunya
var arayuz: Arayuz
var efekt := true
var ortam := true
var muzik := true
var titresim := true
var calan := {}                   ## denetim icin: ses -> kac kez calindi

var _muzik: AudioStreamPlayer
var _dongu := {}
var _kanal: Array[AudioStreamPlayer] = []
var _ornek := {}
var _son := {}
var _t := 0.0
var _marti := 6.0
var _durum := {}                  ## gemi no -> son durum


func kur(s: LimanSim, d: Dunya, a: Arayuz) -> void:
	sim = s
	dunya = d
	arayuz = a
	if AudioServer.get_bus_effect_count(0) == 0:
		AudioServer.add_bus_effect(0, AudioEffectHardLimiter.new())
	for ad in ["deniz", "yagmur", "liman", "ruzgar", "gece"]:
		var ak: AudioStreamWAV = load(YOL % ("d_" + ad))
		ak.loop_mode = AudioStreamWAV.LOOP_FORWARD
		ak.loop_begin = 0
		ak.loop_end = int(ak.get_length() * ak.mix_rate)
		var p := AudioStreamPlayer.new()
		p.stream = ak
		p.volume_db = -60.0
		add_child(p)
		_dongu[ad] = p
	_muzik = AudioStreamPlayer.new()
	_muzik.stream = load("res://assets/ses/muzik.ogg")
	(_muzik.stream as AudioStreamOggVorbis).loop = true
	_muzik.volume_db = -60.0
	add_child(_muzik)
	for ad in EFEKT:
		_ornek[ad] = load(YOL % ad)
	for i in KANAL:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_kanal.append(p)
	for g in sim.gemiler:
		_durum[g.no] = g.durum
	sim.olay.connect(_olay)
	sim.satildi.connect(func(_s: Dictionary) -> void: cal("para", -4.0))
	sim.kepce_bosaldi.connect(func(n: int, _v: int) -> void: cal("kepce", _uzak(dunya.rihtim_yeri(n))))
	sim.seviye_atladi.connect(func(_sv: int, _o: float) -> void:
		cal("seviye")
		titre(70, 0.8))
	sim.insaat_bitti.connect(func(_id: String) -> void:
		cal("insaat")
		titre(30, 0.6))
	dunya.simsek_cakti.connect(func() -> void:
		get_tree().create_timer(randf_range(0.5, 1.8)).timeout.connect(cal.bind("gok", randf_range(-6.0, 0.0))))
	dunya.fisek_patladi.connect(cal.bind("patlama"))
	sim.bildirim.connect(func(_k: String, _a: Array, tur: String) -> void:
		if tur == "kotu":
			cal("uyari")
			titre(45, 0.7))
	if arayuz.dukkan:
		arayuz.dukkan.odul_verildi.connect(func(_t2: String, _x: float) -> void: cal("odul"))
		arayuz.dukkan.urun_verildi.connect(func(_i: String, _x: float) -> void: cal("odul"))
	sim.gorev.tamamlandi.connect(func(_g: Dictionary) -> void: cal("iyi"))
	get_tree().node_added.connect(_dugme)
	for b in arayuz.find_children("*", "BaseButton", true, false):
		_dugme(b)


func _dugme(n: Node) -> void:
	if n is BaseButton and not n.pressed.is_connected(_dokundu):
		n.pressed.connect(_dokundu)


func _dokundu() -> void:
	cal("dokun")
	titre(8, 0.35)


static func titresir() -> bool:
	return OS.get_name() == "iOS"


func titre(ms: int, guc: float) -> void:
	if titresim and titresir() and not sim.uzakta:
		Input.vibrate_handheld(ms, guc)


func _olay(ad: String, _m: float) -> void:
	match ad:
		"tren_cikti":
			cal("tren")
		"kutu_indirildi", "ihrac_yuklendi":
			cal("kutu", _uzak(dunya.rihtim_yeri(2)))
		"gunluk_gorev", "hafta_gemisi":
			cal("iyi")
		"sizinti", "yanlis_vana", "yanlis_istif", "olay_basladi":
			cal("uyari")


## Kameradan uzaktaki is daha kisik duyulur.
func _uzak(yer: Vector3) -> float:
	var k: LimanKamera = dunya.kamera
	var u := Vector2(k.hedef.x - yer.x, k.hedef.z - yer.z).length() / maxf(k.uzaklik, 1.0)
	return -clampf((k.uzaklik - 350.0) * 0.010, 0.0, 10.0) - clampf((u - 0.12) * 34.0, 0.0, 20.0)


func cal(ad: String, ek := 0.0) -> void:
	if not efekt or sim.uzakta or not is_inside_tree() or (arayuz.menude() and ad != "dokun" and not arayuz.acilista):
		return
	var e: Array = EFEKT[ad]
	if ek <= -24.0 or _t - _son.get(ad, -100.0) < e[1]:
		return
	var p: AudioStreamPlayer = null
	for q in _kanal:
		if not q.playing:
			p = q
			break
	if p == null:
		return
	_son[ad] = _t
	calan[ad] = calan.get(ad, 0) + 1
	p.stream = _ornek[ad]
	p.volume_db = e[0] + ek
	p.pitch_scale = randf_range(0.96, 1.04) if ad in ["kepce", "kutu", "marti", "romorkor", "gemi", "gemi_iki"] else 1.0
	p.play()


## dt duvar suresi, sdt oyun suresi (duraklatilinca 0).
func guncelle(dt: float, sdt: float) -> void:
	_t += dt
	var k: LimanKamera = dunya.kamera
	var yakin := clampf(1.0 - (k.uzaklik - 250.0) / 900.0, 0.0, 1.0)
	var gece := sim.gun_saati() < 6.0 or sim.gun_saati() > 20.5
	_dongu_ayar("deniz", 0.18 + 0.14 * sim.ruzgar, dt)
	_dongu_ayar("ruzgar", 0.5 * clampf((sim.ruzgar - 0.45) / 0.5, 0.0, 1.0) + (0.25 if sim.olaylar.firtina else 0.0) + ({"kar": 0.15, "kum": 0.35}.get(Veri.yagis(), 0.0) as float) * sim.yagmur, dt)
	_dongu_ayar("gece", 0.10 if gece and sim.yagmur < 0.2 else 0.0, dt)
	_muzik_ayar(dt)
	_dongu_ayar("yagmur", 0.55 * sim.yagmur if Veri.yagis() == "yagmur" else 0.0, dt)
	_dongu_ayar("liman", (0.05 + 0.20 * yakin) if sdt > 0.0 else 0.0, dt)
	_marti -= dt
	if _marti <= 0.0:
		_marti = randf_range(9.0, 26.0)
		if ortam and not gece and sim.yagmur < 0.2:
			cal("marti", randf_range(-6.0, 0.0))
	# gemiler: girerken uzun duduk, yanasirken romorkor, ayrilirken iki duduk
	var yeni := {}
	for g in sim.gemiler:
		yeni[g.no] = g.durum
		if _durum.get(g.no, -1) == g.durum:
			continue
		match g.durum:
			Gemi.Durum.GIRIS:
				cal("gemi")
			Gemi.Durum.YANASMA:
				cal("romorkor")
			Gemi.Durum.AYRILMA:
				cal("gemi_iki")
	_durum = yeni


## Muzik cok kisiktir; menude biraz acilir, firtinada geri cekilir.
func _muzik_ayar(dt: float) -> void:
	var h := 0.0 if not muzik else (0.34 if arayuz.menude() else (0.12 if sim.olaylar.firtina else 0.22))
	var v := move_toward(db_to_linear(_muzik.volume_db), h, dt * 0.15)
	_muzik.volume_db = linear_to_db(maxf(v, 0.001))
	if v < 0.002:
		_muzik.stop()
	elif not _muzik.playing:
		_muzik.play()


func _dongu_ayar(ad: String, g: float, dt: float) -> void:
	var p: AudioStreamPlayer = _dongu[ad]
	var h := g if ortam else 0.0
	var v := move_toward(db_to_linear(p.volume_db) if p.playing else 0.0, h, dt * 0.35)
	if v < 0.002:
		if p.playing:
			p.stop()
		return
	p.volume_db = linear_to_db(v)
	if not p.playing:
		p.play(randf() * 4.0)
