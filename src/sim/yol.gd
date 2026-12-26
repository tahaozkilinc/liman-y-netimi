class_name Yol
extends RefCounted
## Koseleri yuvarlatilmis, yay uzunluguna gore ornekleneblen yol.

var nokta: PackedVector2Array = []
var birikim: PackedFloat32Array = []
var uzunluk := 0.0


static func kur(ham: Array, r: float) -> Yol:
	var y := Yol.new()
	var p: Array[Vector2] = []
	for q in ham:
		p.append(Vector2(q[0], q[1]))
	y.nokta.append(p[0])
	for i in range(1, p.size() - 1):
		var a := (p[i - 1] - p[i])
		var b := (p[i + 1] - p[i])
		var k := minf(r, minf(a.length(), b.length()) * 0.49)
		var s := p[i] + a.normalized() * k
		var e := p[i] + b.normalized() * k
		for j in range(9):
			var t := j / 8.0
			y.nokta.append(s.lerp(p[i], t).lerp(p[i].lerp(e, t), t))
	y.nokta.append(p[-1])
	y.birikim.append(0.0)
	for i in range(1, y.nokta.size()):
		y.uzunluk += y.nokta[i].distance_to(y.nokta[i - 1])
		y.birikim.append(y.uzunluk)
	return y


func _dilim(s: float) -> int:
	return clampi(birikim.bsearch(s) - 1, 0, nokta.size() - 2)


func konum(s: float) -> Vector2:
	s = clampf(s, 0.0, uzunluk)
	var i := _dilim(s)
	var L := birikim[i + 1] - birikim[i]
	return nokta[i].lerp(nokta[i + 1], (s - birikim[i]) / L if L > 0.0001 else 0.0)


## Verilen noktaya en yakin yay uzunlugu. s0'dan sonrasi aranir.
func en_yakin(q: Vector2, s0 := 0.0) -> float:
	var iyi := 0.0
	var d_iyi := INF
	for i in nokta.size() - 1:
		if birikim[i + 1] < s0:
			continue
		var a := nokta[i]
		var ab := nokta[i + 1] - a
		var L := ab.length()
		if L < 0.0001:
			continue
		var t := clampf((q - a).dot(ab) / (L * L), 0.0, 1.0)
		var d := q.distance_to(a + ab * t)
		var s := birikim[i] + L * t
		if d < d_iyi and s >= s0:
			d_iyi = d
			iyi = s
	return iyi
