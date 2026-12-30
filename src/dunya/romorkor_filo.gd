class_name RomorkorFilo
extends Node3D
## Romorkorler. Gercek tekne gibi hareket eder: pruvasinin gosterdigi yone gider, yavas hizlanir, yavas doner.
## Gemilerin manevrasi onceden bellidir: her romorkore "hangi saniyede neresi bos" bilinerek rota cikarilir (_planla).
## Gemi manevrasini bitirmeden yanina gitmez: once geminin supurecegi suyun disinda bekler,
## gemi rihtima paralel olup yavaslayinca acik su yanindan yaslanip iter, baglaninca geri cekilip yerine doner.
## Konteyner ve ihracat gemisini rihtimdan iki romorkor halatla ceker, donerken once kictaki sonra bastaki birakir;
## refakat romorkoru (varsa) geminin yaninda havuz agzina kadar gider, yoksa bu isi de ayni ikisi yapar.

const PAY := 3.4               ## romorkorle gemi govdesi arasinda kalan su
## Kameraya gore geminin arkasinda kalan yanda: yuksek govde arkasindaki suyu orter, bosluk ancak boyle gorunur
const PAY_ARKA := 13.0
const KOMSU: Array[Vector2i] = [Vector2i(0, 0), Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1)]
const HIZ := 8.5               ## m/sn, ilk kademe
const IVME := 1.6
const DONUS := 0.55            ## rad/sn, en cok
const TUTMA := 18.0            ## rihtima degen gemiyi halatlar alinana kadar tutma suresi, sn
const HUCRE := 11.0            ## rota izgarasi, m
const ADIM_SN := 2.1           ## rota adimi, sn
const CEKME := 10.0            ## cekerken halatin uzadigi mesafe, m
const REFAKAT := 3             ## refakat romorkorunun sirasi
const YANAL := 1.7             ## yerine otururken yana kayma, m/sn

var tek: Array = []            ## {n, iz, g, halat, v, w, ne, ...}
var kademe := 0
var _is := {}                  ## hesabi suren rota
var plan_say := 0              ## olcum: rota sayisi, toplam ve en uzun sure (mikro sn)
var plan_us := 0
var plan_en := 0
var _h: Dictionary
var _arka := 1.0               ## kameranin baktigi yan: +x ya da -x
var _t := 0.0
var _durumlar := ""            ## gemilerin durumu degisince rotalar yenilenir
var _gorseller := {}
var _kara := []                ## tasinmis limanlarda havuzun icindeki dolgu alanlari (duz kutular)
var _isler := {}               ## gemi no -> manevranin hesabi


func kur(h: Dictionary) -> void:
	_h = h
	_arka = signf(sin(deg_to_rad(h["kamera"]["yon"])))
	if Veri.tasinmis:
		for ad: String in h["bloklar"]:
			if not ad.begins_with("_"):
				for r: Array in h["bloklar"][ad]["kara"]:
					_kara_ekle(Veri.yer_alan(r, ad))
		_kara_ekle(Veri.yer_alan(h["yolcu"]["iskele"], "yolcu"))
		for r: Array in h.get("romorkor_engel", []):
			_kara_ekle(r)
			_kara[-1]["sivi_calisir"] = r.size() > 4      # tanker romorkorunun calistigi yere otekiler girmez
	for i in 4:
		var n := Node3D.new()
		add_child(n)
		var gv := Malzeme.ornek(Malzeme.aglar("romorkor_" + ["a", "b", "b", "d"][i])["govde"], n)
		var z := DumenIzi.new()
		n.add_child(z)
		z.kur(13, 34)
		z.position = Vector3(0, 0.15, -8.5)
		var b := bekleme(i)
		n.position = Vector3(b[0].x, h["su_y"], b[0].y)
		n.rotation.y = b[1]
		var ip := CylinderMesh.new()
		ip.top_radius = 0.09
		ip.bottom_radius = 0.09
		ip.height = 1.0
		ip.radial_segments = 5
		ip.rings = 0
		var im := StandardMaterial3D.new()
		im.albedo_color = Color(0.86, 0.80, 0.62)
		var hl := Malzeme.ornek(ip, self, im, false)
		hl.visible = false
		tek.append({"n": n, "iz": z, "g": gv, "halat": hl, "p": b[0], "a": b[1], "v": 0.0, "w": 0.0,
			"ekip": [2] if i == 2 else [0, 1, REFAKAT], "gemi": 0, "yer": null, "faz": 0, "yan": 0.0, "gir": 0.0, "geri": 0.0, "hedef": b[0], "plan": [], "plan_t": 0.0, "plan_sor": 0.0})
	for i in [2, REFAKAT]:
		tek[i]["n"].visible = false
	tek[REFAKAT]["g"].scale = Vector3.ONE * 1.14


func _kara_ekle(r: Array) -> void:
	_kara.append(DenizYolu.kutu(Vector2(r[0] + r[2], r[1] + r[3]) * 0.5, 0.0, (r[2] - r[0]) * 0.5, (r[3] - r[1]) * 0.5))


## Noktayi karadan en az pay kadar uzaga iter.
func _acikta(p: Vector2, pay: float, i := 0) -> Vector2:
	for k: Dictionary in _kara:
		if i == 2 and k.get("sivi_calisir", false):
			continue
		var d: Vector2 = p - k["p"]
		var ix: float = k["a"] + pay - absf(d.x)
		var iz: float = k["b"] + pay - absf(d.y)
		if ix > 0.0 and iz > 0.0:
			if ix < iz:
				p.x += ix if d.x >= 0.0 else -ix
			else:
				p.y += iz if d.y >= 0.0 else -iz
	return p


