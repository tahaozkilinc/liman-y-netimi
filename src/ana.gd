extends Node
## Giris noktasi: benzetim, dunya ve arayuzu baglar; goruntu kalitesini ayarlar.

const AYAR := "user://ayarlar.cfg"

var sim: LimanSim
var dunya: Dunya
var arayuz: Arayuz
var hiz := 1.0

var _kademe := 0            ## otomatik kalite: 0 en iyi
var _olc_t := -3.0
var _olc_n := 0



func _ready() -> void:
	Engine.max_fps = 60
	sim = LimanSim.new(Veri)
	dunya = Dunya.new()
	add_child(dunya)
	dunya.kur(sim)
	arayuz = Arayuz.new()
	add_child(arayuz)
	arayuz.kur(sim, dunya)
	arayuz.hiz_degisti.connect(func(h: float) -> void: hiz = h)
	arayuz.yeniden_baslat.connect(func() -> void: get_tree().reload_current_scene())
	dunya.kamera.dokunuldu.connect(arayuz.dokun)
	arayuz.sec_birak()
	var c := ConfigFile.new()
	if c.load(AYAR) == OK:
		arayuz.kalite = c.get_value("goruntu", "kalite", "oto")
		arayuz.fps_sec(c.get_value("goruntu", "fps", false))
	arayuz.ayar_tazele()
	_kalite_uygula()
	arayuz.kalite_degisti.connect(_kalite_degisti)


func _process(dt: float) -> void:
	_olc(dt)
	dt = minf(dt, 0.1)
	var sdt := dt * hiz
	if sdt > 0.0:
		sim.ilerlet(sdt)
	dunya.guncelle(dt, sdt)
	arayuz.guncelle(dt)


func _notification(ne: int) -> void:
	if ne == NOTIFICATION_APPLICATION_RESUMED or ne == NOTIFICATION_APPLICATION_FOCUS_IN:
		_olc_t = -2.0
		_olc_n = 0
	elif ne == NOTIFICATION_WM_GO_BACK_REQUEST and arayuz:
		if not arayuz.geri():
			get_tree().quit()


# ------------------------------------------------------------------ goruntu kalitesi
func _kalite_degisti(k: String) -> void:
	_kademe = 0
	_olc_t = -1.0
	var c := ConfigFile.new()
	c.set_value("goruntu", "kalite", k)
	c.set_value("goruntu", "fps", arayuz.fps_goster)
	c.save(AYAR)
	_kalite_uygula()


## 3D goruntunun kisa kenari hedef piksele indirilir; arayuz her zaman tam cozunurluktedir.
func _kalite_uygula() -> void:
	var kisa := float(mini(get_window().size.x, get_window().size.y))
	var hedef: float = {"yuksek": 1440.0, "dusuk": 560.0}.get(arayuz.kalite, [900.0, 720.0, 600.0, 540.0][_kademe])
	var golge: bool = arayuz.kalite != "dusuk" and _kademe < 3
	dunya.kalite(golge, clampf(hedef / maxf(kisa, 1.0), 0.4, 1.0))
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
