class_name GemiGorsel
extends Node3D
## Bir geminin 3D gorunumu: govde, ambar kapaklari, azalan yuk, dumen izi.

const ACIK_ACI := deg_to_rad(84.0)

var gemi: Gemi
var saha: KonteynerSahasi
var _harita: Dictionary
var _kapak: Array = []
var _yuk: Array[MeshInstance3D] = []
var _seviye: PackedFloat32Array = [1, 1, 1]
var _iz: DumenIzi
var _ad: Label3D
var _onceki := Vector3.ZERO
var _t := 0.0
var yari := Vector2(8.4, 49.0)  ## yari en, yari boy
var _kutu: Array = []
var _kutu_iz := -1
var _giris := -1.0            ## yumusatilmis giris yolu orani


func kur(g: Gemi, harita: Dictionary, yuk: Dictionary) -> void:
	gemi = g
	_harita = harita
	var a := Malzeme.aglar(g.model)
	Malzeme.ornek(a["govde"], self)
	if g.konteyner():
		yari = Vector2(10.5, 61.0)
		_kutu = KonteynerGorsel.takim(self, 90)
	elif g.sivi():
		yari = Vector2(10.0, 61.0)
	var mm := Malzeme.mal(yuk)
	for i in (3 if g.dokme() else 0):
		var z: float = harita["ambar_z"][i]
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
	_iz = DumenIzi.new()
	add_child(_iz)
	_iz.kur(34 if g.dokme() else 42, 95)
	_iz.position = Vector3(0, 0.12, 5.0 - yari.y)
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
		l.position = Vector3(s * (yari.x - 0.13), 3.6 if not g.konteyner() else 2.2, 6)
		l.rotation.y = s * PI / 2
		add_child(l)
		if g.konteyner():
			# bordada tasiyicinin uydurma markasi, bas tarafta geminin adi
			var m: Label3D = l.duplicate()
			m.text = KonteynerGorsel.MARKA[g.no % KonteynerGorsel.MARKA.size()].to_upper()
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
	return position.y + lerpf(-3.2, 5.6, _seviye[i])


func ambar_dunya(i: int) -> Vector3:
	return to_global(Vector3(0, 6, _harita["ambar_z"][i]))


func _poz_uygula(dt: float, ilk := false) -> void:
	var y: Dictionary = _harita["gemi_yollari"]
	var p := gemi.ilerleme()
	var q := Vector3.ZERO
	var r := maxi(gemi.rihtim, 0)
	var ek := "_k" if gemi.konteyner() else ("_s" if gemi.sivi() else "")      # her tur geminin demir yeri ayridir
	match gemi.durum:
		Gemi.Durum.GIRIS:
			var h := 1.0 - pow(1.0 - p, 1.7)
			_giris = h if _giris < 0.0 else lerpf(_giris, h, 1.0 - exp(-dt * 0.9))
			q = Malzeme.poz(y["giris" + ek], _giris)
		Gemi.Durum.DEMIR:
			_giris = 1.0 if _giris < 0.0 else lerpf(_giris, 1.0, 1.0 - exp(-dt * 0.9))
			q = Malzeme.poz(y["giris" + ek], _giris)
			q.z += sin(_t * 0.13) * 1.6
		Gemi.Durum.YANASMA:
			q = Malzeme.poz(y["yanasma"][r], smoothstep(0.0, 1.0, p) * 0.5 + p * 0.5)
			q.z += sin(_t * 0.13) * 1.6 * (1.0 - smoothstep(0.0, 0.1, p))
		Gemi.Durum.AYRILMA:
			q = Malzeme.poz(y["terk" + ek] if gemi.kacti else y["ayrilma"][r], pow(p, 1.35))
		_:
			q = Malzeme.poz(y["yanasma"][r], 1.0)
	var draft := 1.0 if gemi.konteyner() else lerpf(1.75, 0.15, gemi.oran())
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
		var k: float = gemi.kapak[i]
		_yuk[i].visible = gemi.ambar[i] > 0.0 and k > 0.02
		_yuk[i].position.y = lerpf(-3.2, 5.6, _seviye[i])
		_yuk[i].scale.y = lerpf(0.35, 1.0, _seviye[i])
		var a := ACIK_ACI * smoothstep(0.0, 1.0, k)
		for c in _kapak[i]:
			c[0].rotation.x = -a
			c[1].rotation.x = 2.0 * a
