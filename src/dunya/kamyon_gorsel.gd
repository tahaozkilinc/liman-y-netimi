class_name KamyonGorsel
extends Node3D

var kamyon: Kamyon
var _dorse: Node3D
var _yuk: MeshInstance3D
var _m: ShaderMaterial
var _boya := ""


func kur(k: Kamyon, kademe := 0, tanker := false) -> void:
	kamyon = k
	var a := Malzeme.aglar("araclar")
	Malzeme.ornek(a[["cekici_%d" % (k.no % 6), "cekici_k1_%d" % (k.no % 3), "cekici_k2_0"][kademe]], self)
	_dorse = Node3D.new()
	_dorse.top_level = true
	add_child(_dorse)
	if tanker:
		Malzeme.ornek(Malzeme.aglar("sivi")["tdorse_%d" % kademe], _dorse)
		return
	Malzeme.ornek(a["dorse_%d" % ((k.no / 2) % 3) if kademe == 0 else "dorse_k%d" % kademe], _dorse)
	_m = Malzeme.mal(Veri.yukler.values()[0])
	_yuk = Malzeme.ornek(Malzeme.aglar("yukler")["kamyon"], _dorse, _m, false)
	_yuk.position = Vector3(0, 1.3, -3.9)


func guncelle(yol: Yol) -> void:
	var s := kamyon.s
	var p := yol.konum(s)
	var on := yol.konum(s + 3.2)
	var arka := yol.konum(maxf(s - 8.0, 0.0))
	position = Vector3(p.x, 0.02, p.y)
	if on.distance_to(p) > 0.05:
		rotation.y = atan2(on.x - p.x, on.y - p.y)
	_dorse.position = position
	if arka.distance_to(p) > 0.05:
		_dorse.rotation.y = atan2(p.x - arka.x, p.y - arka.y)
	if Veri.tasinmis:
		var t := Veri.blok_t(Veri.blok(p.x, p.y))
		transform = t * transform
		_dorse.transform = t * _dorse.transform
	yukle()


## Dorsedeki yukun boyu ve rengi.
func yukle() -> void:
	if _yuk == null:
		return
	var d := kamyon.ton / float(Veri.ekipman["kamyon"]["kapasite"])
	_yuk.visible = d > 0.01
	_yuk.position.y = lerpf(1.25, 3.0, clampf(d, 0, 1))
	_yuk.scale.y = lerpf(1.6, 1.0, d)
	if kamyon.yuk != _boya and kamyon.yuk != "":
		_boya = kamyon.yuk
		Malzeme.mal_boya(_m, Veri.yukler[_boya])