func gelisim(k: int, sv: int) -> void:
	kademe = sv
	for i in 3:
		tek[i]["g"].mesh = Malzeme.aglar("romorkor_" + [["a", "b", "b"], ["c", "d", "c"]][k][i])["govde"]
		tek[i]["g"].scale = Vector3.ONE * (1.0 + 0.07 * sv)


func refakat(var_mi: bool) -> void:
	tek[REFAKAT]["n"].visible = var_mi


func bekleme(i: int) -> Array:
	var b: Array = _h["romorkor_bekleme"][i] if i < 2 else (_h["romorkor_sivi"]["bekleme"] if i == 2 else _h["romorkor_refakat"])
	return [Vector2(b[0], b[1]), deg_to_rad(b[2])]


func _su(i: int) -> Rect2:
	if i == 2:
		var a: Array = _h["romorkor_sivi"]["alan"]
		return Rect2(a[0], a[1], a[2] - a[0], a[3] - a[1])
	if Veri.tasinmis:
		var a: Array = _h["romorkor_alan"]
		return Rect2(a[0], a[1], a[2] - a[0], a[3] - a[1])
	var k: Array = _h["rihtim_kenar"]
	return Rect2(k[0] + 0.8, -340.0, k[1] - k[0] - 3.6, 339.2)


func _yari() -> Vector2:
	return Vector2(4.1, 10.4) * maxf(float(tek[0]["g"].scale.x), 1.14 if tek[REFAKAT]["n"].visible else 1.0)


## Verilen gemi durusunda i. romorkorun yaslanma yeri ve yonu.
func _temas(g: GemiGorsel, poz: Vector3, i: int) -> Array:
	# duvarin karsi yani; 6. rihtimda gemi ters durur
	var yan := -1.0 if g.gemi.rihtim in [1, 3, 4, 5] else 1.0
	var arkada: bool = (yan if g.gemi.rihtim != 5 else 1.0) * _arka < 0.0
	if Veri.tasinmis:
		# romorkorun durdugu yan kameranin gormedigi yan mi
		var ka := deg_to_rad(_h["kamera"]["yon"])
		var ga := deg_to_rad(poz.z)
		arkada = Vector2(cos(ga), -sin(ga)).dot(Vector2(sin(ka), cos(ka))) * yan < -0.25
	var cek := CEKME * smoothstep(0.0, 0.14, g.gemi.ilerleme()) if g.gemi.durum == Gemi.Durum.AYRILMA else 0.0
	var z: float = g.yari.y * (0.12 if i == 2 else (0.59 if i == 0 else -0.59) * (0.6 if g.gemi.dev() else 1.0))
	var x: float = yan * (g.yari.x + (PAY_ARKA if arkada else PAY) + cek + _yari().y)
	var a := deg_to_rad(poz.z)
	return [Vector2(poz.x, poz.y) + Vector2(cos(a), -sin(a)) * x + Vector2(sin(a), cos(a)) * z, a - PI * 0.5 * yan]


static func _kutu(g: GemiGorsel, poz: Vector3) -> Dictionary:
	return DenizYolu.kutu(Vector2(poz.x, poz.y), deg_to_rad(poz.z), g.yari.x, g.yari.y)


## Yanasmanin hangi aninda gemi artik sakin: donmuyor, boyuna gitmiyor, yalniz rihtima dogru kayiyor.
func _is_kur(g: GemiGorsel) -> Dictionary:
	var n := 40
	var sakin := 1.0
	var son := g.durak(Gemi.Durum.YANASMA, 1.0)
	var adim: float = g.gemi.sure / n
	for k in range(n - 1, 0, -1):
		var q := g.durak(Gemi.Durum.YANASMA, k / float(n))
		var a := deg_to_rad(son.z)
		var d := Vector2(son.x - q.x, son.y - q.y) / adim
		if absf(angle_difference(deg_to_rad(q.z), a)) / adim > 0.07 or absf(d.dot(Vector2(sin(a), cos(a)))) > 3.0 or d.length() > 5.7:
			break
		sakin = k / float(n)
		son = q
	var b := g.durak(Gemi.Durum.YANASMA, sakin)
	return {"sakin": sakin, "bitis": 0.0, "takas": _takas(g, b), "cek": false, "bekle": [_bekleme_yeri(g, b, sakin, 0), _bekleme_yeri(g, b, sakin, 1), _bekleme_yeri(g, b, sakin, 2)]}


## Geminin sakinlesene kadar supurecegi suyun disinda, yaslanma yerine en yakin bekleme noktasi.
func _bekleme_yeri(g: GemiGorsel, b: Vector3, sakin: float, i: int) -> Vector2:
	var c := _temas(g, b, i)
	var ileri := pr_h(c[1])
	var yana := Vector2(ileri.y, -ileri.x)
	var su := _su(i).grow(-_yari().y - 2.0)
	var pay := _yari().y + 3.0
	var kutular := _kara.filter(func(k: Dictionary) -> bool: return i != 2 or not k.get("sivi_calisir", false)).map(func(k: Dictionary) -> Dictionary: return DenizYolu.sis(k, pay, pay))
	for k in 21:
		kutular.append(DenizYolu.sis(_kutu(g, g.durak(Gemi.Durum.YANASMA, sakin * k / 20.0)), pay, pay))
	for o: GemiGorsel in _gorseller.values():
		if o != g and o.gemi.durum in [Gemi.Durum.BAGLAMA, Gemi.Durum.CALISMA, Gemi.Durum.KAPAMA]:
			kutular.append(DenizYolu.sis(_kutu(o, o.simdi()), pay, pay))
	var iyi: Vector2 = c[0] - ileri * 18.0
	var en := INF
	for x: float in [18.0, 28.0, 38.0, 50.0, 62.0]:
		for z: float in [0.0, 12.0, -12.0, 24.0, -24.0, 38.0, -38.0, 52.0, -52.0]:
			var p: Vector2 = c[0] - ileri * x + yana * z
			var u := x + absf(z)
			if u < en and p.x > su.position.x and p.x < su.end.x and p.y < su.end.y and not kutular.any(func(q: Dictionary) -> bool: return DenizYolu.icinde(q, p)):
				en = u
				iyi = p
	return iyi


