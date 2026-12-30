class_name VincGorsel
extends Node3D
## Kepceli rihtim vinci: kopru, araba, halatlar, kepce, dokulen mal, bunker.

var no := 0                    ## ayni rihtimdaki kacinci vinc
var _govde: MeshInstance3D
var _pano: Array[Label3D] = []
var _h: Dictionary
var _araba: Node3D
var _kepce: Node3D
var _yarim: Array[MeshInstance3D] = []
var _halat: Array[MeshInstance3D] = []
var _yuk: MeshInstance3D
var _bunker: MeshInstance3D
var _akan: MeshInstance3D
var _toz: CPUParticles3D
var _mal: ShaderMaterial
var _akan_m: ShaderMaterial
var _acik := 0.0
var _x := 0.0
var _y := 21.0
var _z_ek := 0.0
var _seviye := 0.0
var _boya := ""


func kur(h: Dictionary, yuk: Dictionary) -> void:
	_h = h["vinc"]
	position.x = _h["kenar_x"]
	var a := Malzeme.aglar("vinc")
	_govde = Malzeme.ornek(a["govde_0"], self)
	for i in 2:
		_pano.append(pano_yap(self))
	_araba = Node3D.new()
	add_child(_araba)
	_araba.position.y = _h["araba_y"]
	Malzeme.ornek(a["araba"], _araba)
	_kepce = Node3D.new()
	add_child(_kepce)
	Malzeme.ornek(a["kepce_ust"], _kepce)
	for s in 2:
		var m := Malzeme.ornek(a["kepce_yarim"], _kepce)
		m.rotation_order = EULER_ORDER_YXZ
		_yarim.append(m)
	_mal = Malzeme.mal(yuk)
	_yuk = Malzeme.ornek(Malzeme.aglar("yukler")["kepce"], _kepce, _mal)
	_yuk.position.y = -0.7
	var ip := BoxMesh.new()
	ip.size = Vector3(0.12, 1, 0.12)
	var ipm := StandardMaterial3D.new()
	ipm.albedo_color = Color(0.12, 0.12, 0.13)
	for i in 4:
		var m := Malzeme.ornek(ip, self, ipm, false)
		_halat.append(m)
	_bunker = Malzeme.ornek(Malzeme.aglar("yukler")["bunker"], self, _mal, false)
	_bunker.position = Vector3(_h["bunker_x"], 6, 0)
	_akan_m = Malzeme.golgeli("akan")
	_akan_m.set_shader_parameter("tane", load("res://assets/dokular/zemin_detay.png"))
	_akan = Malzeme.ornek(akinti_agi(2.4), self, _akan_m, false)
	_toz = toz_yap(Color(0.93, 0.86, 0.70, 0.34), 26, 4.2)
	add_child(_toz)
	_toz.position = Vector3(_h["bunker_x"], 15.2, 0)
	boya("", yuk)


## Gelistirme kademesine gore govdeyi degistirir; makine dairesine seviye yazar.
func gelisim(kademe: int, sv: int) -> void:
	_govde.mesh = Malzeme.aglar("vinc")["govde_%d" % kademe]
	var x: float = [-25.0, -30.0, -33.0][kademe]
	for i in 2:
		_pano[i].text = TranslationServer.translate("SV").to_upper() + " %d" % sv
		_pano[i].modulate = [Color(0.25, 0.27, 0.3), Color(0.10, 0.32, 0.55), Color.WHITE][kademe]
		_pano[i].position = Vector3(x, 30.0, 3.78) if i == 0 else Vector3(x + 5.58, 30.0, 0)
		_pano[i].rotation.y = 0.0 if i == 0 else PI / 2


static func pano_yap(kok: Node3D) -> Label3D:
	var l := Label3D.new()
	l.font = Tema.kalin()
	l.font_size = 110
	l.pixel_size = 0.021
	l.outline_size = 0
	l.double_sided = false
	l.shaded = true
	kok.add_child(l)
	return l


