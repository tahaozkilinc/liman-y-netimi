class_name CalismaGorsel
extends Node3D
## Bir gelistirme yapilirken o yerde gorunen calisma: yerde donen kesikli halka, toz ve kaynak kivilcimi.
## Is bitince parlak bir patlama ve genisleyen halka ile kapanir.

var _halka: MeshInstance3D
var _m: StandardMaterial3D
var _toz: CPUParticles3D
var _kiv: Array[CPUParticles3D] = []
var _t := 0.0
var _kiv_t := 0.2
var _en := 8.0
var _biten := -1.0


func kur(yer: Vector3, en: float) -> void:
	position = Vector3(yer.x, 0.4, yer.z)
	_en = en
	_m = StandardMaterial3D.new()
	_m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_m.vertex_color_use_as_albedo = true
	_m.cull_mode = BaseMaterial3D.CULL_DISABLED
	_m.no_depth_test = true
	_halka = MeshInstance3D.new()
	_halka.mesh = _halka_agi()
	_halka.material_override = _m
	_halka.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_halka)
	_toz = VincGorsel.toz_yap(Color(0.84, 0.77, 0.64, 0.30), 14, 5.0)
	_toz.explosiveness = 0.0
	_toz.emission_sphere_radius = en * 0.6
	add_child(_toz)
	_toz.emitting = true
	for i in 2:
		var k := InsaatGorsel.kivilcim()
		add_child(k)
		_kiv.append(k)


## Sari siyah kesikli halka: birim yaricap.
static func _halka_agi() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 48:
		st.set_color(Color(1.0, 0.76, 0.16, 0.95) if i % 4 < 2 else Color(0.08, 0.09, 0.11, 0.55))
		var a := TAU * i / 48.0
		var b := TAU * (i + 1) / 48.0
		var q := [Vector3(cos(a), 0, sin(a)), Vector3(cos(b), 0, sin(b))]
		for v: Vector3 in [q[0], q[1], q[1] * 0.86, q[0], q[1] * 0.86, q[0] * 0.86]:
			st.add_vertex(v)
	return st.commit()


func bitir() -> void:
	_biten = 0.0
	_toz.emitting = false
	for r: Color in [Color(1.0, 0.86, 0.35), Color(0.55, 1.0, 0.65)]:
		var p := VincGorsel.isilti_yap(r, 34, 1.8)
		p.one_shot = true
		p.explosiveness = 1.0
		p.lifetime = 1.4
		p.emission_sphere_radius = _en * 0.4
		p.direction = Vector3.UP
		p.spread = 55.0
		p.initial_velocity_min = 9.0
		p.initial_velocity_max = 20.0
		p.gravity = Vector3(0, -15, 0)
		p.position.y = 4.0
		add_child(p)
		p.emitting = true


func guncelle(dt: float) -> void:
	_t += dt
	if _biten >= 0.0:
		_biten += dt
		_halka.scale = Vector3.ONE * _en * (1.0 + _biten * 1.4)
		_m.albedo_color = Color(0.7, 1.0, 0.75, clampf(1.0 - _biten / 0.9, 0.0, 1.0))
		if _biten > 1.8:
			queue_free()
		return
	_halka.rotation.y = _t * 0.7
	_halka.scale = Vector3.ONE * _en * (1.0 + 0.04 * sin(_t * 4.0))
	_kiv_t -= dt
	if _kiv_t <= 0.0:
		_kiv_t = randf_range(0.25, 0.7)
		var k: CPUParticles3D = _kiv[randi() % 2]
		if not k.emitting:
			k.position = Vector3(randf_range(-0.6, 0.6) * _en, randf_range(1.5, 7.0), randf_range(-0.6, 0.6) * _en)
			k.restart()