## Romorkorler daha baska gemiye yasli mi?
func _mesgul(g: GemiGorsel) -> bool:
	for i: int in ([2] if g.gemi.sivi() else [0, 1]):
		if tek[i]["gemi"] != 0 and tek[i]["gemi"] != g.gemi.no:
			return true
	return false


## Romorkorlerden biri, yanasmaya baslayacak geminin birazdan gececegi suda mi?
func _yolda_var(g: GemiGorsel) -> bool:
	var pay := _yari().y + 6.0
	for k in 9:
		var q := DenizYolu.sis(_kutu(g, g.durak(Gemi.Durum.YANASMA, k * 0.05)), pay, pay)
		for r in tek:
			if r["n"].visible and DenizYolu.icinde(q, r["p"]):
				return true
	return false


func _takas(g: GemiGorsel, b: Vector3) -> bool:
	# iki romorkorden hangisi gemiye bas tarafa, hangisi kic tarafa yakinsa oraya gider; yollari kesismez
	if g.gemi.sivi():
		return false
	var c0: Vector2 = _temas(g, b, 0)[0]
	var c1: Vector2 = _temas(g, b, 1)[0]
	return tek[0]["p"].distance_to(c1) + tek[1]["p"].distance_to(c0) < tek[0]["p"].distance_to(c0) + tek[1]["p"].distance_to(c1)


## Kalkarken romorkor ceken gemi mi, ve i. romorkor onu simdi cekiyor mu?
static func cekilir(gm: Gemi) -> bool:
	return (gm.konteyner() or gm.yukle) and not gm.kacti


func _ceker(i: int, g: GemiGorsel) -> bool:
	var gm := g.gemi
	if gm.durum == Gemi.Durum.CALISMA:
		return gm.oran() > 0.93
	if gm.durum == Gemi.Durum.KAPAMA:
		return true
	if gm.durum != Gemi.Durum.AYRILMA or tek[i]["gemi"] != gm.no:
		return false          # yetisemediyse yuruyen gemiye yanasmaz
	var bas: bool = (i == 0) != bool(_isler.get(gm.no, {"takas": false})["takas"])
	return gm.ilerleme() < ((0.49 if bas else 0.33) if gm.konteyner() else 0.24)


## Romorkorun calisacagi gemi: once yanasan ya da yeni baglanan, yoksa ayrilan. [gemi, yanasma mi, demirde bekleyen var mi]
func _is_bul(i: int, gorseller: Dictionary) -> Array:
	var ayrilan: GemiGorsel = null
	var cekilen: GemiGorsel = null
	var bekleyen := false
	var yuke := false
	if i == REFAKAT:
		for g: GemiGorsel in gorseller.values():
			if g.gemi.durum == Gemi.Durum.AYRILMA and cekilir(g.gemi) and _havuzda(g, 0.0):
				ayrilan = g
		return [ayrilan, false, false]
	for g: GemiGorsel in gorseller.values():
		var gm := g.gemi
		if gm.sivi() != (i == 2):
			continue
		if gm.durum == Gemi.Durum.YANASMA:
			if not _isler.has(gm.no):
				_isler[gm.no] = _is_kur(g)
			_isler[gm.no]["bitis"] = _t + TUTMA
			return [g, true]
		if _isler.has(gm.no) and not _isler[gm.no]["cek"] and gm.durum < Gemi.Durum.AYRILMA:
			return [g, true]
		if i != 2 and cekilir(gm) and _ceker(i, g):
			cekilen = g
		if gm.durum == Gemi.Durum.DEMIR or (gm.durum == Gemi.Durum.GIRIS and gm.ilerleme() > 0.6):
			bekleyen = true
			yuke = yuke or gm.yukle
		if gm.durum == Gemi.Durum.AYRILMA and i != 2 and not gm.kacti and not gm.dev() and _havuzda(g, 90.0) and not (cekilir(gm) and (gm.yukle or tek[REFAKAT]["n"].visible)):
			ayrilan = g
	if cekilen:
		if not _isler.has(cekilen.gemi.no):
			_isler[cekilen.gemi.no] = {"sakin": -1.0, "bitis": INF, "takas": _takas(cekilen, cekilen.simdi()), "cek": true}
		return [cekilen, true]
	return [ayrilan, false, bekleyen, yuke]


## Gemi romorkorlerin gorev alaninda mi? pay: alanin acik deniz kenarindan iceri.
func _havuzda(g: GemiGorsel, pay: float) -> bool:
	if Veri.tasinmis:
		return _su(0).grow(-pay * 0.6).has_point(Vector2(g.position.x, g.position.z))
	return g.position.z > pay - 340.0


