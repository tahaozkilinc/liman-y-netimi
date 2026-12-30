class_name Vinc2Gorsel
extends Node3D
## 2. rihtimin donen vinci: ust yapi doner, bom iner kalkar, kepce gemiden huniye tasir.

var gemi_x := 188.8
var _h: Dictionary
var _ust: Node3D
var _parca: Array[MeshInstance3D] = []      ## ayak, ust, bom
var _pano: Label3D
var _bom: Node3D
var _kepce: Node3D
var _yarim: Array[MeshInstance3D] = []
var _ip: Array[MeshInstance3D] = []
var _yuk: MeshInstance3D
var _huni: MeshInstance3D
var _akan: MeshInstance3D
var _akan_m: ShaderMaterial
var _mal: ShaderMaterial
var _toz: CPUParticles3D
var _boya := ""
var _uc := Vector3.ZERO           ## kepcenin yatay hedefi (dunya)
var _aci := PI
var _r := 18.0
var _y := 19.0
var _acik := 0.0
var _seviye := 0.0


func kur(h: Dictionary, yuk: Dictionary) -> void:
	_h = h["vinc2"]
	gemi_x = h["rihtimlar"][1]["x"]
	var a := Malzeme.aglar("vinc2")
	var ayak := Malzeme.ornek(a["ayak_0"], self)
	ayak.position = Vector3(_h["x"], 0, _h["z"])
	_ust = Node3D.new()
	_ust.position = ayak.position
	add_child(_ust)
	var u := Malzeme.ornek(a["ust_0"], _ust)
	_bom = Node3D.new()
	_bom.position = Vector3(_h["pivot"][0], _h["pivot"][1], 0)
	_ust.add_child(_bom)
	_parca = [ayak, u, Malzeme.ornek(a["bom_0"], _bom)]
	_pano = VincGorsel.pano_yap(_ust)
	_pano.position = Vector3(-2.4, 16.4, 2.78)
	_pano.pixel_size = 0.016
	var hn := Malzeme.ornek(a["huni"], self)
	hn.position = Vector3(_h["bunker_x"], 0, _h["bunker_z"])
	_kepce = Node3D.new()
	add_child(_kepce)
	var k := Malzeme.aglar("vinc")
	Malzeme.ornek(k["kepce_ust"], _kepce)
	for s in 2:
		var m := Malzeme.ornek(k["kepce_yarim"], _kepce)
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
		_ip.append(Malzeme.ornek(ip, self, ipm, false))
	_huni = Malzeme.ornek(Malzeme.aglar("yukler")["bunker"], self, _mal, false)
	_huni.position = hn.position
	_akan_m = Malzeme.golgeli("akan")
	_akan_m.set_shader_parameter("tane", load("res://assets/dokular/zemin_detay.png"))
	_akan = Malzeme.ornek(VincGorsel.akinti_agi(2.0), self, _akan_m, false)
	_toz = VincGorsel.toz_yap(Color(0.93, 0.86, 0.70, 0.34), 22, 3.8)
	add_child(_toz)
	_toz.position = Vector3(_h["bunker_x"], 11.5, _h["bunker_z"])
	_uc = _huni_ustu()
	boya("", yuk)


func boya(id: String, yuk: Dictionary) -> void:
	if id == _boya and id != "":
		return
	_boya = id
	Malzeme.mal_boya(_mal, yuk)
	_akan_m.set_shader_parameter("renk", yuk["renk_c"])


func gelisim(kademe: int, sv: int) -> void:
	var a := Malzeme.aglar("vinc2")
	for i in 3:
		_parca[i].mesh = a["%s_%d" % [["ayak", "ust", "bom"][i], kademe]]
	_pano.text = TranslationServer.translate("SV").to_upper() + " %d" % sv
	_pano.modulate = Color(0.12, 0.2, 0.3)


func tozlan() -> void:
	_toz.restart()
	_toz.emitting = true
	get_tree().create_timer(0.7).timeout.connect(func() -> void: _toz.emitting = false)


func kepce_yeri() -> Vector3:
	return _kepce.global_position


func merkez() -> Vector3:
	return _ust.position


func _huni_ustu() -> Vector3:
	return Vector3(_h["bunker_x"], 0, _h["bunker_z"])


func _kutup(p: Vector3) -> Vector2:
	var d := p - _ust.position
	return Vector2(atan2(-d.z, d.x), Vector2(d.x, d.z).length())


func _ip_koy(o: MeshInstance3D, a: Vector3, b: Vector3) -> void:
	var d := b - a
	o.position = (a + b) * 0.5
	o.transform.basis = Basis(Quaternion(Vector3.DOWN, d.normalized())).scaled_local(Vector3(1, d.length(), 1))


