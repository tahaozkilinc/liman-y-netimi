class_name DumenIzi
extends MeshInstance3D
## Tekne arkasindaki kopuk izi.

var _m: ShaderMaterial
var _akis := 0.0


func kur(en: float, boy: float) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 6
	for i in n:
		var a := i / float(n)
		var b := (i + 1) / float(n)
		var w := en * 0.5
		var k := [[-w, a, 0.0], [w, a, 1.0], [w, b, 1.0], [-w, a, 0.0], [w, b, 1.0], [-w, b, 0.0]]
		for q in k:
			st.set_uv(Vector2(q[2], q[1]))
			st.set_normal(Vector3.UP)
			st.add_vertex(Vector3(q[0], 0.0, -q[1] * boy))
	mesh = st.commit()
	_m = Malzeme.golgeli("iz")
	_m.set_shader_parameter("doku", load("res://assets/dokular/su_doku.png"))
	material_override = _m
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sorting_offset = -5.0


func guncelle(hiz: float, dt: float) -> void:
	_akis += hiz * dt * 0.012 + dt * 0.02
	_m.set_shader_parameter("akis", _akis)
	var g := clampf(hiz / 9.0, 0.0, 1.0)
	_m.set_shader_parameter("guc", g)
	visible = g > 0.02