## sn saniye sonra bulunmak istedigi yer: [yer, yon, gemiye yaslaniyor mu]
func _hedef(i: int, is_: Array, sn: float) -> Array:
	var g: GemiGorsel = is_[0]
	if g and is_[1]:
		if _isler[g.gemi.no]["takas"]:
			i = 1 - i
		if g.gemi.durum != Gemi.Durum.YANASMA:
			return _temas(g, g.ileride(sn) if g.gemi.durum == Gemi.Durum.AYRILMA and sn > 0.0 else g.simdi(), i) + [true]
		var sakin: float = _isler[g.gemi.no]["sakin"]
		if g.gemi.ilerleme() + sn / g.gemi.sure >= sakin:
			return _temas(g, g.simdi() if sn <= 0.0 else g.ileride(sn), i) + [true]
		var c := _temas(g, g.durak(Gemi.Durum.YANASMA, sakin), i)
		return [_isler[g.gemi.no]["bekle"][i], c[1], false]
	if g and i == REFAKAT:
		# geminin iskele yaninda, kic omuzlugu hizasinda gider; gemi donerken agizda onu bekler
		var q := g.ileride(sn)
		var kesit: bool = g.gemi.ilerleme() + sn / g.gemi.sure < 0.5
		if Veri.tasinmis:
			var ag: Array = _h["refakat_agiz"]
			if kesit:
				return [Vector2(ag[0], ag[1]), PI, false]
			var a := deg_to_rad(q.z)
			var p := Vector2(q.x, q.y) + Vector2(cos(a), -sin(a)) * (g.yari.x + 30.0) * float(_h.get("refakat_yan", 1.0)) - Vector2(sin(a), cos(a)) * g.yari.y * 0.35
			var su := _su(i).grow_individual(-14.0, -14.0, -14.0, -14.0)
			return [_acikta(p.clamp(su.position, su.end), 14.0), a, false]
		var z := clampf(q.y + g.yari.y * 0.35, -326.0, -196.0)
		return [Vector2(clampf(q.x - g.yari.x - 30.0, 36.0, 70.0) if not kesit else 46.0, z), PI, false]
	if g and g.gemi.ilerleme() + sn / g.gemi.sure > 0.36:
		# ayrilan geminin kicinin arkasindan, dumen suyunun iki yaninda
		var q := g.ileride(sn)
		if (_su(i).grow(-10.0 if g.gemi.yukle else -70.0).has_point(Vector2(q.x, q.y)) if Veri.tasinmis else q.y > (-330.0 if g.gemi.yukle else -230.0)):
			var a := deg_to_rad(q.z)
			var p := Vector2(q.x, q.y) - Vector2(sin(a), cos(a)) * (g.yari.y + 36.0) + Vector2(cos(a), -sin(a)) * (17.0 if i == 0 else -17.0)
			var su := _su(i).grow_individual(-14.0, 0.0, -14.0, -14.0)
			return [_acikta(p.clamp(su.position, su.end), 14.0), a, false]
	if is_.size() > 2 and is_[2] and i < 2:
		# demirde gemi var: iskeleden acilip havuzun ortasinda hazir bekler; ihracat gemisi icin havuz agzina iner
		var b: Array = _h["romorkor_hazir"][i + (2 if is_.size() > 3 and is_[3] else 0)]
		return [Vector2(b[0], b[1]), deg_to_rad(b[2]), false]
	return bekleme(i) + [false]


## Baska bir gemi yaslanma yerini kapatiyor mu, ya da birazdan oradan gececek mi?
func _kapali(g: GemiGorsel, c: Array, gorseller: Dictionary) -> bool:
	var y := _yari()
	var k := DenizYolu.kutu(c[0] - Vector2(sin(c[1]), cos(c[1])) * 6.0, c[1], y.x + 2.0, y.y + 8.0)
	for o: GemiGorsel in gorseller.values():
		if o == g:
			continue
		var yolda := o.gemi.durum in [Gemi.Durum.GIRIS, Gemi.Durum.AYRILMA]
		for sn: float in ([0.0, 4.0, 8.0, 12.0] if yolda else [0.0]):
			if DenizYolu.itme(k, DenizYolu.sis(_kutu(o, o.ileride(sn) if yolda else o.simdi()), 3.0, 3.0)) != Vector2.ZERO:
				return true
	return false


