class_name GemiGorsel
extends Node3D
## Bir geminin 3D gorunumu: govde, ambar kapaklari, azalan yuk, dumen izi.

const ACIK_ACI := deg_to_rad(84.0)
const DEV_AGIZ := 6.75

var gemi: Gemi
var saha: KonteynerSahasi
var _harita: Dictionary
var _kapak: Array = []
var _yuk: Array[MeshInstance3D] = []
var _seviye: PackedFloat32Array = [1, 1, 1]
var _iz: DumenIzi
var _duman: CPUParticles3D
var _dev_kapak: Array[MeshInstance3D] = []
var _ad: Label3D
var _az: Array = []           ## ambarlarin gemi boyunca yeri
var _onceki := Vector3.ZERO
var _t := 0.0
var yari := Vector2(8.4, 49.0)  ## yari en, yari boy
var _kutu: Array = []
var _kutu_iz := -1
var _giris := -1.0            ## yumusatilmis giris yolu orani


func kur(g: Gemi, harita: Dictionary, yuk: Dictionary) -> void:
	gemi = g
	_harita = harita
	var a := Malzeme.aglar(g.model if not g.konteyner() else "gemi_kont_%d" % g.hat())
	Malzeme.ornek(a["govde"], self)
	if g.konteyner():
		yari = Vector2(10.5, 61.0)
		_kutu = KonteynerGorsel.takim(self, 90)
	elif g.sivi():
		yari = Vector2(10.0, 61.0)
	elif g.dev():
		yari = Vector2(13.6, 82.5)
	else:
		yari = [Vector2(7.4, 29.0), Vector2(8.0, 39.0), Vector2(8.4, 49.0)][g.ambar_say() - 1]
	_az = g.ambar_yeri(harita["ambar_z"])
	var mm := Malzeme.mal(yuk)
	for i in (3 if g.dokme() else 0):
		if g.ambar_ilk[i] <= 0.0:
			_kapak.append([])
			_yuk.append(null)
			continue
		var z: float = _az[i]
		var cift := []
		for s in 2:
			var kok := Node3D.new()
			add_child(kok)
			kok.position = Vector3(0, 7.5, z + (-7.0 if s == 0 else 7.0))
			kok.rotation.y = 0.0 if s == 0 else PI
			var p1 := Node3D.new()
			kok.add_child(p1)
			Malzeme.ornek(a["kapak"], p1)
			var p2 := Node3D.new()
			p1.add_child(p2)
			p2.position.z = 3.5
			Malzeme.ornek(a["kapak"], p2)
			cift.append([p1, p2])
		_kapak.append(cift)
		var y := Malzeme.ornek(Malzeme.aglar("yukler")["ambar"], self, mm, false)
		y.position = Vector3(0, 0, z)
		_yuk.append(y)
	for i in (3 if g.dev() else 0):
		for s in [1.0, -1.0]:
			# her ambarin iki agzi vardir; yarim kapaklar yanlara kayar
			var z: float = harita["derin"]["ambar_z"][i] + s * DEV_AGIZ
			var y := Malzeme.ornek(Malzeme.aglar("derin")["ambar"], self, mm, false)
			y.position.z = z
			_yuk.append(y)
			for t in 2:
				var k := Malzeme.ornek(a["kapak"], self)
				k.position = Vector3(0, 11.2, z)
				k.rotation.y = PI * t
				_dev_kapak.append(k)
	_iz = DumenIzi.new()
	add_child(_iz)
	_iz.kur(yari.x * 4.0 if g.dokme() else (54 if g.dev() else 42), 95)
	_iz.position = Vector3(0, 0.12, 5.0 - yari.y)
	_duman = VincGorsel.toz_yap(Color(0.30, 0.31, 0.34, 0.75), 20, 6.5)
	_duman.emission_sphere_radius = 0.6
	_duman.explosiveness = 0.0
	_duman.lifetime = 4.5
	_duman.gravity = Vector3(0.9, 0.7, 0.4)
	_duman.direction = Vector3.UP
	_duman.spread = 14.0
	_duman.initial_velocity_min = 2.5
	_duman.initial_velocity_max = 4.0
	_duman.damping_min = 0.2
	_duman.damping_max = 0.4
	_duman.scale_amount_max = 1.8
	add_child(_duman)
	_duman.position = Vector3(0, 24.8, -65.2) if g.dev() else (Vector3(0, 20.0, -53.5) if g.konteyner() else (Vector3(0, 18.5, -52.7) if g.sivi() else Vector3(0, 15.2 if g.ambar_say() > 1 else 12.3, 6.3 - yari.y)))
	for s in [1, -1]:
		var l := Label3D.new()
		l.text = g.ad.replace("MV ", "").to_upper()
		l.font = load("res://assets/fontlar/RobotoCondensed-Bold.ttf")
		l.font_size = 96
		l.pixel_size = 0.021
		l.modulate = Color(0.95, 0.94, 0.9)
		l.outline_size = 0
		l.shaded = true
		l.double_sided = false
		l.position = Vector3(s * (yari.x - 0.13), (7.6 if g.dev() else 3.6) if not g.konteyner() else 2.2, 6)
		l.rotation.y = s * PI / 2
		add_child(l)
		if g.konteyner():
			# bordada tasiyicinin uydurma markasi, bas tarafta geminin adi
			var m: Label3D = l.duplicate()
			m.text = KonteynerGorsel.MARKA[g.hat()].to_upper()
			m.font_size = 160
			m.pixel_size = 0.024
			m.position.z = -8.0
			add_child(m)
			l.position.z = 40.0
			l.pixel_size = 0.013
	_poz_uygula(0.0, true)


