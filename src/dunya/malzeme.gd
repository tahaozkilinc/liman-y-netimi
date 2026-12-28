class_name Malzeme
extends RefCounted
## Ortak malzemeler ve model yukleme yardimcilari.

static var _liman: ShaderMaterial
static var _agaclar := {}


## Liman degisince eski modeller bellekten birakilir.
static func bosalt() -> void:
	_agaclar.clear()


static func liman() -> ShaderMaterial:
	if _liman == null:
		_liman = ShaderMaterial.new()
		_liman.shader = load("res://shaders/liman.gdshader")
		_liman.set_shader_parameter("atlas", load("res://assets/dokular/atlas.png"))
		_liman.set_shader_parameter("detay", load("res://assets/dokular/zemin_detay.png"))
	return _liman


static func golgeli(ad: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/%s.gdshader" % ad)
	return m


static func mal(yuk: Dictionary) -> ShaderMaterial:
	var m := golgeli("mal")
	m.set_shader_parameter("atlas", load("res://assets/dokular/atlas.png"))
	mal_boya(m, yuk)
	return m


static func mal_boya(m: ShaderMaterial, yuk: Dictionary) -> void:
	m.set_shader_parameter("renk", yuk["renk_c"])
	m.set_shader_parameter("renk2", yuk["renk2_c"])


## GLB icindeki adlandirilmis aglari dondurur.
static func aglar(dosya: String) -> Dictionary:
	if _agaclar.has(dosya):
		return _agaclar[dosya]
	var s: Node = (load(Veri.kaynak("res://assets/modeller/%s.glb" % dosya)) as PackedScene).instantiate()
	var d := {}
	for n in s.find_children("*", "MeshInstance3D", true, false):
		d[String(n.name)] = (n as MeshInstance3D).mesh
	s.free()
	_agaclar[dosya] = d
	return d


static func ornek(ag: Mesh, ebeveyn: Node, malzeme: Material = null, golge := true) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = ag
	m.material_override = malzeme if malzeme else liman()
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if golge else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if ebeveyn:
		ebeveyn.add_child(m)
	return m


## Anahtar kareleri (oran, x, z, yaw) kubik enterpolasyonla ornekler.
static func poz(k: Array, p: float) -> Vector3:
	p = clampf(p, 0.0, 1.0)
	var i := 0
	while i < k.size() - 2 and p > k[i + 1][0]:
		i += 1
	var t0: float = k[i][0]
	var t1: float = k[i + 1][0]
	var u := (p - t0) / (t1 - t0)
	var c := Vector3.ZERO
	for e in 3:
		var a: float = k[i][e + 1]
		var b: float = k[i + 1][e + 1]
		var ma := 0.0
		var mb := 0.0
		if i > 0:
			ma = (b - k[i - 1][e + 1]) / (t1 - k[i - 1][0]) * (t1 - t0)
		else:
			ma = b - a
		if i < k.size() - 2:
			mb = (k[i + 2][e + 1] - a) / (k[i + 2][0] - t0) * (t1 - t0)
		else:
			mb = b - a
		var u2 := u * u
		var u3 := u2 * u
		c[e] = (2 * u3 - 3 * u2 + 1) * a + (u3 - 2 * u2 + u) * ma + (-2 * u3 + 3 * u2) * b + (u3 - u2) * mb
	return c