## Zaman-yer rotasi: her adimda sekiz yondeki komsu hucreye gecer ya da bekler; o saniyede gemi olacak
## hucreler ve oteki romorkorun rotasi cok pahali, hedefe uzaklik az pahalidir.
## Hesap birkac kareye bolunur: _plan_basla hazirlar, _plan_yurut her karede birkac adim ilerletir.
func _plan_basla(i: int, is_: Array, gorseller: Dictionary) -> void:
	var r: Dictionary = tek[i]
	var y := _yari().y
	var su := _su(i).grow_individual(-y - 1.0, 0.0, -y - 1.0, -y - 1.0)
	if Veri.tasinmis:
		# genis limanda yalniz yol ile hedef arasindaki su taranir
		su = su.intersection(Rect2(r["p"], Vector2.ZERO).expand(_hedef(i, is_, 0.0)[0]).grow(130.0))
	var nx := int(su.size.x / HUCRE) + 1
	var nz := int(su.size.y / HUCRE) + 1
	var kose := Vector2(su.position.x, su.end.y)        # izgara guneybatidan baslar
	var g: GemiGorsel = is_[0]
	var sure := 26.0
	if g and g.gemi.durum == Gemi.Durum.YANASMA:
		sure = g.gemi.sure - g.gemi.t + 9.0
	elif g and not is_[1]:
		sure = clampf(g.gemi.sure - g.gemi.t, 12.0, 40.0)
	var n := clampi(int(sure / ADIM_SN), 8, 36)
	# duran gemiler bir kez isaretlenir
	var dolu := PackedFloat32Array()
	dolu.resize(nx * nz)
	for q: Dictionary in _kara:
		if i == 2 and q.get("sivi_calisir", false):
			continue
		_isaretle(dolu, DenizYolu.sis(q, y + 1.0, y + 1.0), kose, nx, nz)
	var hareketli := []
	for o: GemiGorsel in gorseller.values():
		if o.gemi.durum in [Gemi.Durum.YANASMA, Gemi.Durum.AYRILMA, Gemi.Durum.GIRIS]:
			hareketli.append(o)
		else:
			_isaretle(dolu, DenizYolu.sis(_kutu(o, o.simdi()), y + 1.8, y + 1.8), kose, nx, nz)
	var b := Vector2i(clampi(roundi((r["p"].x - kose.x) / HUCRE), 0, nx - 1), clampi(roundi((kose.y - r["p"].y) / HUCRE), 0, nz - 1))
	var puan := PackedFloat32Array()
	puan.resize(nx * nz)
	puan.fill(INF)
	puan[b.y * nx + b.x] = 0.0
	# oteki romorkor: yolu varsa her adimdaki yeri, duruyorsa durdugu yer
	var oteki := []
	for j: int in r["ekip"]:
		if j == i or not tek[j]["n"].visible:
			continue
		var o: Dictionary = tek[j]
		var duruyor: bool = o["gemi"] != 0 or (absf(o["v"]) < 0.3 and o["p"].distance_to(_plan_yeri(o, 60.0)) < 6.0)
		if duruyor or j < i or _t - o["plan_t"] < 12.0:
			for k in n + 1:
				oteki.append(o["p"] if duruyor else _plan_yeri(o, k * ADIM_SN))
	_is = {"i": i, "is": is_, "k": 1, "n": n, "nx": nx, "nz": nz, "kose": kose, "dolu": dolu, "hareketli": hareketli, "oteki": oteki,
		"puan": puan, "acik": PackedInt32Array([b.y * nx + b.x]), "geri": [], "p0": r["p"], "t0": _t, "kalkis": int(absf(r["v"]) < 3.0), "a0": r["a"], "b": b.y * nx + b.x}


func _plan_yurut(kac: int) -> void:
	var i: int = _is["i"]
	var is_: Array = _is["is"]
	var hareketli: Array = _is["hareketli"]
	if (hareketli + [is_[0]]).any(func(o: Variant) -> bool: return o != null and (not is_instance_valid(o) or o.is_queued_for_deletion())) or _is_eski(is_):
		_is = {}
		tek[i]["plan_sor"] = 0.0
		return
	var y := _yari().y
	var n: int = _is["n"]
	var nx: int = _is["nx"]
	var nz: int = _is["nz"]
	var kose: Vector2 = _is["kose"]
	var dolu: PackedFloat32Array = _is["dolu"]
	var oteki: Array = _is["oteki"]
	var puan: PackedFloat32Array = _is["puan"]
	var acik: PackedInt32Array = _is["acik"]
	var geri: Array = _is["geri"]
	var k0: int = _is["k"]
	var gecen: float = _t - _is["t0"]
	for k in range(k0, mini(k0 + kac, n + 1)):
		var ceza := dolu.duplicate()
		for o: GemiGorsel in hareketli:
			for ek: float in [-0.5, 0.3, 1.1, 1.9]:
				_isaretle(ceza, DenizYolu.sis(_kutu(o, o.ileride((k + ek) * ADIM_SN - gecen)), y + 3.0, y + 3.0), kose, nx, nz)
		var h: Vector2 = _hedef(i, is_, maxf(k * ADIM_SN - gecen, 0.01))[0]
		var ot: Vector2 = oteki[mini(k, oteki.size() - 1)] if not oteki.is_empty() else Vector2(9999, 0)
		var yeni := PackedFloat32Array()
		yeni.resize(nx * nz)
		yeni.fill(INF)
		var g0 := PackedInt32Array()
		g0.resize(nx * nz)
		var liste := PackedInt32Array()
		var yer := PackedFloat32Array()
		yer.resize(nx * nz)
		yer.fill(-1.0)
		for c in acik:
			var cx := c % nx
			var cz := c / nx
			for m in 9:
				# kalkis yerinden ancak o yone donmus ve hizlanmis olunca cikar
				if m > 0 and c == _is["b"] and absf(angle_difference(_is["a0"], atan2(KOMSU[m].x, -KOMSU[m].y))) > (k - _is["kalkis"]) * ADIM_SN * DONUS * 0.8 + 0.5:
					continue
				var x: int = cx + KOMSU[m].x
				var z: int = cz + KOMSU[m].y
				if x < 0 or z < 0 or x >= nx or z >= nz:
					continue
				var e := z * nx + x
				if yer[e] < 0.0:
					var p := Vector2(kose.x + x * HUCRE, kose.y - z * HUCRE)
					yer[e] = ceza[e] + p.distance_to(h) + (4000.0 if p.distance_to(ot) < 28.0 else 0.0)
				var s := puan[c] + yer[e] + (0.0 if m == 0 else 2.0 if m < 5 else 2.9)
				if s < yeni[e]:
					if yeni[e] == INF:
						liste.append(e)
					yeni[e] = s
					g0[e] = c
		geri.append(g0)
		puan = yeni
		acik = liste
	_is["k"] = mini(k0 + kac, n + 1)
	_is["puan"] = puan
	_is["acik"] = acik
	if _is["k"] <= n:
		return
	var son := acik[0]
	for c in acik:
		if puan[c] < puan[son]:
			son = c
	var plan := []
	for k in range(n - 1, -1, -1):
		plan.append(Vector2(kose.x + (son % nx) * HUCRE, kose.y - (son / nx) * HUCRE))
		son = geri[k][son]
	plan.append(_is["p0"])
	plan.reverse()
	# izgara kirikliklarini yumusat
	var yum := plan.duplicate()
	for k in range(1, plan.size() - 1):
		yum[k] = (plan[k - 1] + plan[k] * 2.0 + plan[k + 1]) * 0.25
	tek[i]["plan"] = yum
	tek[i]["plan_t"] = _is["t0"]
	_is = {}