## Tankerin boru agizlarinin dunya yeri (rihtim tarafi); i: 0..2.
func boru_agzi(i: int) -> Vector3:
	return to_global(Vector3(9.0, 8.6, 1.0 + 3.0 * i))


## Ambar yuk yuzeyinin dunya yuksekligi.
func yuk_y(i: int) -> float:
	if gemi.dev():
		return position.y + lerpf(3.0, 9.6, _seviye[i])
	return position.y + lerpf(-3.2, 5.6, _seviye[i])


func ambar_dunya(i: int) -> Vector3:
	return to_global(Vector3(0, 6, _az[i]))


func _ek() -> String:
	return "_d" if gemi.dev() else "_k" if gemi.konteyner() else ("_s" if gemi.sivi() else "")


## Durumun p aninda geminin yeri: (x, z, yon derece).
func durak(durum: Gemi.Durum, p: float) -> Vector3:
	var y: Dictionary = _harita["gemi_yollari"]
	var r := maxi(gemi.rihtim, 0)
	var ek := _ek()      # her tur geminin demir yeri ayridir
	var q := Vector3.ZERO
	match durum:
		Gemi.Durum.GIRIS:
			q = Malzeme.poz(y["giris" + ek], _giris)
		Gemi.Durum.DEMIR:
			q = Malzeme.poz(y["giris" + ek], _giris)
			q.z += sin(_t * 0.13) * 1.6
		Gemi.Durum.YANASMA:
			q = Malzeme.poz(y["yanasma"][r], smoothstep(0.0, 1.0, p) * 0.5 + p * 0.5)
			q.z += sin(_t * 0.13) * 1.6 * (1.0 - smoothstep(0.0, 0.1, p))
		Gemi.Durum.AYRILMA:
			q = Malzeme.poz(y["terk" + ek] if gemi.kacti else y["ayrilma"][r], Gemi.ayrilma_yolu(p))
		_:
			q = Malzeme.poz(y["yanasma"][r], 1.0)
	return q


func simdi() -> Vector3:
	return Vector3(position.x, position.z, rad_to_deg(rotation.y))


