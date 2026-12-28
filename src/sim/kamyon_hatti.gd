class_name KamyonHatti
extends RefCounted
## Tek yonlu kamyon dongusu: giris kantari, dolum agizlari, cikis kantari.

var no := 0
var yol: Yol
var kamyonlar: Array[Kamyon] = []
var azami := 5
var agiz := 1                       ## acik dolum agzi sayisi
const BARIYER_SN := 0.8

var s_tarti1 := 0.0
var s_tarti2 := 0.0
var s_dolum: Array[float] = []
var _s_bekle := 0.0
var _bekle := 0.0
var gecit: Array = []               ## hemzemin gecitler: [giris s, cikis s]
var tarti_ek := 0.0            ## kantar bozukken elle tartim (sn)
var gecit_kapali := false
var engel: Array[Vector2] = []        ## seritteki araba ve otobusler: [arka s, on s]; gorunum yazar
var kapi_dolu := false              ## hattin basinda araba var
var rng: RandomNumberGenerator      ## bos ise kantarda aksilik cikmaz
var bekleme_ucreti := 0             ## bu adimda bekleme parasi isteyen sofor sayisi
var _e: Dictionary


func kur(n: int, y: Dictionary, e: Dictionary) -> void:
	no = n
	_e = e
	yol = Yol.kur(y["noktalar"], y["kose_yaricap"])
	s_tarti1 = yol.en_yakin(_v(y["kantar_giris"])) + 1.9
	_s_bekle = yol.en_yakin(_v(y["bekleme"]))
	for d in y["dolum"]:
		s_dolum.append(yol.en_yakin(_v(d)) + 3.9)
	s_tarti2 = yol.en_yakin(_v(y["kantar_cikis"]), s_dolum.min()) + 1.9


## Raylarla kesisen yol parcalarini bulur.
func gecit_kur(x: float, yari: float, z0: float, z1: float) -> void:
	var s := 0.0
	var ac := -1.0
	while s <= yol.uzunluk:
		var p := yol.konum(s)
		var icinde := absf(p.x - x) <= yari and p.y >= z0 and p.y <= z1
		if icinde and ac < 0.0:
			ac = s
		elif not icinde and ac >= 0.0:
			gecit.append([ac, s])
			ac = -1.0
		s += 0.5


## Gecidin ustunde arac var mi?
func gecitte() -> bool:
	for k in kamyonlar:
		for g in gecit:
			if k.s + 5.2 > g[0] and k.s - 11.0 < g[1]:
				return true
	for q in engel:
		for g in gecit:
			if q.y > g[0] and q.x < g[1]:
				return true
	return false


static func _v(a: Array) -> Vector2:
	return Vector2(a[0], a[1])


## Yoldaki ve dolumdaki kamyonlarin daha alabilecegi yuk.
func ayrilan() -> float:
	var t := 0.0
	for k in kamyonlar:
		if k.durum <= Kamyon.Durum.DOLUM:
			t += _e["kapasite"] - k.ton
	return t


func dolumdaki(a: int) -> Kamyon:
	for k in kamyonlar:
		if k.durum == Kamyon.Durum.DOLUM and k.agiz == a and k.t > 0.4 and k.yuk != "":
			return k
	return null


func yolla(kno: int) -> bool:
	if _bekle > 0.0 or kapi_dolu or kamyonlar.size() >= azami + int(_e["sira"]):
		return false
	# kuyruk yolun basina kadar uzadiysa yeni tir cikmaz
	if not kamyonlar.is_empty() and kamyonlar[-1].s < float(_e["takip"]):
		return false
	var y := Kamyon.new()
	y.no = kno
	y.v = _e["hiz"]
	kamyonlar.append(y)
	_bekle = _e["cikis_araligi_sn"]
	return true


## Kantari gecmis, cikis kantarini henuz birakmamis arac sayisi.
func iceride() -> int:
	var n := 0
	for k in kamyonlar:
		if k.durum >= Kamyon.Durum.DOLUMA:
			n += 1
	return n


## Giris kapisinda duran kamyonlar (ilk siradaki basta).
func sira() -> Array[Kamyon]:
	return kamyonlar.filter(func(k: Kamyon) -> bool: return k.durum <= Kamyon.Durum.TARTI_BOS and k.bekle > 1.5)


func arizali() -> Kamyon:
	for k in kamyonlar:
		if k.ariza > 0.0:
			return k
	return null


func _aksilik(k: Kamyon, oran: String, neden: String) -> void:
	if rng and rng.randf() < float(_e[oran]):
		k.ek = float(_e["aksilik_sn"])
		k.ek_neden = neden