## Yanasan gemi bu arada baglandiysa ya da kalktiysa hesap bastan yapilir.
func _is_eski(is_: Array) -> bool:
	return is_[0] != null and is_[1] and not _isler.has(is_[0].gemi.no)


static func _isaretle(d: PackedFloat32Array, k: Dictionary, kose: Vector2, nx: int, nz: int) -> void:
	var c: float = absf(k["x"].x) * k["a"] + absf(k["z"].x) * k["b"]
	var e: float = absf(k["x"].y) * k["a"] + absf(k["z"].y) * k["b"]
	for z in range(maxi(ceili((kose.y - k["p"].y - e) / HUCRE), 0), mini(floori((kose.y - k["p"].y + e) / HUCRE) + 1, nz)):
		for x in range(maxi(ceili((k["p"].x - c - kose.x) / HUCRE), 0), mini(floori((k["p"].x + c - kose.x) / HUCRE) + 1, nx)):
			if DenizYolu.icinde(k, Vector2(kose.x + x * HUCRE, kose.y - z * HUCRE)):
				d[z * nx + x] = 100000.0


func _plan_yeri(r: Dictionary, sn: float) -> Vector2:
	var pl: Array = r["plan"]
	if pl.is_empty():
		return r["p"]
	var u: float = (_t - r["plan_t"] + sn) / ADIM_SN
	var k := clampi(int(u), 0, pl.size() - 1)
	return pl[k].lerp(pl[mini(k + 1, pl.size() - 1)], clampf(u - k, 0.0, 1.0))


func guncelle(gorseller: Dictionary, dt: float) -> void:
	if dt <= 0.0:
		return
	_t += dt
	_gorseller = gorseller
	for no in _isler.keys():
		if not gorseller.has(no) or gorseller[no].gemi.durum > Gemi.Durum.AYRILMA or (gorseller[no].gemi.durum == Gemi.Durum.AYRILMA and not (_isler[no]["cek"] and gorseller[no].gemi.ilerleme() < 0.5)) or _t > _isler[no]["bitis"]:
			_isler.erase(no)
	var gemi := []
	var d := ""
	for g: GemiGorsel in gorseller.values():
		gemi.append(_kutu(g, g.simdi()))
		d += "%d.%d.%d " % [g.gemi.no, g.gemi.durum, int(_isler.has(g.gemi.no)) + 2 * int(cekilir(g.gemi) and _ceker(0, g)) + int(g.gemi.durum == Gemi.Durum.GIRIS and g.gemi.ilerleme() > 0.6)]
	if d != _durumlar:
		_durumlar = d
		for r in tek:
			r["plan_sor"] = 0.0
	for g: GemiGorsel in gorseller.values():
		if cekilir(g.gemi) and g.gemi.durum == Gemi.Durum.KAPAMA:
			g.gemi.halat_bekler = tek[0]["gemi"] != g.gemi.no or tek[1]["gemi"] != g.gemi.no
		elif g.gemi.durum == Gemi.Durum.DEMIR:
			g.gemi.halat_bekler = g.gemi.rihtim >= 0 and (_mesgul(g) or _yolda_var(g))
	var n := int(ceilf(dt / 0.07))
	for i in tek.size():
		var r: Dictionary = tek[i]
		if not r["n"].visible:
			continue
		var is_ := _is_bul(i, gorseller)
		var h := _hedef(i, is_, 0.0)
		var g: GemiGorsel = is_[0] if h[2] and not _kapali(is_[0], h, gorseller) else null
		var bos: bool = is_[0] == null and not (is_.size() > 2 and is_[2])
		var evde: bool = bos and r["p"].distance_to(h[0]) < 1.0
		r["plan_sor"] -= dt
		# rotasina sadik kalir; ancak cok geride kalirsa ya da rota bitince yenilenir
		if r["plan_sor"] > 0.0 and r["plan_sor"] < 9.0 and r["p"].distance_to(_plan_yeri(r, 0.0)) > 17.0:
			r["plan_sor"] = 0.0
		if _is.is_empty() and not evde and r["gemi"] == 0 and r["plan_sor"] <= 0.0:
			_plan_basla(i, is_, gorseller)
			r["plan_sor"] = 12.0
			plan_say += 1
		for k in n:
			_yuru(i, [h[0], h[1], g], bos, gemi, dt / n)
		_goster(i, gorseller, dt)
	if not _is.is_empty():
		var t0 := Time.get_ticks_usec()
		_plan_yurut(5)
		var us := Time.get_ticks_usec() - t0
		plan_us += us
		plan_en = maxi(plan_en, us)


