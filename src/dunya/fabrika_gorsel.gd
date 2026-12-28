class_name FabrikaGorsel
extends Node3D
## Yem fabrikasinin gelistirmeyle gelen parcalari ve bacalarinin buhari.

var _sim: LimanSim
var _ek: Array[MeshInstance3D] = []
var _buhar: Array[CPUParticles3D] = []


func kur(s: LimanSim) -> void:
	_sim = s
	var a := Malzeme.aglar("fabrika")
	for i in 3:
		var o := Malzeme.ornek(a["ek_%d" % i], self)
		o.visible = false
		_ek.append(o)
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
	for p in _buhar:
		p.emitting = dt > 0.0 and _sim.fabrika.hiz > 0.2