func guncelle(isk: Iskele, gemi: GemiGorsel, dt: float) -> void:
	var v := isk.vinc
	var ust: float = _h["kepce_ust_y"]
	var bos_y: float = _h["bosaltma_y"]
	var c := v.cevrim
	var gz := isk.ambar_yeri(v.hedef) if v.hedef >= 0 else isk.merkez_z
	var gp := Vector3(gemi_x + sin(c * 2.4) * 2.2, 0, gz + sin(c * 1.7 + 0.6) * 3.2)
	var gk := _kutup(gp)
	var hk := _kutup(_huni_ustu())
	# gemi tarafi PI civari, huni 0: donus hep +z (kamera) tarafindan
	if gk.x < 0.0:
		gk.x += TAU
	gk.x -= TAU
	var dip := -2.0
	if gemi and v.hedef >= 0:
		dip = gemi.yuk_y(v.hedef) + 2.5
	var p := v.oran()
	var e := smoothstep(0.0, 1.0, p)
	var ta := _aci
	var tr := _r
	var ty := _y
	var ha := 0.0
	var dogrudan := true
	match v.faz:
		Vinc.Faz.BEKLE, Vinc.Faz.KOPRU:
			ta = gk.x if v.neden == "CALISIYOR" or v.neden == "BEKLE_KAPAK" else -PI * 0.5
			tr = gk.y if v.neden == "CALISIYOR" else 21.0
			ty = ust
			ha = 1.0 if v.neden == "CALISIYOR" else 0.0
			dogrudan = false
		Vinc.Faz.INIS:
			ta = lerpf(_aci, gk.x, 1.0 - exp(-dt * 7.0))
			tr = lerpf(_r, gk.y, 1.0 - exp(-dt * 7.0))
			ty = lerpf(ust, dip, e)
			ha = 1.0
		Vinc.Faz.KAPMA:
			ta = gk.x
			tr = gk.y
			ty = dip - 0.5 * e
			ha = 1.0 - e
		Vinc.Faz.KALDIRMA:
			ta = gk.x
			tr = gk.y
			ty = lerpf(dip - 0.5, ust, e)
		Vinc.Faz.TASIMA:
			ta = lerpf(gk.x, hk.x, e)
			tr = lerpf(gk.y, hk.y, e)
			ty = lerpf(ust, bos_y, smoothstep(0.55, 1.0, p))
		Vinc.Faz.BOSALTMA:
			ta = hk.x
			tr = hk.y
			ty = bos_y
			ha = smoothstep(0.1, 0.55, p)
		Vinc.Faz.DONUS:
			ta = lerpf(hk.x, gk.x, e)
			tr = lerpf(hk.y, gk.y, e)
			ty = lerpf(bos_y, ust, smoothstep(0.0, 0.4, p))
			ha = 1.0
	var kz := 1.0 if dogrudan else 1.0 - exp(-dt * 1.4)
	_aci = lerpf(_aci, ta, kz)
	_r = lerpf(_r, tr, kz)
	_y = lerpf(_y, ty, kz)
	_acik = lerpf(_acik, ha, 1.0 - exp(-dt * 14.0))
	_ust.rotation.y = _aci
	var L: float = _h["bom"]
	var fi := acos(clampf((_r - float(_h["pivot"][0])) / L, 0.05, 0.99))
	_bom.rotation.z = fi
	var bt := _ust.transform * _bom.transform      # blok icindeki yer
	var tepe := bt * Vector3(L, -0.5, 0)
	var hedef := Vector3(_ust.position.x + cos(_aci) * _r, _y, _ust.position.z - sin(_aci) * _r)
	_kepce.position = _kepce.position.lerp(hedef, 1.0 - exp(-dt * 11.0)) if _kepce.position.y > 0.01 else hedef
	_kepce.position.y = _y
	_kepce.rotation.y = _aci
	_kepce.scale = Vector3.ONE * pow(v.kapasite / 32.0, 1.0 / 3.0)
	var ac := deg_to_rad(52.0) * _acik
	_yarim[0].rotation = Vector3(0, 0, ac)
	_yarim[1].rotation = Vector3(0, PI, ac)
	_yuk.visible = v.kepce > 0.0 and _acik < 0.5
	var yan := Vector3(-sin(_aci), 0, -cos(_aci)) * 0.35
	for i in 2:
		var s := yan * (1.0 if i == 0 else -1.0)
		_ip_koy(_ip[i], tepe + s, _kepce.position + Vector3(0, 2.4, 0) + s)
		_ip_koy(_ip[2 + i], _ust.transform * Vector3(-1.2, 25.9, 0.9 if i == 0 else -0.9), bt * Vector3(L * 0.97, 0.4, 0.3 if i == 0 else -0.3))
	var dok := v.faz == Vinc.Faz.BOSALTMA and p > 0.18 and v.neden != "BEKLE_KAMYON"
	_akan.visible = dok
	var dol := clampf(isk.bunker / isk.bunker_kap, 0.0, 1.0)
	_seviye = lerpf(_seviye, dol, 1.0 - exp(-dt * 6.0))
	_huni.visible = _seviye > 0.01
	var by := lerpf(_h["bunker_y0"] + 0.6, _h["bunker_y1"] + 0.2, pow(_seviye, 0.55))
	var w := lerpf(0.9, 3.2, clampf((by - 5.2) / 4.4, 0, 1)) / 4.6
	_huni.position.y = by
	_huni.scale = Vector3(w, 0.7, w)
	if dok:
		var dy := _kepce.position.y - 1.4
		_akan.position = Vector3(_kepce.position.x, dy, _kepce.position.z)
		_akan.scale = Vector3(1, maxf(0.1, dy - by), 1)
		_akan_m.set_shader_parameter("guc", smoothstep(0.18, 0.35, p) * smoothstep(1.0, 0.75, p))