## h: [yer, yon, yaslanilacak gemi]; evde: is yok, iskeleye donuyor
func _yuru(i: int, h: Array, evde: bool, gemi: Array, dt: float) -> void:
	var r: Dictionary = tek[i]
	var yari := _yari()
	var g: GemiGorsel = h[2]
	# yaslanmis: gemiyle birlikte, ona gore hic oynamadan
	if g and r["gemi"] == g.gemi.no:
		r["fark"] = (r["fark"] as Vector2).move_toward(Vector2.ZERO, YANAL * 0.6 * dt)
		r["afark"] = move_toward(r["afark"], 0.0, 0.25 * dt)
		var eski: Vector2 = r["p"]
		r["p"] = h[0] + r["fark"]
		r["a"] = h[1] + r["afark"]
		r["v"] = (r["p"] - eski).length() / dt
		return
	if r["gemi"] != 0:
		# halati birakip once geri cekilir
		r["gemi"] = 0
		r["geri"] = 14.0
		r["faz"] = 0
		r["v"] = 0.0
	var p: Vector2 = r["p"]
	var a: float = r["a"]
	var pr := Vector2(sin(a), cos(a))
	if r["geri"] > 0.0:
		r["v"] = move_toward(r["v"], -3.2 if r["geri"] > 3.0 else -0.6, IVME * dt)
		r["geri"] += r["v"] * dt
		_adim(i, p + pr * r["v"] * dt, a, gemi, dt)
		if tek[i]["p"] == p:
			r["geri"] = 0.0
		return
	var su := _su(i)
	var genis := su.grow_individual(-yari.y - 1.0, 0.0, -yari.y - 1.0, -yari.y - 1.0)     # burada serbestce doner
	var son: Vector2 = h[0]
	var hiz_h: Vector2 = (son - r["hedef"]) / dt       # hedefin kendi hizi (gemi kayarken)
	if hiz_h.length() > 7.0:
		hiz_h = Vector2.ZERO
		r["faz"] = 0
	r["hedef"] = son
	var fa := angle_difference(a, h[1])
	if not g and not evde:
		r["faz"] = 0
	if r["faz"] == 1:
		if p.distance_to(son) > (90.0 if g else 24.0):
			r["faz"] = 0
		r["v"] = move_toward(r["v"], 0.0, IVME * 1.5 * dt)
		r["w"] = move_toward(r["w"], clampf(fa * 1.2, -DONUS * 0.7, DONUS * 0.7), 0.6 * dt)
		r["yan"] = move_toward(r["yan"], minf(YANAL, 0.15 + p.distance_to(son) * 0.4), 0.6 * dt)
		var bagil := son - p
		var ileri := maxf(bagil.dot(pr), 0.0)
		if g and ileri > 0.6:
			r["gir"] = move_toward(r["gir"], minf(sqrt(2.0 * 0.9 * ileri), 6.0), 1.8 * dt)
			p += pr * minf(r["gir"] * dt, ileri)
		else:
			r["gir"] = 0.0
		_adim(i, (p + hiz_h * dt).move_toward(son, r["yan"] * dt), a + r["w"] * dt, gemi, dt)
		if g and r["p"].distance_to(son) < 0.8 and absf(angle_difference(r["a"], h[1])) < 0.12:
			r["gemi"] = g.gemi.no
			r["fark"] = r["p"] - son
			r["afark"] = angle_difference(h[1], r["a"])
			r["faz"] = 0
		return
	if g and absf(fa) < 0.2:
		var bg := son - p
		if bg.dot(pr) > 2.0 and absf(bg.cross(pr)) < 6.0:
			r["faz"] = 1
			r["gir"] = maxf(r["v"], 0.0)
			return
	# son yaklasma: gemiye 12 m aciktan, duvara donebilecek kadar uzaktan
	var on := son - pr_h(h[1]) * 12.0 if g else _acikta(son.clamp(genis.position, genis.end), yari.y + 1.0, i)
	var yakin := p.distance_to(on)
	var otur := yakin < 20.0 if g else (evde and yakin < 14.0)
	var ara := on if otur else _plan_yeri(r, 3.2)
	var d := ara - p
	var L := d.length()
	var hata := angle_difference(a, atan2(d.x, d.y)) if L > 2.0 else 0.0
	# duvar dibinden ayrilirken donmeden once yana acilir
	var acik := _acikta(p.clamp(genis.position, genis.end), yari.y + 1.0, i)
	if acik.distance_to(p) > 0.3 and L > 2.0:
		r["v"] = move_toward(r["v"], 0.0, IVME * dt)
		r["w"] = move_toward(r["w"], 0.0, 0.6 * dt)
		r["yan"] = move_toward(r["yan"], minf(YANAL * 1.4, 0.4 + acik.distance_to(p) * 0.6), 0.9 * dt)
		_adim(i, p.move_toward(acik, r["yan"] * dt), a, gemi, dt)
		return
	if L < 6.0 and absf(r["v"]) < 2.6 + hiz_h.length():
		r["v"] = move_toward(r["v"], 0.0, IVME * 1.5 * dt)
		r["w"] = move_toward(r["w"], clampf(fa * 1.2, -DONUS * 0.7, DONUS * 0.7), 0.6 * dt)
		r["yan"] = move_toward(r["yan"], minf(YANAL, 0.1 + L * 0.4), 0.6 * dt)
		_adim(i, (p + pr * r["v"] * dt).move_toward(ara, r["yan"] * dt), a + r["w"] * dt, gemi, dt)
		if otur and absf(fa) < 0.08 and L < 2.0:
			r["faz"] = 1
		return
	r["yan"] = 0.0
	r["w"] = move_toward(r["w"], clampf(hata * 1.1, -DONUS, DONUS), 0.7 * dt)
	var enhiz := HIZ * (1.35 if i == REFAKAT else 1.0 + 0.08 * kademe)
	var iste := (minf(enhiz, L / 3.2 * 1.25) if not otur else enhiz) * pow(maxf(cos(clampf(hata * 1.15, -PI, PI)), 0.0), 2.0)
	if otur:
		iste = minf(iste, sqrt(2.0 * IVME * 0.7 * maxf(L - 4.0, 0.0)) + 1.0 + hiz_h.length())
	r["v"] = move_toward(r["v"], iste, IVME * (1.6 if iste < r["v"] else 1.0) * dt)
	_adim(i, p + pr * r["v"] * dt, a + r["w"] * dt, gemi, dt)


