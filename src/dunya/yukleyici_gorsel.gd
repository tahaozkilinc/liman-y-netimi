class_name YukleyiciGorsel
extends Node3D
## Gemi yukleyici: rihtim boyunca yurur, kolunu ambarin ustune indirir, borudan mal akitir.

const MENTESE := Vector3(7.0, 12.9, 0)
const BOY := 13.6
const DIREK := Vector3(3.6, 17.4, 0)
const KALKIK := 0.88

var _kol: Node3D
var _boru: MeshInstance3D
var _uc: Node3D
var _halat: Array[MeshInstance3D] = []
var _akan: MeshInstance3D
var _akan_m: ShaderMaterial
var _toz: CPUParticles3D
var _boy := 2.0
var _toz_t := 0.0


func kur(h: Dictionary) -> void:
	position.x = h["bant"]["rihtim"]["x"]
	var a := Malzeme.aglar("yukleyici")
	Malzeme.ornek(a["govde"], self)
	_kol = Node3D.new()
	_kol.position = MENTESE
	add_child(_kol)
	Malzeme.ornek(a["kol"], _kol)
	# boru kolun egiminden bagimsiz hep dik durur
	_uc = Node3D.new()
	add_child(_uc)
	_boru = Malzeme.ornek(a["boru"], _uc)
	_akan_m = Malzeme.golgeli("akan")
	_akan_m.set_shader_parameter("tane", load("res://assets/dokular/zemin_detay.png"))
	_akan = Malzeme.ornek(VincGorsel.akinti_agi(1.3), _uc, _akan_m, false)
	_toz = VincGorsel.toz_yap(Color(0.93, 0.86, 0.70, 0.26), 16, 3.4)
	_uc.add_child(_toz)
	var ip := BoxMesh.new()
	ip.size = Vector3(1, 0.13, 0.13)
	var im := StandardMaterial3D.new()
	im.albedo_color = Color(0.13, 0.14, 0.16)
	ip.material = im
	for s in [-0.6, 0.6]:
		var i := MeshInstance3D.new()
		i.mesh = ip
		i.position.z = s
		add_child(i)
		_halat.append(i)


func boya(yuk: Dictionary) -> void:
	_akan_m.set_shader_parameter("renk", yuk["renk_c"])


func guncelle(ih: Ihracat, gemi: GemiGorsel, dt: float) -> void:
	position.z = ih.z
	var aci := lerpf(KALKIK, -0.03, smoothstep(0.0, 1.0, ih.kol))
	_kol.rotation.z = aci
	var uc := MENTESE + Vector3(cos(aci), sin(aci), 0) * BOY
	_uc.position = uc + Vector3(0, -0.6, 0)
	# boru, ambardaki malin biraz ustune kadar uzar
	var h := 2.0
	if gemi and ih.hedef >= 0 and ih.kol > 0.98:
		h = clampf(_uc.global_position.y - gemi.yuk_y(ih.hedef) - 2.6, 2.0, 12.0)
	_boy = lerpf(_boy, h, 1.0 - exp(-dt * 1.6))
	_boru.scale.y = _boy
	_akan.visible = ih.akis > 0.0
	_akan.position.y = -_boy
	_akan.scale.y = 2.6
	_toz.position.y = -_boy - 2.0
	_toz.emitting = ih.akis > 0.0
	for i in _halat:
		var b := MENTESE + Vector3(cos(aci), sin(aci), 0) * 10.6 + Vector3(-sin(aci), cos(aci), 0) * 1.9
		var f := b - DIREK
		i.position = Vector3(DIREK.x + f.x * 0.5, DIREK.y + f.y * 0.5, i.position.z)
		i.scale.x = Vector2(f.x, f.y).length()
		i.rotation.z = atan2(f.y, f.x)
