class_name FabrikaGorsel
extends Node3D
## Yem fabrikasinin gelistirmeyle gelen parcalari ve bacalarinin buhari.

var _sim: LimanSim
var _ek: Array[MeshInstance3D] = []
var _buhar: Array[CPUParticles3D] = []
var _cuval: Array[MeshInstance3D] = []     ## paketleme bandinda yuruyen cuvallar
var _forklift: MeshInstance3D
var _t := 0.0


func kur(s: LimanSim) -> void:
	_sim = s
	var a := Malzeme.aglar("fabrika")
	for i in 3:
		var o := Malzeme.ornek(a["ek_%d" % i], self)
		o.visible = false
		_ek.append(o)
	var kule: Array = Veri.harita["fabrika"]["kule"]
	var ad := VincGorsel.pano_yap(self)
	ad.text = Tema.buyuk(TranslationServer.translate("BOLGE_KUZEY"))
	ad.font_size = 78
	ad.modulate = Color(0.16, 0.34, 0.22)
	ad.width = 380.0
	ad.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ad.line_spacing = -26.0
	ad.position = Vector3(kule[0], 29.3, kule[1] + 4.06)
	for i in 7:
		var c := Malzeme.ornek(a["cuval"], self)
		c.visible = false
		_cuval.append(c)
	_forklift = Malzeme.ornek(Malzeme.aglar("araclar")["forklift"], self)
	for y in Veri.harita["fabrika"]["baca"]:
		var p := VincGorsel.toz_yap(Color(0.93, 0.93, 0.91, 0.5), 16, 5.0)
		p.emission_sphere_radius = 0.5
		p.explosiveness = 0.0
		p.lifetime = 4.0
		p.gravity = Vector3(0.8, 0.8, 0.3)
		p.direction = Vector3.UP
		p.spread = 10.0
		p.initial_velocity_min = 2.2
		p.initial_velocity_max = 3.4
		p.damping_min = 0.2
		p.damping_max = 0.4
		add_child(p)
		p.position = Vector3(y[0], y[1], y[2])
		_buhar.append(p)


func gelisim(id: String, k: int, kutla: bool) -> void:
	if id == "fhat":
		_ek[0].visible = k > 0
		_ek[1].visible = k > 1
	else:
		_ek[2].visible = k > 0
	if kutla:
		var y: Array = _sim.gl.tanim[id]["yer"]
		VincGorsel.kutla(self, Vector3(y[0], 12, y[2]), 22.0)


func guncelle(dt: float) -> void:
	var h: Dictionary = Veri.harita["fabrika"]
	if _sim.fabrika.hiz > 0.2:
		_t += dt
	for i in _cuval.size():
		var c := _cuval[i]
		c.visible = _ek[2].visible
		c.position = Vector3(h["kule"][0] - 39.6, 1.07, h["kule"][1] - 3.6 + fposmod(_t * 1.1 + i * 2.8, 19.6))
	# forklift ambar onunde gidip gelir; donusu uclarda yumusar
	var u := fposmod(_t / 26.0, 1.0)
	var git := u < 0.5
	var k := smoothstep(0.06, 0.94, fposmod(u * 2.0, 1.0))
	var x0: float = h["kule"][0] - 36.0
	_forklift.position = Vector3(lerpf(x0, x0 + 34.0, k if git else 1.0 - k), 0.02, h["kule"][1] + (22.4 if git else 20.9))
	_forklift.rotation.y = lerp_angle(_forklift.rotation.y, PI / 2 if git else -PI / 2, 1.0 - exp(-dt * 3.0))
	for p in _buhar:
		p.emitting = dt > 0.0 and _sim.fabrika.hiz > 0.2