## doldur(kamyon, dt) -> bitti mi; sat(kamyon) cikis kantarinda cagrilir.
func ilerlet(dt: float, doldur: Callable, sat: Callable) -> void:
	_bekle -= dt
	bekleme_ucreti = 0
	var on_s := INF
	var ic := iceride()
	for k in kamyonlar:
		var hedef := INF
		k.t += dt
		match k.durum:
			Kamyon.Durum.GELIYOR:
				hedef = s_tarti1
				if k.s >= s_tarti1 - 0.15:
					k.durum = Kamyon.Durum.TARTI_BOS
					k.t = 0.0
					_aksilik(k, "evrak_olasi", "TIR_EVRAK")
			Kamyon.Durum.TARTI_BOS:
				hedef = s_tarti1
				# sahada yer yoksa sira kapida uzar
				if k.t >= _e["tarti_sn"] + k.ek + tarti_ek and ic < maxi(azami - int(_e["yolda_pay"]), 2):
					k.durum = Kamyon.Durum.DOLUMA
					k.t = 0.0
					k.ek = 0.0
					ic += 1
			Kamyon.Durum.DOLUMA:
				if k.agiz < 0:
					hedef = _s_bekle
					if k.s > _s_bekle - 14.0:
						k.agiz = _agiz_sec(k)
				if k.agiz >= 0:
					hedef = s_dolum[k.agiz]
					if k.s >= hedef - 0.15:
						k.durum = Kamyon.Durum.DOLUM
						k.t = 0.0
			Kamyon.Durum.DOLUM:
				hedef = s_dolum[k.agiz]
				if k.t > 0.4 and doldur.call(k, dt):
					k.durum = Kamyon.Durum.KANTARA
			Kamyon.Durum.KANTARA:
				hedef = s_tarti2
				if k.s >= s_tarti2 - 0.15:
					k.durum = Kamyon.Durum.TARTI_DOLU
					k.t = 0.0
					_aksilik(k, "fazla_olasi", "TIR_FAZLA")
			Kamyon.Durum.TARTI_DOLU:
				hedef = s_tarti2
				if k.t >= _e["tarti_sn"] + k.ek + tarti_ek:
					k.ek = 0.0
					sat.call(k)
					k.durum = Kamyon.Durum.GIDIYOR
					k.t = 0.0
		# bariyer kalkana kadar kantarda bekler
		if k.t < BARIYER_SN:
			if k.durum == Kamyon.Durum.DOLUMA and k.s < s_tarti1 + 1.0:
				hedef = s_tarti1
			elif k.durum == Kamyon.Durum.GIDIYOR and k.s < s_tarti2 + 1.0:
				hedef = s_tarti2
		if k.ariza > 0.0:
			k.ariza = maxf(0.0, k.ariza - dt)
			hedef = k.s
		for g in gecit:
			var on: float = g[0] - 7.5
			# kapaliysa ya da ilerisi doluysa, durabilecek mesafedeyse gecidin onunde bekler
			if gecit_kapali or on_s - float(_e["takip"]) < g[1] + 11.5:
				if k.s <= on + 0.1 and on - k.s >= k.v * k.v / (2.0 * _e["ivme"]) * 0.85 - 0.1:
					hedef = minf(hedef, on)
		# hareket: hedefte dur, onundekini takip et
		var son := minf(hedef, on_s - float(_e["takip"]))
		for q in engel:
			if q.x > k.s + 4.0:
				son = minf(son, q.x - 6.6)
		var mes := maxf(0.0, son - k.s)
		var v_izin := minf(_e["hiz"], sqrt(2.0 * _e["ivme"] * mes))
		k.v = minf(v_izin, k.v + _e["ivme"] * dt)
		k.s = minf(k.s + k.v * dt, maxf(son, k.s))
		if mes < 0.12:
			k.v = 0.0
			k.s = maxf(k.s, son) if son < INF else k.s
		if k.durum <= Kamyon.Durum.TARTI_BOS and k.v < 0.3:
			var b := k.bekle
			k.bekle += dt
			if floorf(k.bekle / float(_e["ucret_sn"])) > floorf(b / float(_e["ucret_sn"])):
				bekleme_ucreti += 1
		on_s = k.s
	if not kamyonlar.is_empty() and kamyonlar[0].s >= yol.uzunluk - 0.5:
		kamyonlar.remove_at(0)


## Uzak agiz bossa ona, yakin agiz doluysa beklemeye.
func _agiz_sec(k: Kamyon) -> int:
	var dolu := [false, false]
	for q in kamyonlar:
		if q != k and q.agiz >= 0 and q.durum <= Kamyon.Durum.KANTARA:
			if q.durum <= Kamyon.Durum.DOLUM or q.s < s_dolum[q.agiz] + 13.0:
				dolu[q.agiz] = true
	if dolu[0]:
		return -1
	if agiz < 2:
		return 0
	return 0 if dolu[1] else 1