## Gelistirme alininca yapi kisa sure parlar ve buyuyup oturur.
static func kutla(n: Node3D, yer: Vector3, boy: float, dunyada := false) -> void:
	var p := toz_yap(Color(1.0, 0.86, 0.35, 0.75), 46, 2.6)
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(boy * 0.4, boy * 0.5, boy * 0.4)
	p.explosiveness = 0.85
	p.one_shot = true
	p.top_level = true
	n.add_child(p)
	p.position = yer if dunyada else Veri.yer(yer)
	p.emitting = true
	n.get_tree().create_timer(3.5).timeout.connect(p.queue_free)
	var t := n.create_tween()
	t.tween_property(n, "scale", Vector3.ONE * 1.07, 0.22).set_ease(Tween.EASE_OUT)
	t.tween_property(n, "scale", Vector3.ONE, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


static func akinti_agi(w: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for r in [0.0, PI / 2]:
		var d := Vector3(cos(r), 0, sin(r)) * w * 0.5
		for q in [[-1, 0, 0, 0], [1, 0, 1, 0], [1, -1, 1, 1], [-1, 0, 0, 0], [1, -1, 1, 1], [-1, -1, 0, 1]]:
			st.set_uv(Vector2(q[2], q[3]))
			st.add_vertex(d * q[0] + Vector3(0, q[1], 0))
	return st.commit()


## Kendisi parlayan parcaciklar (kivilcim, havai fisek): gece de gorunur.
static func isilti_yap(renk: Color, adet: int, boy: float) -> CPUParticles3D:
	var p := toz_yap(renk, adet, boy)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	m.albedo_color = renk
	m.albedo_texture = load("res://assets/dokular/hale.png")
	(p.mesh as QuadMesh).material = m
	return p


static func toz_yap(renk: Color, adet: int, boy: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(boy, boy)
	var m := Malzeme.golgeli("toz")
	m.set_shader_parameter("hale", load("res://assets/dokular/hale.png"))
	m.set_shader_parameter("renk", renk)
	q.material = m
	p.mesh = q
	p.amount = adet
	p.lifetime = 2.4
	p.emitting = false
	p.explosiveness = 0.25
	p.randomness = 0.6
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 2.2
	p.direction = Vector3(0.4, 1, 0.3)
	p.spread = 60
	p.initial_velocity_min = 1.0
	p.initial_velocity_max = 3.2
	p.gravity = Vector3(0.8, 0.25, 0.5)
	p.damping_min = 0.8
	p.damping_max = 1.6
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.3
	var e := Curve.new()
	e.add_point(Vector2(0, 0.35))
	e.add_point(Vector2(1, 1.0))
	p.scale_amount_curve = e
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 0.9))
	g.set_color(1, Color(1, 1, 1, 0.0))
	p.color_ramp = g
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p


func boya(id: String, yuk: Dictionary) -> void:
	if id == _boya and id != "":
		return
	_boya = id
	Malzeme.mal_boya(_mal, yuk)
	_akan_m.set_shader_parameter("renk", yuk["renk_c"])


func tozlan() -> void:
	_toz.restart()
	_toz.emitting = true
	var t := get_tree().create_timer(0.7)
	t.timeout.connect(func() -> void: _toz.emitting = false)


func kepce_yeri() -> Vector3:
	return _kepce.global_position


func guncelle(isk: Iskele, gemi: GemiGorsel, dt: float) -> void:
	var v := isk.vincler[no]
	var bx: float = _h["bunker_x"]
	var ust: float = _h["kepce_ust_y"]
	var c := v.cevrim
	var gx := 9.2 + sin(c * 2.4) * 2.5
	var hedef_ek := sin(c * 1.7 + 0.6) * (3.4 if isk.vincler.size() < 2 else 1.1) if v.faz >= Vinc.Faz.INIS else 0.0
	if v.faz < Vinc.Faz.KALDIRMA or v.faz > Vinc.Faz.TASIMA:
		_z_ek = lerpf(_z_ek, hedef_ek, 1.0 - exp(-dt * 2.2))
	position.z = v.z + _z_ek
	var dip := -2.0
	if gemi and v.hedef >= 0:
		dip = gemi.yuk_y(v.hedef) + 2.5
	var p := v.oran()
	var e := smoothstep(0.0, 1.0, p)
	var hx := _x
	var hy := _y
	var ha := 0.0
	match v.faz:
		Vinc.Faz.BEKLE, Vinc.Faz.KOPRU:
			hx = lerpf(_x, gx if v.neden == "CALISIYOR" else -2.0, 1.0 - exp(-dt * 1.6))
			hy = lerpf(_y, ust, 1.0 - exp(-dt * 2.0))
			ha = 1.0 if v.neden == "CALISIYOR" or v.faz == Vinc.Faz.KOPRU else 0.0
		Vinc.Faz.INIS:
			hx = lerpf(_x, gx, 1.0 - exp(-dt * 7.0))
			hy = lerpf(ust, dip, e)
			ha = 1.0
		Vinc.Faz.KAPMA:
			hx = gx
			hy = dip - 0.5 * e
			ha = 1.0 - e
		Vinc.Faz.KALDIRMA:
			hx = gx
			hy = lerpf(dip - 0.5, ust, e)
		Vinc.Faz.TASIMA:
			hx = lerpf(gx, bx, e)
			hy = lerpf(ust, _h["bunker_bosaltma_y"], e)
		Vinc.Faz.BOSALTMA:
			hx = bx
			hy = _h["bunker_bosaltma_y"]
			ha = smoothstep(0.1, 0.55, p)
		Vinc.Faz.DONUS:
			hx = lerpf(bx, gx, e)
			hy = lerpf(_h["bunker_bosaltma_y"], ust, e)
			ha = 1.0
	# salinim
	var iv := (hx - _x) / maxf(dt, 0.001)
	_x = hx
	_y = hy
	_acik = lerpf(_acik, ha, 1.0 - exp(-dt * 14.0))
	_araba.position.x = _x
	var sal := clampf(iv * 0.012, -0.16, 0.16)
	_kepce.position = _kepce.position.lerp(Vector3(_x - sal * (26.0 - _y) * 0.35, _y, 0), 1.0 - exp(-dt * 16.0))
	_kepce.rotation.z = lerpf(_kepce.rotation.z, -sal, 1.0 - exp(-dt * 5.0))
	_kepce.scale = Vector3.ONE * pow(v.kapasite / 32.0, 1.0 / 3.0)
	var ac := deg_to_rad(52.0) * _acik
	_yarim[0].rotation = Vector3(0, 0, ac)
	_yarim[1].rotation = Vector3(0, PI, ac)
	_yuk.visible = v.kepce > 0.0 and _acik < 0.5
	for i in 4:
		var a := _araba.position + Vector3(-0.9 if i < 2 else 0.9, 0.3, -1.0 if i % 2 else 1.0)
		var b := _kepce.position + Vector3(-0.3 if i < 2 else 0.3, 2.6, -0.8 if i % 2 else 0.8)
		var o := _halat[i]
		var d := b - a
		o.position = (a + b) * 0.5
		o.transform.basis = Basis(Quaternion(Vector3.DOWN, d.normalized())).scaled_local(Vector3(1, d.length(), 1))
	# dokulen mal
	var dok := v.faz == Vinc.Faz.BOSALTMA and p > 0.18 and v.neden != "BEKLE_BUNKER" and v.neden != "BEKLE_DEPO"
	_akan.visible = dok
	if dok:
		var ty := _kepce.position.y - 1.6
		var by := _bunker.position.y
		_akan.position = Vector3(_x, ty, 0)
		_akan.scale = Vector3(1, maxf(0.1, ty - by), 1)
		_akan_m.set_shader_parameter("guc", smoothstep(0.18, 0.35, p) * smoothstep(1.0, 0.75, p))
	var dol := clampf(isk.bunker / isk.bunker_kap, 0.0, 1.0)
	_seviye = lerpf(_seviye, dol, 1.0 - exp(-dt * 6.0))
	_bunker.visible = _seviye > 0.01
	var by2 := lerpf(6.0, 14.2, pow(_seviye, 0.55))
	var w := lerpf(1.1, 5.2, clampf((by2 - 5.0) / 7.6, 0, 1)) / 4.6
	_bunker.position.y = by2
	_bunker.scale = Vector3(w, 0.9, w)