## Manevradaki geminin sn saniye sonraki yeri.
func ileride(sn: float) -> Vector3:
	if gemi.durum == Gemi.Durum.GIRIS:
		return Malzeme.poz(_harita["gemi_yollari"]["giris" + _ek()], maxf(1.0 - pow(1.0 - minf((gemi.t + sn) / maxf(gemi.sure, 0.001), 1.0), 1.7), _giris))
	return durak(gemi.durum, minf((gemi.t + sn) / maxf(gemi.sure, 0.001), 1.0))


func _poz_uygula(dt: float, ilk := false) -> void:
	var p := gemi.ilerleme()
	if gemi.durum in [Gemi.Durum.GIRIS, Gemi.Durum.DEMIR]:
		var h := 1.0 - pow(1.0 - p, 1.7) if gemi.durum == Gemi.Durum.GIRIS else 1.0
		_giris = h if _giris < 0.0 else lerpf(_giris, h, 1.0 - exp(-dt * 0.9))
	var q := durak(gemi.durum, p)
	var draft := 1.0 if gemi.konteyner() else lerpf(2.6 if gemi.dev() else 1.75, 0.15, 1.0 - gemi.oran() if gemi.yukle else gemi.oran())
	var su: float = _harita["su_y"]
	position = Vector3(q.x, su - draft + sin(_t * 0.55) * 0.09, q.y)
	rotation = Vector3(sin(_t * 0.42) * 0.0035, deg_to_rad(q.z), sin(_t * 0.6) * 0.006)
	_iz.position.y = draft + 0.12
	if ilk:
		_onceki = position
	elif dt > 0.0:
		var h := Vector2(position.x - _onceki.x, position.z - _onceki.z).length() / dt
		_iz.guncelle(h if gemi.durum != Gemi.Durum.YANASMA else h * 0.3, dt)
		_onceki = position


func guncelle(dt: float, sim_dt: float) -> void:
	_t += dt
	_poz_uygula(sim_dt)
	# makine calisirken baca tuter
	_duman.emitting = sim_dt > 0.0 and gemi.durum in [Gemi.Durum.GIRIS, Gemi.Durum.YANASMA, Gemi.Durum.AYRILMA]
	if gemi.konteyner():
		var iz := gemi.kutular.size() * 1000 + gemi.yuklenen.size()
		if iz != _kutu_iz:
			_kutu_iz = iz
			var l := []
			for q in gemi.kutular + gemi.yuklenen:
				l.append([q, Transform3D(Basis(Vector3.UP, PI / 2), saha.gemi_yuva(q["yuva"]))])
			KonteynerGorsel.doldur(_kutu, l)
		return
	if gemi.sivi():
		return
	for i in 3:
		var h := gemi.ambar[i] / maxf(gemi.ambar_ilk[i], 1.0)
		_seviye[i] = lerpf(_seviye[i], h, 1.0 - exp(-sim_dt * 3.5))
		if gemi.dev():
			for j in 2:
				var y := _yuk[i * 2 + j]
				y.visible = gemi.ambar[i] > 0.0 and gemi.kapak[i] > 0.02
				y.position.y = lerpf(3.0, 9.6, _seviye[i])
				for t in 2:
					_dev_kapak[i * 4 + j * 2 + t].position.x = (1.0 if t == 0 else -1.0) * smoothstep(0.0, 1.0, gemi.kapak[i]) * 7.9
			continue
		if _yuk[i] == null:
			continue
		var k: float = gemi.kapak[i]
		_yuk[i].visible = gemi.ambar[i] > 0.0 and k > 0.02
		_yuk[i].position.y = lerpf(-3.2, 5.6, _seviye[i])
		_yuk[i].scale.y = lerpf(0.35, 1.0, _seviye[i])
		var a := ACIK_ACI * smoothstep(0.0, 1.0, k)
		for c in _kapak[i]:
			c[0].rotation.x = -a
			c[1].rotation.x = 2.0 * a
