class_name DenizYolu
extends RefCounted
## Teknelerin gemilere carpmadan yol almasi: yonlu kutular, itme ve engel cevresinden dolasan kisa yol.
## Kutu: {"p": merkez, "x": sancak yonu, "z": pruva yonu, "a": yari en, "b": yari boy}


static func kutu(p: Vector2, aci: float, a: float, b: float) -> Dictionary:
	return {"p": p, "x": Vector2(cos(aci), -sin(aci)), "z": Vector2(sin(aci), cos(aci)), "a": a, "b": b}


static func sis(k: Dictionary, en: float, boy: float) -> Dictionary:
	return {"p": k["p"], "x": k["x"], "z": k["z"], "a": k["a"] + en, "b": k["b"] + boy}


## a kutusunu b'den cikaran en kisa itme; degmiyorlarsa sifir.
static func itme(a: Dictionary, b: Dictionary) -> Vector2:
	var d: Vector2 = a["p"] - b["p"]
	var iyi := INF
	var yon := Vector2.ZERO
	for e: Vector2 in [a["x"], a["z"], b["x"], b["z"]]:
		var ra: float = absf(e.dot(a["x"])) * a["a"] + absf(e.dot(a["z"])) * a["b"]
		var rb: float = absf(e.dot(b["x"])) * b["a"] + absf(e.dot(b["z"])) * b["b"]
		var u := d.dot(e)
		var ic := ra + rb - absf(u)
		if ic <= 0.0:
			return Vector2.ZERO
		if ic < iyi:
			iyi = ic
			yon = e if u >= 0.0 else -e
	return yon * iyi


static func icinde(k: Dictionary, p: Vector2) -> bool:
	var d: Vector2 = p - k["p"]
	return absf(d.dot(k["x"])) < k["a"] - 0.05 and absf(d.dot(k["z"])) < k["b"] - 0.05


## p-q dogrusu kutunun icinden geciyor mu?
static func keser(k: Dictionary, p: Vector2, q: Vector2) -> bool:
	var t0 := 0.0
	var t1 := 1.0
	for e: Array in [[k["x"], k["a"] - 0.1], [k["z"], k["b"] - 0.1]]:
		var u: float = (p - k["p"]).dot(e[0])
		var v: float = (q - p).dot(e[0])
		if absf(v) < 0.0001:
			if absf(u) >= e[1]:
				return false
			continue
		var a: float = (-e[1] - u) / v
		var b: float = (e[1] - u) / v
		t0 = maxf(t0, minf(a, b))
		t1 = minf(t1, maxf(a, b))
		if t0 >= t1:
			return false
	return true


static func _acik(engel: Array, p: Vector2, q: Vector2) -> bool:
	for k in engel:
		if keser(k, p, q):
			return false
	return true


## p'den h'ye giderken siradaki ara nokta. engel: payi eklenmis kutular, alan: gidilebilir su.
static func ara_nokta(p: Vector2, h: Vector2, engel: Array, alan: Rect2) -> Vector2:
	var kalan := []
	for k in engel:
		if icinde(k, p):
			# engelin payi icinde: once en yakin yanindan disari
			var d: Vector2 = p - k["p"]
			if not icinde(k, h) and absf(d.dot(k["x"])) < k["a"] - 1.5:
				var s := 1.0 if d.dot(k["x"]) >= 0.0 else -1.0
				return p + k["x"] * s * (k["a"] + 1.0 - absf(d.dot(k["x"])))
			continue
		if not icinde(k, h):
			kalan.append(k)
	if _acik(kalan, p, h):
		return h
	var n := [p, h]
	for k in kalan:
		for s in [Vector2(1, 1), Vector2(1, -1), Vector2(-1, 1), Vector2(-1, -1)]:
			var c: Vector2 = k["p"] + k["x"] * k["a"] * s.x + k["z"] * k["b"] * s.y
			if alan.has_point(c) and kalan.all(func(q: Dictionary) -> bool: return not icinde(q, c)):
				n.append(c)
	# en kisa yol (dugum sayisi kucuk)
	var uz := PackedFloat32Array()
	uz.resize(n.size())
	uz.fill(INF)
	uz[1] = 0.0
	var bitti := {}
	var ileri := {}
	while true:
		var i := -1
		for j in n.size():
			if not bitti.has(j) and uz[j] < INF and (i < 0 or uz[j] < uz[i]):
				i = j
		if i < 0:
			return p          # yol kapali: bekle
		if i == 0:
			return n[ileri[0]]
		bitti[i] = true
		for j in n.size():
			var u: float = uz[i] + n[i].distance_to(n[j])
			if not bitti.has(j) and u < uz[j] and _acik(kalan, n[i], n[j]):
				uz[j] = u
				ileri[j] = i
	return p
