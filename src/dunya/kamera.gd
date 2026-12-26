class_name LimanKamera
extends Camera3D
## Izometrik kamera: tek parmak surukle, iki parmak yakinlastir, dokun-sec.

signal dokunuldu(ekran: Vector2)
signal elle_oynandi

var hedef := Vector3.ZERO
var uzaklik := 460.0
var takip: Callable = Callable()

var _ayar: Dictionary
var _parmak := {}
var _bas_yer := Vector2.ZERO
var _bas_an := 0
var _surukle := false
var _hiz := Vector3.ZERO
var _tut := Vector3.ZERO
var _odak: Tween
var _fare := false


func kur(ayar: Dictionary) -> void:
	_ayar = ayar
	fov = ayar["gorus"]
	hedef = Vector3(ayar["baslangic"]["x"], 0, ayar["baslangic"]["z"])
	uzaklik = ayar["baslangic"]["uzaklik"]
	_yerlestir()


func _egim() -> float:
	var a: Array = _ayar["uzaklik"]
	var k := clampf((uzaklik - a[0]) / 380.0, 0.0, 1.0)
	return lerpf(_ayar["egim_yakin"], _ayar["egim_uzak"], smoothstep(0.0, 1.0, k))


func _yerlestir() -> void:
	var e := deg_to_rad(_egim())
	var y := deg_to_rad(float(_ayar["yon"]))
	var yon := Vector3(sin(y) * cos(e), sin(e), cos(y) * cos(e))
	near = maxf(2.0, uzaklik * 0.12)
	far = uzaklik * 3.0 + 900.0
	position = hedef + yon * uzaklik
	look_at_from_position(position, hedef, Vector3.UP)


func zemin_noktasi(ekran: Vector2) -> Vector3:
	var o := project_ray_origin(ekran)
	var d := project_ray_normal(ekran)
	if d.y > -0.01:
		return hedef
	return o + d * (-(o.y - hedef.y) / d.y)


func odakla(yer: Vector3, uzak: float, sure := 0.9) -> void:
	_hiz = Vector3.ZERO
	if _odak:
		_odak.kill()
	_odak = create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	_odak.tween_property(self, "hedef", yer, sure)
	_odak.tween_property(self, "uzaklik", uzak, sure)


## f her karede izlenecek noktayi dondurur.
func izle(f: Callable, uzak: float) -> void:
	takip = Callable()
	odakla(f.call(), uzak, 0.8)
	_odak.chain().tween_callback(func() -> void: takip = f)


func birak() -> void:
	takip = Callable()
	if _odak:
		_odak.kill()


func _process(dt: float) -> void:
	if takip.is_valid():
		hedef = hedef.lerp(takip.call(), 1.0 - exp(-dt * 6.0))
	elif _parmak.is_empty() and not _fare:
		hedef += _hiz * dt
		_hiz *= exp(-dt * 5.0)
	if not takip.is_valid() and not (_odak and _odak.is_running()):
		hedef.y = lerpf(hedef.y, 0.0, 1.0 - exp(-dt * 4.0))
	_sinirla()
	_yerlestir()


func _sinirla() -> void:
	var s: Dictionary = _ayar["sinir"]
	hedef.x = clampf(hedef.x, s["x"][0], s["x"][1])
	hedef.z = clampf(hedef.z, s["z"][0], s["z"][1])
	uzaklik = clampf(uzaklik, _ayar["uzaklik"][0], _ayar["uzaklik"][1])


func _unhandled_input(o: InputEvent) -> void:
	if o is InputEventScreenTouch:
		_parmak_degisti(o.index, o.position, o.pressed)
	elif o is InputEventScreenDrag:
		_kaydir(o.index, o.position)
	elif o.device == InputEvent.DEVICE_ID_EMULATION:
		return
	elif o is InputEventMouseButton:
		if o.button_index == MOUSE_BUTTON_LEFT:
			_fare = o.pressed
			_parmak_degisti(100, o.position, o.pressed)
		elif o.pressed and o.button_index == MOUSE_BUTTON_WHEEL_UP:
			_yakinlas(0.9, o.position)
		elif o.pressed and o.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_yakinlas(1.0 / 0.9, o.position)
	elif o is InputEventMouseMotion and _fare:
		_kaydir(100, o.position)
	elif o is InputEventMagnifyGesture:
		_yakinlas(1.0 / o.factor, o.position)


func _parmak_degisti(no: int, yer: Vector2, basili: bool) -> void:
	if basili:
		_parmak[no] = yer
		if _parmak.size() == 1:
			_bas_yer = yer
			_bas_an = Time.get_ticks_msec()
			_surukle = false
			_hiz = Vector3.ZERO
			_tut = zemin_noktasi(yer)
		else:
			_surukle = true
	else:
		if not _parmak.has(no):
			return
		_parmak.erase(no)
		if _parmak.is_empty():
			if not _surukle and Time.get_ticks_msec() - _bas_an < 450:
				dokunuldu.emit(yer)
		else:
			_tut = zemin_noktasi(_parmak.values()[0])


func _kaydir(no: int, yer: Vector2) -> void:
	if not _parmak.has(no):
		return
	var eski: Vector2 = _parmak[no]
	if _parmak.size() == 1:
		if not _surukle:
			if yer.distance_to(_bas_yer) < 14.0 * _olcek():
				return
			_surukle = true
			birak()
			elle_oynandi.emit()
			_tut = zemin_noktasi(yer)
		_parmak[no] = yer
		var once := hedef
		hedef += _tut - zemin_noktasi(yer)
		_sinirla()
		_yerlestir()
		var dt := maxf(get_process_delta_time(), 0.008)
		_hiz = _hiz.lerp((hedef - once) / dt, 0.35).limit_length(uzaklik * 1.6)
	elif _parmak.size() == 2:
		var v := _parmak.values()
		var d0: float = v[0].distance_to(v[1])
		var o0: Vector2 = (v[0] + v[1]) * 0.5
		_parmak[no] = yer
		v = _parmak.values()
		var d1: float = v[0].distance_to(v[1])
		var o1: Vector2 = (v[0] + v[1]) * 0.5
		if d0 > 1.0 and d1 > 1.0:
			var p := zemin_noktasi(o0)
			birak()
			uzaklik *= d0 / d1
			_sinirla()
			_yerlestir()
			hedef += p - zemin_noktasi(o1)
			_sinirla()
			_yerlestir()
	else:
		_parmak[no] = yer
	if eski == yer:
		return


func _yakinlas(k: float, yer: Vector2) -> void:
	var p := zemin_noktasi(yer)
	if not takip.is_valid():
		birak()
	uzaklik *= k
	_sinirla()
	_yerlestir()
	if not takip.is_valid():
		hedef += p - zemin_noktasi(yer)
		_sinirla()


func _olcek() -> float:
	return get_viewport().get_visible_rect().size.x / 540.0
