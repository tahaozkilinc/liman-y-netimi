class_name SiloGorsel
extends Node3D
## Silo seviye camlari ve kamyon dolum akintilari.

var _dolgu: Array[MeshInstance3D] = []
var _dm: Array[ShaderMaterial] = []
var _seviye: PackedFloat32Array = []
var _akan: Array[MeshInstance3D] = []
var _am: Array[ShaderMaterial] = []
var _toz: Array[CPUParticles3D] = []
var _h: Dictionary


func kur(h: Dictionary) -> void:
	_h = h["silo"]
	var n: int = _h["sutun"]
	var zf: float = _h["z"] + _h["ara"] / 2.0 + _h["yaricap"]
	for i in n:
		var x: float = _h["x"] + (i - (n - 1) / 2.0) * _h["ara"]
		var b := BoxMesh.new()
		b.size = Vector3(1.7, 1, 0.2)
		var m := Malzeme.golgeli("mal")
		m.set_shader_parameter("atlas", load("res://assets/dokular/atlas.png"))
		_dm.append(m)
		var o := Malzeme.ornek(b, self, m, false)
		o.position = Vector3(x, 0, zf + 0.18)
		_dolgu.append(o)
		_seviye.append(0.0)
	for x in h["kamyon_yolu"]["dolum_x"]:
		var m := Malzeme.golgeli("akan")
		m.set_shader_parameter("tane", load("res://assets/dokular/zemin_detay.png"))
		_am.append(m)
		var a := Malzeme.ornek(VincGorsel.akinti_agi(1.1), self, m, false)
		a.position = Vector3(x, 4.4, -160)
		_akan.append(a)
		var t := VincGorsel.toz_yap(Color(0.93, 0.87, 0.72, 0.22), 14, 2.8)
		t.explosiveness = 0.0
		t.emission_sphere_radius = 1.0
		t.position = Vector3(x, 3.6, -160)
		add_child(t)
		_toz.append(t)


func guncelle(sim: LimanSim, dt: float) -> void:
	var kap: float = Veri.ekipman["silo"]["kapasite"]
	var y0: float = _h["seviye_y"][0]
	var y1: float = _h["seviye_y"][1]
	for i in _dolgu.size():
		var s := sim.silolar[i]
		_seviye[i] = lerpf(_seviye[i], clampf(s["ton"] / kap, 0, 1), 1.0 - exp(-dt * 3.0))
		var b := maxf((y1 - y0) * _seviye[i], 0.01)
		_dolgu[i].visible = _seviye[i] > 0.003
		_dolgu[i].scale.y = b
		_dolgu[i].position.y = y0 + b / 2.0
		if s["yuk"] != "":
			Malzeme.mal_boya(_dm[i], Veri.yukler[s["yuk"]])
	for j in _akan.size():
		var k := sim.dolum_akiyor(j)
		_akan[j].visible = k != null
		_toz[j].emitting = k != null
		if k:
			var d := k.ton / float(Veri.ekipman["kamyon"]["kapasite"])
			_akan[j].scale.y = maxf(0.3, 4.4 - lerpf(1.4, 3.3, d))
			_am[j].set_shader_parameter("renk", Veri.yukler[k.yuk]["renk_c"])