static func pr_h(a: float) -> Vector2:
	return Vector2(sin(a), cos(a))


func _bos(k: Dictionary, su: Rect2, oteki: Array) -> bool:
	var c: float = absf(k["x"].x) * k["a"] + absf(k["z"].x) * k["b"]
	var d: float = absf(k["x"].y) * k["a"] + absf(k["z"].y) * k["b"]
	if k["p"].x - c < su.position.x or k["p"].x + c > su.end.x or k["p"].y + d > su.end.y:
		return false
	for q: Dictionary in _kara:
		if absf(k["p"].x - q["p"].x) < c + q["a"] and absf(k["p"].y - q["p"].y) < d + q["b"]:
			return false
	return oteki.all(func(q: Dictionary) -> bool: return DenizYolu.itme(k, q) == Vector2.ZERO)


## Adimi atar; duvara, gemiye ya da oteki romorkore degecekse atmaz.
func _adim(i: int, p: Vector2, a: float, gemi: Array, dt: float) -> void:
	var r: Dictionary = tek[i]
	var yari := _yari()
	var su := _su(i)
	var oteki := []
	for j: int in r["ekip"]:
		if j != i and tek[j]["n"].visible:
			oteki.append(DenizYolu.kutu(tek[j]["p"], tek[j]["a"], yari.x + 0.3, yari.y + 0.3))
	# yaslanma isi yokken gemiden biraz daha acik durur
	var pay_g := 0.4 if r["faz"] == 1 or r["geri"] > 0.0 else 1.6
	var sabit := oteki + gemi.map(func(k: Dictionary) -> Dictionary: return DenizYolu.sis(k, pay_g, pay_g))
	for q: Array in [[p, a], [r["p"], a], [p, r["a"]]]:
		if _bos(DenizYolu.kutu(q[0], q[1], yari.x, yari.y), su, sabit):
			r["p"] = q[0]
			r["a"] = wrapf(q[1], -PI, PI)
			if q[0] != p:
				r["v"] = move_toward(r["v"], 0.0, 4.0 * dt)
			if q[1] != a:
				# donecek yeri yok: en yakin komsudan usulca uzaklasir
				var u := Vector2.ZERO
				for e in sabit:
					var it0 := DenizYolu.itme(DenizYolu.kutu(r["p"], r["a"], yari.y + 1.0, yari.y + 1.0), e)
					if it0.length() > u.length():
						u = it0
				var kp: Vector2 = r["p"] + u.limit_length(1.0) * dt
				if _bos(DenizYolu.kutu(kp, r["a"], yari.x, yari.y), su, sabit):
					r["p"] = kp
			return
	r["w"] = 0.0
	r["v"] = move_toward(r["v"], 0.0, 6.0 * dt)
	# duvara ya da gemiye degiyorsa acilir
	var k := DenizYolu.kutu(r["p"], r["a"], yari.x, yari.y)
	var it := Vector2.ZERO
	for e in sabit:
		it += DenizYolu.itme(k, e)
	var pay := Vector2(absf(k["x"].x) * yari.x + absf(k["z"].x) * yari.y, absf(k["x"].y) * yari.x + absf(k["z"].y) * yari.y)
	r["p"] = (r["p"] + it.limit_length(12.0 * dt)).clamp(su.position + Vector2(pay.x, 0.0), su.end - pay)


func _goster(i: int, gorseller: Dictionary, dt: float) -> void:
	var r: Dictionary = tek[i]
	var n: Node3D = r["n"]
	n.position = Vector3(r["p"].x, _h["su_y"] - 0.25 + sin(_t * 1.6 + i) * 0.1, r["p"].y)
	n.rotation = Vector3(0, r["a"], sin(_t * 1.3 + i * 2.0) * 0.022 - (r["w"] * 0.10 if r["gemi"] == 0 else 0.0))
	r["iz"].guncelle(6.0 if r["gemi"] != 0 else maxf(r["v"], 0.0), dt)
	_halat(r, gorseller.get(r["gemi"]))


## Romorkorun gemiye bagli halati: gemiye bakan ucundan bordaya gerilir.
func _halat(r: Dictionary, g: GemiGorsel) -> void:
	var o: MeshInstance3D = r["halat"]
	o.visible = false
	if g == null:
		return
	var n: Node3D = r["n"]
	var olc: float = r["g"].scale.x
	var y := g.to_local(n.global_position)
	var u := n.to_global(Vector3(0, 3.0, 9.4) * olc)
	var borda := g.to_global(Vector3(signf(y.x) * (g.yari.x - 0.3), 9.6 if g.gemi.dev() else 6.6 if not g.gemi.konteyner() else 5.4, clampf(y.z, 8.0 - g.yari.y, g.yari.y - 14.0)))
	var d := borda - u
	if d.length() > 30.0 or absf(y.x) < g.yari.x + 1.0:
		return
	o.visible = true
	o.position = (u + borda) * 0.5
	o.transform.basis = Basis(Quaternion(Vector3.UP, d.normalized())).scaled_local(Vector3(1, d.length(), 1))
