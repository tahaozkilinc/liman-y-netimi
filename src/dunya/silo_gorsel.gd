class_name SiloGorsel
extends Node3D
## Silolar (tek tek kurulur), seviye camlari ve kamyon dolum akintilari.

var _silo: Array[MeshInstance3D] = []
var _dolgu: Array[MeshInstance3D] = []
var _dm: Array[ShaderMaterial] = []
var _seviye: PackedFloat32Array = []
var _agiz: Array[Node3D] = []
var _akan: Array[MeshInstance3D] = []
var _am: Array[ShaderMaterial] = []
var _toz: Array[CPUParticles3D] = []
var _h: Dictionary


## k. kurulan silonun x yeri; 0 kuleye en yakin olandir.
static func silo_x(h: Dictionary, k: int) -> float:
	var s: Dictionary = h["silo"]
	return s["x"] + (s["sutun"] / 2.0 - 0.5 - k) * s["ara"]


func kur(h: Dictionary) -> void:
	_h = h["silo"]
	var ag := Malzeme.aglar("silolar")
	var zf: float = _h["z"] + _h["ara"] / 2.0 + _h["yaricap"]
	for i in int(_h["sutun"]):
		var x := silo_x(h, i)
		var g := Malzeme.ornek(ag["silo_%d" % i], self)
		g.position = Vector3(x, 0, _h["z"])
		_silo.append(g)
		var no := VincGorsel.pano_yap(g)
		no.text = str(i + 1)
		no.font_size = 96
		no.position = Vector3(-3.6, 20.75, zf - float(_h["z"]) - 0.9)
		var b := BoxMesh.new()
		b.size = Vector3(1.7, 1, 0.2)
		var m := Malzeme.golgeli("mal")
		m.set_shader_parameter("atlas", load("res://assets/dokular/atlas.png"))
		_dm.append(m)
		var o := Malzeme.ornek(b, self, m, false)
		o.position = Vector3(x, 0, zf + 0.18)
		_dolgu.append(o)
		_seviye.append(0.0)
	# limanin adi asansor kulesinde
	for q: Array in [[Vector3(4.9, 39.0, 0), 90.0], [Vector3(0, 39.0, 5.7), 0.0]]:
		var ad := VincGorsel.pano_yap(self)
		ad.text = Tema.buyuk(TranslationServer.translate(Veri.liman_bilgi["ad"]))
		ad.width = 500.0
		ad.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		ad.line_spacing = -30.0
		ad.font_size = 84
		ad.position = Vector3(silo_x(h, 0) + float(_h["ara"]) / 2.0 + 5.2, 0, _h["z"]) + q[0]
		ad.rotation_degrees.y = q[1]
	var ek := Malzeme.aglar("ekler")
	var dolum: Array = h["kamyon_yolu"]["dolum"] + h["kamyon_yolu_2"]["dolum"]
	for i in dolum.size():
		var y := Vector3(dolum[i][0], 0, dolum[i][1])
		if i < 2:
			var g := Malzeme.ornek(ek["agiz_%d" % i], self)
			g.position = y
			_agiz.append(g)
		var m := Malzeme.golgeli("akan")
		m.set_shader_parameter("tane", load("res://assets/dokular/zemin_detay.png"))
		_am.append(m)
		var a := Malzeme.ornek(VincGorsel.akinti_agi(1.1), self, m, false)
		a.position = y + Vector3(0, 4.4, 0)
		_akan.append(a)
		var t := VincGorsel.toz_yap(Color(0.93, 0.87, 0.72, 0.22), 14, 2.8)
		t.explosiveness = 0.0
		t.emission_sphere_radius = 1.0
		t.position = y + Vector3(0, 3.6, 0)
		add_child(t)
		_toz.append(t)


func guncelle(sim: LimanSim, dt: float) -> void:
	var kap: float = Veri.ekipman["silo"]["kapasite"]
	var y0: float = _h["seviye_y"][0]
	var y1: float = _h["seviye_y"][1]
	var n := sim.silolar.size()
	for i in _dolgu.size():
		_silo[i].visible = i < n
		_dolgu[i].visible = false
		if i >= n:
			continue
		var s := sim.silolar[i]
		_seviye[i] = lerpf(_seviye[i], clampf(s["ton"] / kap, 0, 1), 1.0 - exp(-dt * 3.0))
		var b := maxf((y1 - y0) * _seviye[i], 0.01)
		_dolgu[i].visible = _seviye[i] > 0.003
		_dolgu[i].scale.y = b
		_dolgu[i].position.y = y0 + b / 2.0
		if s["yuk"] != "":
			Malzeme.mal_boya(_dm[i], Veri.yukler[s["yuk"]])
	for j in _akan.size():
		var k := sim.hatlar[0].dolumdaki(j) if j < 2 else sim.hatlar[1].dolumdaki(0)
		if j < 2:
			_agiz[j].visible = j < sim.hatlar[0].agiz
		elif k and sim.iskeleler[1].bunker <= 0.0:
			k = null
		_akan[j].visible = k != null
		_toz[j].emitting = k != null
		if k:
			var d := k.ton / float(Veri.ekipman["kamyon"]["kapasite"])
			_akan[j].scale.y = maxf(0.3, 4.4 - lerpf(1.4, 3.3, d))
			_am[j].set_shader_parameter("renk", Veri.yukler[k.yuk]["renk_c"])
