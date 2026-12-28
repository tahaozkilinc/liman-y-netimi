class_name KonteynerSahasi
extends RefCounted
## Konteyner terminali: STS vincler, terminal cekicileri, istif makineleri, saha yiginlari ve dis tirlar.
## Butun konumlar burada hesaplanir; gorsel katman yalniz okur.
##
## Kutu: {"no", "sg" sogutmali, "ih" ihrac, "r" renk, "cikis" alinma zamani, "isi" fissiz gecen sn, "bozuk"}
## Yigin sirasi: bolme x 3 + sira. Sira 0 rihtim tarafi, 2 tir tarafi.

const Y := 2.8                 ## kutu yuksekligi
const ARAC_Y := 1.32           ## sasi ustu
const MAK_ARA := 27.0          ## ayni seritteki iki istif makinesi arasi en az, m
const SAKLA := ["hizli", "duzelt", "duzenle_kalan", "_kutu_no", "_arac_no", "_tir_bekle", "toplam_ithal", "toplam_ihrac", "gec_tir", "bozulan"]

var acik := false
var hizli := false                      ## istif kurali: hizli (en yakin yer) ya da duzenli
var duzelt := false                     ## oyuncu yanlis istifleri duzelttiriyor
var duzenle_kalan := 0                  ## saha duzenlemede kalan hamle
var yigin: Array = []                   ## [kutu, ...] alttan uste
var rez: PackedInt32Array = []          ## yolda olan kutulara ayrilan yer
var kat := 3
var kuru := {}                          ## acik kuru bolmeler
var soguk := {}                         ## acik fisli bolmeler
var vincler: Array = []
var makine: Array = []                  ## cift sira: rihtim tarafi, tek sira: tir tarafi; 2 ve 3 ayni seridin dogusunda calisir
var cekiciler: Array = []
var tirlar: Array = []
var halka: Yol
var tir_yol: Yol
var surum := 0                          ## saha yiginlari degisince artar
var toplam_ithal := 0
var toplam_ihrac := 0
var gec_tir := 0
var bozulan := 0
var dolu := false                       ## saha doldugu icin vinc bekliyor

var _d: Dictionary
var _h: Dictionary
var _cekici_n := 3
var _tir_n := 3
var _sts_hiz := 1.0
var _mak_hiz := 1.0
var _mak_n := 2
var _hata := 0.1
var _oto := false
var _kutu_no := 0
var _arac_no := 0
var _tir_bekle := 0.0
var _s_odeme := 0.0
var _yol_ceza := {}


func kur(d: Dictionary, h: Dictionary) -> void:
	_d = d
	_h = h
	for i in int(h["bolme"]["adet"]) * 3:
		yigin.append([])
	rez.resize(yigin.size())
	halka = Yol.kur(h["halka"], 7.0)
	tir_yol = Yol.kur(h["tir_yolu"]["noktalar"], h["tir_yolu"]["kose_yaricap"])
	var o: Array = h["tir_yolu"]["odeme"]
	_s_odeme = tir_yol.en_yakin(Vector2(o[0], o[1]), tir_yol.uzunluk * 0.6)
	_vinc_ekle()
	for i in 2:
		_makine_ekle()


func _vinc_ekle() -> void:
	var i := vincler.size()
	vincler.append({"x": float(_h["sts"]["park"][i]), "z": 12.0, "y": 19.0, "kutu": {}, "faz": "bos", "hedef": -1, "arac": -1, "t": 0.0,
		"neden": "BEKLE_GEMI", "tasinan": 0, "gb": -1, "olcum": 0.0, "engel": false})


## Yeni istif makinesi sahanin dogu ucundan girer; orada is suruyorsa bekler.
func _makine_ekle() -> void:
	var i := makine.size()
	var x := 100.0 if i < 2 else bolme_x(int(_h["bolme"]["adet"]) - 1)
	if i >= 2:
		var o: Dictionary = makine[i - 2]
		if (o["alan"][1] if not o["alan"].is_empty() else o["x"]) > x - MAK_ARA:
			return
	makine.append({"x": x, "z": float(_h["istif_z"][i % 2]), "yaw": PI / 2, "uz": 7.0, "y": 0.4, "kutu": {}, "is": [], "kilit": {}, "gorev": "", "tasinan": 0, "hiz": {}, "alan": []})


func uygula(gl: Gelistirme) -> void:
	acik = gl.deger("konteyner", "acik") > 0.0
	_sts_hiz = gl.deger("sts", "hiz")
	_mak_hiz = gl.deger("istifci", "hiz")
	_mak_n = int(gl.deger("istifci", "adet"))
	_cekici_n = int(gl.deger("cekici", "adet"))
	_tir_n = int(gl.deger("kapi", "tir"))
	_hata = gl.deger("tos", "hata") / 100.0
	_oto = gl.deger("tos", "oto") > 0.0
	kat = int(gl.deger("saha", "kat"))
	kuru.clear()
	soguk.clear()
	for i in int(gl.deger("saha", "bolme")):
		kuru[int(_h["kuru_sira"][i])] = true
	for i in int(gl.deger("soguk", "bolme")):
		soguk[int(_h["soguk_sira"][i])] = true
	if gl.deger("sts2", "acik") > 0.0 and vincler.size() < 2:
		_vinc_ekle()
	if acik:
		while cekiciler.size() < _cekici_n:
			# yeni cekici donus seridindeki ilk bosluga girer
			var s := _bosluk()
			cekiciler.append({"no": _yeni_no(), "s": s, "v": 0.0, "kutu": {}, "is": "", "vinc": -1, "yer": -1, "ist": -1, "t": 0.0, "dur": s, "vardi": false})


## Halkada digerlerinden en uzak nokta.
func _bosluk() -> float:
	var iyi := _s_serit(24.0)
	var en := 0.0
	var s := 0.0
	while s < halka.uzunluk and not cekiciler.is_empty():
		var d := INF
		for c in cekiciler:
			var u := fposmod(s - c["s"], halka.uzunluk)
			d = minf(d, minf(u, halka.uzunluk - u))
		if d > en:
			en = d
			iyi = s
		s += 4.0
	return iyi


func _yeni_no() -> int:
	_arac_no += 1
	return _arac_no


# ------------------------------------------------------------------ olculer
func bolme_x(b: int) -> float:
	return float(_h["bolme"]["x0"]) + b * float(_h["bolme"]["ara"])


func yer_konum(i: int, k: int) -> Vector3:
	return Vector3(bolme_x(i / 3), k * Y, float(_h["sira_z"][i % 3]))


func gemi_bolme_x(b: int, gx: float) -> float:
	return gx + float(_h["gemi_z"][b])


## Gemideki yuvanin yerel konumu (yuva = bolme x sira x kat).
func gemi_yuva(i: int) -> Vector3:
	var n := int(_h["gemi_sira"])
	var b := i / 100
	var r := (i % 100) / 10
	return Vector3((r - (n - 1) * 0.5) * 2.88, float(_h["gemi_y"]) + (i % 10) * Y, float(_h["gemi_z"][b]))


func _yuva_z(i: int, gz: float) -> float:
	return gz - gemi_yuva(i).x


func _yuva_y(i: int, su: float) -> float:
	return gemi_yuva(i).y + su


## Rihtim seridinde sasi ortasi x'e gelen yol uzunlugu.
func _s_rihtim(x: float) -> float:
	return halka.en_yakin(Vector2(x + 4.9, _h["serit"][0]), 0.0) if x + 4.9 >= 100.0 else halka.en_yakin(Vector2(x + 4.9, _h["serit"][0]), halka.uzunluk * 0.6)


func _s_serit(x: float) -> float:
	return halka.en_yakin(Vector2(x - 4.9, _h["serit"][1]))


func _s_tir(x: float) -> float:
	return tir_yol.en_yakin(Vector2(x - 4.9, _h["tir_z"]))


func kapasite() -> int:
	return (kuru.size() + soguk.size()) * 3 * kat


func kutu_sayisi(ihrac := -1, sg := -1) -> int:
	var n := 0
	for y in yigin:
		for k in y:
			if (ihrac < 0 or int(k["ih"]) == ihrac) and (sg < 0 or int(k["sg"]) == sg):
				n += 1
	return n


func bos_yer(sg := false) -> int:
	var n := 0
	for b in (soguk if sg else kuru):
		for r in 3:
			n += kat - yigin[b * 3 + r].size() - rez[b * 3 + r]
	return n


## Ustunde daha gec cikacak kutu olan kutu sayisi: her biri fazladan aktarma demek.
func gomulu() -> int:
	var n := 0
	for y in yigin:
		for i in y.size():
			for j in range(i + 1, y.size()):
				if y[j]["cikis"] > y[i]["cikis"] + 1.0:
					n += 1
					break
	return n


## Fissiz bolmede duran sogutmali kutular: [[yigin, kat], ...]
func yanlislar() -> Array:
	var l := []
	for i in yigin.size():
		if soguk.has(i / 3):
			continue
		for k in yigin[i].size():
			if yigin[i][k]["sg"] and not yigin[i][k]["bozuk"]:
				l.append([i, k])
	return l


func bekleyen_tir() -> int:
	return tirlar.filter(func(t: Dictionary) -> bool: return t["durum"] == 1).size()


func _bul(no: int) -> int:
	for i in yigin.size():
		for k in yigin[i]:
			if k["no"] == no:
				return i
	return -1


# ------------------------------------------------------------------ gemi
## Yeni gelen konteyner gemisinin yuku.
func gemi_yukle(g: Gemi, n: int, ihrac: int, sim: LimanSim) -> void:
	g.tur = "konteyner"
	var kap: int = int(_h["gemi_sira"]) * int(_h["gemi_kat"]) * _h["gemi_z"].size()
	n = clampi(n, 6, kap)
	var sgn := mini(int(roundf(n * float(_d["soguk_oran"]))), int(soguk.size() * 3 * kat * 0.55))
	var sira := []
	for k in int(_h["gemi_kat"]):
		for r in [3, 2, 4, 1, 5, 0, 6]:
			for b in _h["gemi_z"].size():
				sira.append(b * 100 + r * 10 + k)
	for i in n:
		var q := _kutu(sim, i * 7 % n < sgn, false)
		q["yuva"] = sira[i]
		if i * 13 % 20 < 12:
			q["m"] = g.hat()     # kutularin cogu geminin kendi hattinindir
		g.kutular.append(q)
	g.ihrac = ihrac
	g.hareket_ilk = n + ihrac


func _kutu(sim: LimanSim, sg: bool, ih: bool) -> Dictionary:
	_kutu_no += 1
	return {"no": _kutu_no, "sg": sg, "ih": ih, "r": sim.rng.randi() % 14, "cikis": 1.0e9, "isi": 0.0, "bozuk": false, "tir": false}


## Gemi baglaninca: sahadaki ihrac kutularindan bu gemiye binecekler belirlenir.
func gemi_basla(g: Gemi) -> void:
	var l := []
	for y in yigin:
		for k in y:
			if k["ih"]:
				l.append(k["no"])
	g.ihrac_no = l.slice(0, g.ihrac)
	g.ihrac = g.ihrac_no.size()
	g.hareket_ilk = g.kutular.size() + g.ihrac


## Yeni gemi cagirmak icin sahada yer var mi?
func yer_var(n: float) -> bool:
	return bos_yer() >= int(n * 0.9) + kat


func bosta() -> bool:
	return vincler.all(func(v: Dictionary) -> bool: return v["kutu"].is_empty() and v["faz"] == "bos")


## Hareket basina ortalama sure (sn): vinc, cekici ve istif makinesinden yavas olani.
func hareket_sn() -> float:
	var sts := 15.5 / _sts_hiz / vincler.size()
	var mak := float(_d["istif"]["is_sn"]) / _mak_c() / (float(_d["hizli_c"]) if hizli else 1.0) / (1.1 if makine.size() > 2 else 1.0)
	var cek := 60.0 / _cekici_n
	return maxf(sts, maxf(mak, cek))


## Gemi isini en cok yavaslatan halka: STS, MAKINE, CEKICI ya da SAHA.
func darbogaz() -> String:
	if dolu or not yer_var(4.0):
		return "SAHA"
	var h := hareket_sn()
	if h <= 60.0 / _cekici_n + 0.01:
		return "CEKICI"
	return "STS" if h <= 15.5 / _sts_hiz / vincler.size() + 0.01 else "MAKINE"


# ------------------------------------------------------------------ adim
func ilerlet(dt: float, sim: LimanSim) -> void:
	if not acik:
		return
	var g := sim.rihtimdaki_gemi(2)
	if g and g.durum != Gemi.Durum.CALISMA:
		g = null
	_cekici_adim(dt, sim, g)
	for i in vincler.size():
		_vinc(i, dt, sim, g)
	_tir_adim(dt, sim)
	if makine.size() < _mak_n:
		_makine_ekle()
	for i in makine.size():
		if not sim.olaylar.bozuk.has("mak%d" % i):
			_makine(i, dt, sim)
	_isi(dt, sim)


func _isi(dt: float, sim: LimanSim) -> void:
	for q in yanlislar():
		var k: Dictionary = yigin[q[0]][q[1]]
		var once: float = k["isi"]
		k["isi"] = once + dt
		if k["isi"] >= float(_d["bozulma_sn"]):
			k["bozuk"] = true
			bozulan += 1
			sim._isle("demuraj", -float(_d["bozulma_ceza"]))
			sim.itibar_degis(float(_d["bozulma_itibar"]))
			sim.para_geldi.emit(-float(_d["bozulma_ceza"]), yer_konum(q[0], q[1] + 1))
			sim.bildirim.emit("BILDIRIM_BOZULDU", ["$" + Tema.sayi(_d["bozulma_ceza"])], "kotu")
		elif once < 1.0 and k["isi"] >= 1.0:
			sim.bildirim.emit("BILDIRIM_YANLIS_ISTIF", [], "uyari")
			sim.olay.emit("yanlis_istif", 1)
	if duzelt and yanlislar().is_empty():
		duzelt = false


# ------------------------------------------------------------------ yer secimi
## Kutu icin en uygun yigin; -1 yer yok. x: makinenin yeri. haric: bu yigina konmaz.
func _yer_sec(k: Dictionary, x: float, hizli_mi: bool, haric := -1) -> int:
	var iyi := -1
	var puan := INF
	for b in (soguk if k["sg"] else kuru):
		for r in 3:
			var i: int = b * 3 + r
			var boy: int = yigin[i].size() + rez[i]
			if boy >= kat or i == haric:
				continue
			var p: float = absf(bolme_x(b) - x) * 0.12 + r * 0.05 + _yol_ceza.get(b, 0.0)
			if not hizli_mi:
				p += boy * 0.4
				if rez[i] > 0:
					p += 2.5
				if not yigin[i].is_empty():
					var t: Dictionary = yigin[i][-1]
					if t["ih"] != k["ih"]:
						p += 40.0
					elif t["cikis"] < k["cikis"] - 1.0:
						p += 25.0
			if p < puan:
				puan = p
				iyi = i
	return iyi


## Sahaya giren kutunun yeri: kurala ve operator hatasina gore.
func _giris_yeri(k: Dictionary, x: float, sim: LimanSim) -> int:
	# gomulu kutunun ustu acilabilsin diye hep biraz bos yer kalir
	if bos_yer(k["sg"]) <= (kat - 1 if k["sg"] else kat):
		return -1
	var h := _hata * (float(_d["hata_hizli_c"]) if hizli else 1.0)
	if k["sg"] and sim.rng.randf() < h and bos_yer() > kat + 2:
		# yanlis istif: sogutmali kutu fissiz bolmeye
		var kopya := k.duplicate()
		kopya["sg"] = false
		return _yer_sec(kopya, x, true)
	return _yer_sec(k, x, hizli or sim.rng.randf() < h)


# ------------------------------------------------------------------ STS vinci
func _git(v: Dictionary, tz: float, ty: float, dt: float) -> bool:
	var s: Dictionary = _d["sts"]
	var guv: float = s["guvenli_y"]
	var vk := float(s["kaldirma"]) * _sts_hiz * dt
	var va := float(s["araba"]) * _sts_hiz * dt
	var uzak := absf(v["z"] - tz)
	if uzak > 0.05:
		v["y"] = move_toward(v["y"], guv, vk)
		if v["y"] > guv - 1.5:
			v["z"] = move_toward(v["z"], tz, va)
		return false
	v["z"] = tz
	v["y"] = move_toward(v["y"], ty, vk)
	return absf(v["y"] - ty) < 0.01


func _bolme_benim(vi: int, b: int) -> bool:
	return vincler.size() < 2 or (b < 3) == (vi == 0)


func _gemi_sec(vi: int, g: Gemi) -> int:
	var iyi := -1
	var puan := INF
	for i in g.kutular.size():
		var y: int = g.kutular[i]["yuva"]
		if not _bolme_benim(vi, y / 100):
			continue
		# bolme bolme, ustten alta, deniz tarafindan rihtima
		var p := (y / 100) * 1000.0 - (y % 10) * 100.0 + (y % 100) / 10
		if p < puan:
			puan = p
			iyi = i
	return iyi


func _bos_yuva(vi: int, g: Gemi) -> int:
	for b in _h["gemi_z"].size():
		if not _bolme_benim(vi, b):
			continue
		for k in int(_h["gemi_kat"]):
			for r in int(_h["gemi_sira"]):
				var y: int = b * 100 + r * 10 + k
				if not g.yuklenen.any(func(q: Dictionary) -> bool: return q["yuva"] == y):
					return y
	return -1


func _cekici_vincte(vi: int, isi: String) -> Dictionary:
	for c in cekiciler:
		if c["is"] == isi and c["vinc"] == vi and c["vardi"]:
			return c
	return {}


## Koprunun gidecegi bolmede diger vince yer var mi? Varsa yurur.
func _kopru(vi: int, x: float, dt: float) -> bool:
	var v: Dictionary = vincler[vi]
	v["engel"] = false
	if absf(v["x"] - x) < 0.02:
		return true
	var yeni := move_toward(v["x"], x, float(_d["sts"]["kopru"]) * _sts_hiz * dt)
	for i in vincler.size():
		if i != vi:
			var o: float = vincler[i]["x"]
			if absf(yeni - o) < float(_d["sts"]["aralik"]) and absf(yeni - o) < absf(v["x"] - o):
				v["engel"] = true
				v["neden"] = "KOPRU_ENGEL"
				return false
	v["x"] = yeni
	return absf(yeni - x) < 0.02


func _vinc(vi: int, dt: float, sim: LimanSim, g: Gemi) -> void:
	var v: Dictionary = vincler[vi]
	var su: float = sim._h["su_y"] - 1.0
	var gx: float = sim._h["rihtimlar"][2]["x"]
	var gz: float = sim._h["rihtimlar"][2]["z"]
	v["t"] += dt
	v["olcum"] = lerpf(v["olcum"], 0.0, dt / 40.0)
	match v["faz"]:
		"bos":
			v["neden"] = "BEKLE_GEMI"
			if not _git(v, 12.0 if g == null else v["z"], float(_d["sts"]["guvenli_y"]), dt) and v["y"] < float(_d["sts"]["guvenli_y"]) - 1.6:
				return
			if g == null:
				v["gb"] = -1
				_kopru(vi, float(_h["sts"]["park"][vi]), dt)
				return
			var i := _gemi_sec(vi, g)
			if i >= 0:
				var b: int = g.kutular[i]["yuva"] / 100
				v["gb"] = b
				v["neden"] = "KOPRU_BOLME"
				if not _kopru(vi, gemi_bolme_x(b, gx), dt):
					return
				v["hedef"] = g.kutular[i]["no"]
				v["faz"] = "al_gemi"
				v["t"] = 0.0
				return
			# bosaltma bitti: yukleme
			var y := _bos_yuva(vi, g)
			if y < 0 or not (g.ihrac_no.size() > 0 or cekiciler.any(func(c: Dictionary) -> bool: return c["vinc"] == vi and c["is"] in ["ihrac_al", "yukle"])):
				v["neden"] = "BEKLE_BITTI" if g.kutular.is_empty() else "BEKLE_DIGER"
				v["gb"] = -1
				# bosta kalan vinc digerine yer acar
				_kopru(vi, float(_h["sts"]["park"][vi]), dt)
				return
			v["gb"] = y / 100
			v["neden"] = "KOPRU_BOLME"
			if not _kopru(vi, gemi_bolme_x(y / 100, gx), dt):
				return
			v["neden"] = "BEKLE_CEKICI"
			_git(v, 12.0, float(_d["sts"]["guvenli_y"]), dt)
			var c := _cekici_vincte(vi, "yukle")
			if not c.is_empty():
				v["arac"] = c["no"]
				v["hedef"] = y
				v["faz"] = "al_arac"
		"al_gemi":
			v["neden"] = "KUTU_INDIRIYOR"
			var i := -1
			if g:
				for j in g.kutular.size():
					if g.kutular[j]["no"] == v["hedef"]:
						i = j
			if i < 0:
				v["faz"] = "bos"
				return
			var yv: int = g.kutular[i]["yuva"]
			if _git(v, _yuva_z(yv, gz), _yuva_y(yv, su), dt):
				if v["t"] < 0.0:
					return
				v["kutu"] = g.kutular[i]
				g.kutular.remove_at(i)
				v["t"] = -float(_d["sts"]["kilit"]) / _sts_hiz
				v["faz"] = "koy_arac"
		"koy_arac":
			if v["t"] < 0.0:
				return
			var c := _cekici_vincte(vi, "bosalt")
			if c.is_empty():
				v["neden"] = "BEKLE_SAHA" if dolu else "BEKLE_CEKICI"
				_git(v, 12.0, 7.0, dt)
			elif _git(v, 12.0, ARAC_Y, dt):
				var k: Dictionary = v["kutu"]
				c["kutu"] = k
				v["kutu"] = {}
				k.erase("yuva")
				var ck: Array = _d["kutu_cikis_sn"]
				k["cikis"] = sim.zaman + sim.rng.randf_range(ck[0], ck[1]) * (0.6 if k["sg"] else 1.0)
				c["is"] = "yer_bul"
				c["vardi"] = false
				v["tasinan"] += 1
				v["olcum"] += 1.0 / 40.0
				v["faz"] = "bos"
				toplam_ithal += 1
				_hareket(sim, g, "kutu_indirildi")
		"al_arac":
			v["neden"] = "KUTU_YUKLUYOR"
			var c := {}
			for q in cekiciler:
				if q["no"] == v["arac"]:
					c = q
			if c.is_empty() or c["kutu"].is_empty() or g == null:
				v["faz"] = "bos"
				return
			if _git(v, 12.0, ARAC_Y, dt):
				v["kutu"] = c["kutu"]
				c["kutu"] = {}
				c["is"] = ""
				c["vinc"] = -1
				v["t"] = -float(_d["sts"]["kilit"]) / _sts_hiz
				v["faz"] = "koy_gemi"
		"koy_gemi":
			if v["t"] < 0.0 or g == null:
				return
			if _git(v, _yuva_z(v["hedef"], gz), _yuva_y(v["hedef"], su), dt):
				var k: Dictionary = v["kutu"]
				k["yuva"] = v["hedef"]
				g.yuklenen.append(k)
				v["kutu"] = {}
				v["tasinan"] += 1
				v["olcum"] += 1.0 / 40.0
				v["faz"] = "bos"
				toplam_ihrac += 1
				_hareket(sim, g, "ihrac_yuklendi")
				_odeme(sim, k, false, Vector3(v["x"], 16.0, gz))


func _hareket(sim: LimanSim, g: Gemi, olay: String) -> void:
	sim._isle("isletme", -float(_d["ucret"]["tasima"]))
	sim.olay.emit(olay, 1)
	sim.xp_ekle(float(_d["tecrube"]["kutu"]))
	if g:
		g.kazanc += float(_d["ucret"]["ithal" if olay == "kutu_indirildi" else "ihrac"])


func _odeme(sim: LimanSim, k: Dictionary, gec: bool, yer: Vector3) -> void:
	var u: Dictionary = _d["ucret"]
	if k["bozuk"]:
		return
	var t: float = float(u["ihrac" if k["ih"] else "ithal"]) * (float(u["soguk"]) if k["sg"] else 1.0) * (float(u["gec_c"]) if gec else 1.0)
	t = roundf(t * sim.itibar_carpani() * sim.gelir_carpani() / 10.0) * 10.0
	sim._isle("konteyner", t)
	sim.gelir_gecmisi.append(Vector2(sim.zaman, t))
	sim.para_geldi.emit(t, yer)
	sim.olay.emit("para_kazanildi", t)


# ------------------------------------------------------------------ terminal cekicileri
func _ileri(a: float, b: float) -> float:
	## halkada a'dan b'ye ileri mesafe
	var d := fposmod(b - a, halka.uzunluk)
	return 0.0 if d > halka.uzunluk - 0.6 else d


func _cekici_adim(dt: float, sim: LimanSim, g: Gemi) -> void:
	_cekici_isle(sim, g)
	var ce: Dictionary = _d["cekici"]
	var calisan := cekiciler.any(func(c: Dictionary) -> bool: return c["is"] != "")
	for c in cekiciler:
		var hedef := INF
		match c["is"]:
			"bosalt", "yukle":
				var v: Dictionary = vincler[c["vinc"]]
				var gx: float = sim._h["rihtimlar"][2]["x"]
				hedef = _s_rihtim(gemi_bolme_x(v["gb"], gx) if v["gb"] >= 0 else float(v["x"]))
				c["dur"] = hedef
			"istif", "ihrac_al", "yer_bul":
				hedef = c["dur"]
			_:
				if not calisan and g == null:
					hedef = _s_serit(24.0)
		if sim.olaylar.bozuk.has("cek%d" % c["no"]):
			hedef = c["s"]
		var L := halka.uzunluk
		var mes := INF
		if hedef < INF:
			mes = _ileri(c["s"], hedef)
		var on := INF
		for q in cekiciler:
			if q["no"] != c["no"]:
				var d := fposmod(q["s"] - c["s"], L)
				on = minf(on, d - float(ce["takip"]))
		var yol := maxf(0.0, minf(mes, on))
		var vm: float = ce["hiz"]
		var a: float = ce["ivme"]
		c["v"] = minf(minf(vm, sqrt(2.0 * a * yol)), c["v"] + a * dt)
		c["s"] = fposmod(c["s"] + minf(c["v"] * dt, yol), L)
		if yol < 0.05:
			c["v"] = 0.0
		c["vardi"] = mes < 0.12 and c["is"] in ["bosalt", "yukle", "istif", "ihrac_al"]
		c["t"] = c["t"] + dt if c["vardi"] else 0.0


## Vincin bu gemiden daha indirecegi kutu sayisi (elindeki dahil).
func _inecek(vi: int, g: Gemi) -> int:
	var n := 1 if vincler[vi]["faz"] == "koy_arac" else 0
	for q in g.kutular:
		if _bolme_benim(vi, q["yuva"] / 100):
			n += 1
	return n


## Bosta kalan cekicilere is, yuklu olanlara sahada yer bulur.
func _cekici_isle(sim: LimanSim, g: Gemi) -> void:
	dolu = false
	for c in cekiciler:
		if c["is"] == "yer_bul":
			var k: Dictionary = c["kutu"]
			var x: float = vincler[c["vinc"]]["x"] if c["vinc"] >= 0 else 100.0
			# serit tek yonlu: ondeki cekicinin durdugu yerin ilerisine giden arkasinda kalir
			_yol_ceza.clear()
			for q in cekiciler:
				if q["is"] == "istif" and _ileri(c["s"], q["s"]) < _ileri(c["s"], q["dur"]) + 1.0:
					for b in int(_h["bolme"]["adet"]):
						if _ileri(c["s"], _s_serit(bolme_x(b))) > _ileri(c["s"], q["dur"]) - 26.0:
							_yol_ceza[b] = _yol_ceza.get(b, 0.0) + 4.0
			var i := _giris_yeri(k, x if hizli else clampf(makine[0]["x"], 40.0, 180.0), sim)
			_yol_ceza.clear()
			if i < 0:
				dolu = true
				c["dur"] = _s_serit(150.0)
				continue
			rez[i] += 1
			c["yer"] = i
			c["dur"] = _s_serit(bolme_x(i / 3))
			c["is"] = "istif"
			c["vinc"] = -1
	if g == null:
		for c in cekiciler:
			if c["is"] == "bosalt":
				c["is"] = ""
				c["vinc"] = -1
		return
	for c in cekiciler:
		# yer bekleyen vincin bos cekicisi seridi kapatmasin
		if c["is"] == "bosalt" and vincler[c["vinc"]]["engel"]:
			c["is"] = ""
			c["vinc"] = -1
	# vincinde inecek kutu kalmayan bos cekici seridi kapatmasin; yoksa ihrac kutusu getirenler arkasinda kalir
	for vi in vincler.size():
		var fazla: int = -_inecek(vi, g)
		for c in cekiciler:
			if c["is"] == "bosalt" and c["vinc"] == vi:
				fazla += 1
				if fazla > 0:
					c["is"] = ""
					c["vinc"] = -1
	var iniyor: bool = not g.kutular.is_empty() or vincler.any(func(v: Dictionary) -> bool: return v["faz"] == "koy_arac")
	for c in cekiciler:
		if c["is"] != "":
			continue
		var iyi := -1
		var az := 3
		for vi in vincler.size():
			if vincler[vi]["engel"]:
				continue
			var kalan := _inecek(vi, g)
			var gelen := cekiciler.filter(func(q: Dictionary) -> bool: return q["is"] == "bosalt" and q["vinc"] == vi).size()
			if kalan > gelen and gelen < az:
				az = gelen
				iyi = vi
		if iyi >= 0:
			c["is"] = "bosalt"
			c["vinc"] = iyi
			continue
		if g.ihrac_no.is_empty() or iniyor:
			continue
		# yukleme: ihrac kutusu sahadan alinip vince goturulur
		az = 99
		for vi in vincler.size():
			var gelen := cekiciler.filter(func(q: Dictionary) -> bool: return q["vinc"] == vi and q["is"] in ["ihrac_al", "yukle"]).size()
			if gelen < az and _bos_yuva(vi, g) >= 0:
				az = gelen
				iyi = vi
		if iyi < 0:
			continue
		var en := -1
		var uz := INF
		for no in g.ihrac_no:
			var i := _bul(no)
			if i < 0:
				continue
			# ustu acik olan once
			var ust := 0
			for q in yigin[i]:
				ust = ust + 1 if q["no"] != no else 0
			var p := ust * 100.0 + _ileri(c["s"], _s_serit(bolme_x(i / 3))) * 0.1
			if p < uz:
				uz = p
				en = no
		if en >= 0:
			g.ihrac_no.erase(en)
			c["is"] = "ihrac_al"
			c["vinc"] = iyi
			c["ist"] = en
			c["dur"] = _s_serit(bolme_x(_bul(en) / 3))


# ------------------------------------------------------------------ dis tirlar
## durum 0 geliyor, 1 yerinde bekliyor, 2 cikiyor, 3 ray vincini bekliyor. ray: treni besleyen tirin sirasi, yoksa -1.
func _tir_adim(dt: float, sim: LimanSim) -> void:
	_tir_bekle -= dt
	if _tir_bekle <= 0.0 and tirlar.size() < _tir_n + (2 if sim.demiryolu.acik and ray_tirlari() > 0 else 0) and not _ray_yolla(sim) and tirlar.size() < _tir_n:
		_tir_yolla(sim)
	var te: Dictionary = _d["tir"]
	var on := INF
	for t in tirlar:
		t["t"] += dt
		var hedef := INF
		if t["durum"] < 2:
			if t["ist"] >= 0 and not t["yuklendi"]:
				var i := _bul(t["ist"])
				if i >= 0:
					t["dur"] = maxf(_s_tir(bolme_x(i / 3)), t["s"]) if t["durum"] == 0 else t["dur"]
			hedef = t["dur"]
			if t["durum"] == 0 and t["s"] >= hedef - 0.15:
				t["durum"] = 1
				t["t"] = 0.0
		elif t["ray"] >= 0 and not t["kutu"].is_empty():
			hedef = maxf(t["ray_s"], t["s"] if t["durum"] == 3 else 0.0)
			if t["durum"] == 2 and t["s"] >= hedef - 0.15:
				t["durum"] = 3
		var son: float = minf(hedef, on - float(te["takip"]))
		var mes := maxf(0.0, son - t["s"])
		t["v"] = minf(minf(te["hiz"], sqrt(2.0 * float(te["ivme"]) * mes)), t["v"] + float(te["ivme"]) * dt)
		var once: float = t["s"]
		t["s"] = minf(t["s"] + t["v"] * dt, maxf(son, t["s"]))
		if mes < 0.12:
			t["v"] = 0.0
		on = t["s"]
		if t["durum"] == 2 and once < _s_odeme and t["s"] >= _s_odeme:
			if not t["kutu"].is_empty():
				var p := tir_yol.konum(t["s"])
				_odeme(sim, t["kutu"], t["gec"], Vector3(p.x, 6.0, p.y))
			sim.olay.emit("tir_cikti", 1)
	if not tirlar.is_empty() and tirlar[0]["s"] >= tir_yol.uzunluk - 0.5:
		tirlar.remove_at(0)


## Trene kutu tasiyan tirlar (kutusu daha alinmamis).
func ray_tirlari() -> int:
	return tirlar.filter(func(t: Dictionary) -> bool: return t["ray"] >= 0 and (t["durum"] < 2 or not t["kutu"].is_empty())).size()


func ray_kutusu_sayisi() -> int:
	var n := 0
	for y in yigin:
		for k in y:
			if not k["ih"] and not k["tir"] and not k["bozuk"]:
				n += 1
	return n


## Istasyonda yer varsa sahadan bir ithal kutuyu trene goturecek tir yollar.
func _ray_yolla(sim: LimanSim) -> bool:
	var n := sim.demiryolu.ister(sim)
	if n < 0 or ray_tirlari() >= 3 or (_arac_no % 3 == 1 and tirlar.size() < _tir_n):
		return false
	var en := {}
	var puan := INF
	for y in yigin:
		for i in y.size():
			var k: Dictionary = y[i]
			if not k["ih"] and not k["tir"] and not k["bozuk"]:
				var p: float = 300.0 * (y.size() - 1 - i) + minf(k["cikis"] - sim.zaman, 250.0)
				if p < puan:
					puan = p
					en = k
	if en.is_empty():
		return false
	en["tir"] = true
	var x := clampf(sim.demiryolu.yuva(sim.demiryolu.katar["kutu"], n).x if sim.demiryolu.katar["kutu"]["durum"] == 2 else 78.0 - 14.6 * n, 36.0, 92.0)
	_arac_no += 1
	_tir_bekle = float(_d["tir"]["aralik_sn"])
	tirlar.append({"no": _arac_no, "s": 0.0, "v": float(_d["tir"]["hiz"]), "durum": 0, "t": 0.0, "kutu": {}, "ist": en["no"], "yer": -1, "dur": _s_tir(bolme_x(_bul(en["no"]) / 3)), "gec": false, "yuklendi": false,
		"ray": n, "ray_s": tir_yol.en_yakin(Vector2(x + 4.9, float(_h["tir_yolu"]["odeme"][1])), tir_yol.uzunluk * 0.5)})
	return true


func _tir_yolla(sim: LimanSim) -> void:
	# zamani gelen ithal kutu
	var en := {}
	var puan := INF
	for y in yigin:
		for i in y.size():
			var k: Dictionary = y[i]
			if not k["ih"] and not k["tir"] and k["cikis"] <= sim.zaman + 18.0:
				var p: float = k["cikis"] + 30.0 * (y.size() - 1 - i)
				if p < puan:
					puan = p
					en = k
	var t := {"no": _arac_no + 1, "s": 0.0, "v": float(_d["tir"]["hiz"]), "durum": 0, "t": 0.0, "kutu": {}, "ist": -1, "yer": -1, "dur": 0.0, "gec": false, "yuklendi": false, "ray": -1, "ray_s": 0.0}
	# siradaki gemi icin ihrac kutusu; ithal kutular beklerken de her uc tirdan biri ihrac getirir
	var ihr := kutu_sayisi(1) + tirlar.filter(func(q: Dictionary) -> bool: return q["yer"] >= 0).size()
	var ihrac_olur := ihr < ihrac_hedefi(sim) and bos_yer() >= maxi(kat + 2, int(kapasite() * 0.3))
	if not en.is_empty() and not (ihrac_olur and _arac_no % 3 == 2):
		en["tir"] = true
		t["ist"] = en["no"]
		t["dur"] = _s_tir(bolme_x(_bul(en["no"]) / 3))
	else:
		if not ihrac_olur:
			return
		var k := _kutu(sim, false, true)
		var i := _yer_sec(k, sim.rng.randf_range(60.0, 150.0), hizli)
		if i < 0:
			return
		rez[i] += 1
		t["kutu"] = k
		t["yer"] = i
		t["dur"] = _s_tir(bolme_x(i / 3))
	_arac_no += 1
	_tir_bekle = float(_d["tir"]["aralik_sn"])
	tirlar.append(t)


func ihrac_hedefi(sim: LimanSim) -> int:
	return mini(int(sim.seviye_verisi("kutu") * float(_d["ihrac_oran"])), int(kuru.size() * 3 * kat * 0.3))


# ------------------------------------------------------------------ istif makineleri
## Is adimlari: ["don", yaw], ["x", x], ["z", z], ["uz", uzanma, y], ["al"/"koy", "yigin"/"cekici"/"tir", no], ["plan", tur, no], ["bitti"]
func _makine(mi: int, dt: float, sim: LimanSim) -> void:
	var m: Dictionary = makine[mi]
	if m["is"].is_empty():
		m["kilit"] = {}
		m["alan"] = []
		m["gorev"] = ""
		if not _is_bul(mi, sim):
			return
	var a: Array = m["is"][0]
	if a[0] == "plan":
		m["is"].remove_at(0)
		m["is"] = _yaklas(mi, a[1], a[2], false) + m["is"]
		return
	var h := _mak_c() * (float(_d["hizli_c"]) if hizli and mi % 2 == 0 else 1.0)
	if _mak_adim(m, a, dt * h, sim):
		m["is"].remove_at(0)


## Gelistirme makineyi hizlandirir ama aracin yuruyusu hep inandirici kalir.
func _mak_c() -> float:
	return 1.0 + (_mak_hiz - 1.0) * float(_d["istif"]["seviye_c"])


## Tek bir is adimi; bitince true.
func _mak_adim(m: Dictionary, a: Array, dt: float, sim: LimanSim) -> bool:
	var e: Dictionary = _d["istif"]
	match a[0]:
		"ve":
			# ayni anda yapilanlar: hepsi bitince biter
			var ok := true
			for q: Array in a[1]:
				ok = _mak_adim(m, q, dt, sim) and ok
			return ok
		"don":
			var f := angle_difference(m["yaw"], a[1])
			var yol := _sur(m, "yaw", absf(f), float(e["donus"]), float(e["donus_ivme"]), dt)
			m["yaw"] = wrapf(m["yaw"] + signf(f) * yol, -PI, PI)
			return absf(angle_difference(m["yaw"], a[1])) < 0.001
		"x", "z":
			m[a[0]] = move_toward(m[a[0]], a[1], _sur(m, a[0], absf(m[a[0]] - a[1]), float(e["surus" if a[0] == "x" else "yaklasma"]), float(e["ivme"]), dt))
			return m[a[0]] == a[1]
		"uz":
			m["y"] = move_toward(m["y"], a[2], _sur(m, "y", absf(m["y"] - a[2]), float(e["kaldirma"]), float(e["ivme"]) * 1.5, dt))
			# kutu once yukselir, sonra uzanir; inerken once uzanir
			if m["y"] >= a[2] - 0.3:
				m["uz"] = move_toward(m["uz"], a[1], _sur(m, "uz", absf(m["uz"] - a[1]), float(e["uzanma"]), float(e["ivme"]) * 1.5, dt))
			return m["y"] == a[2] and m["uz"] == a[1]
		"dur":
			a[1] -= dt
			return a[1] <= 0.0
		"al":
			_al(m, a[1], a[2])
		"koy":
			_koy(m, a[1], a[2], sim)
	return true


## Eksenin bu adimda alacagi yol: agir agir hizlanir, hedefe yaklasirken yavaslar.
func _sur(m: Dictionary, eksen: String, kalan: float, azami: float, ivme: float, dt: float) -> float:
	var h: Dictionary = m["hiz"]
	if kalan < 0.002:
		h[eksen] = 0.0
		return kalan
	h[eksen] = minf(minf(float(h.get(eksen, 0.0)) + ivme * dt, azami), sqrt(2.0 * ivme * kalan) + 0.02)
	return minf(h[eksen] * dt, kalan)


func _arac(tur: String, no: int) -> Dictionary:
	for c in (cekiciler if tur == "cekici" else tirlar):
		if c["no"] == no:
			return c
	return {}


## Makinenin hedefin onune gelip kutuyu alacagi/koyacagi adimlar.
func _yaklas(mi: int, tur: String, no: int, al: bool) -> Array:
	var m: Dictionary = makine[mi]
	var tir_yani := mi % 2 == 1
	var merkez: float = _h["istif_z"][mi % 2]
	var dik := PI if tir_yani else 0.0      # yigin yonu
	var x: float
	var z: float
	var yaw: float
	var uz := 7.0
	var y: float
	var gec_y: float
	if tur == "yigin":
		x = bolme_x(no / 3)
		yaw = dik
		var sz: float = _h["sira_z"][no % 3]
		z = float(_h["sira_z"][0]) - 7.0 if not tir_yani else float(_h["sira_z"][2]) + 7.0
		uz = absf(sz - z)
		y = (yigin[no].size() - (1 if al else 0)) * Y
		var en := 0
		for r in 3:
			en = maxi(en, yigin[no / 3 * 3 + r].size())
		gec_y = maxf(en * Y + 0.4, y + 0.6)
	else:
		var c := _arac(tur, no)
		var p := halka.konum(c["s"]) if tur == "cekici" else tir_yol.konum(c["s"])
		x = p.x + 4.9
		yaw = dik + PI
		z = p.y + 7.0 if not tir_yani else p.y - 7.0
		y = ARAC_Y
		gec_y = y + (0.5 if not al else Y + 0.6)
	if al:
		gec_y = maxf(gec_y, y + 0.6)
	var l := []
	if absf(m["x"] - x) > 0.05 or absf(angle_difference(m["yaw"], yaw)) > 0.01:
		var tas := 1.6 if not m["kutu"].is_empty() else 2.4
		if m["y"] > tas or m["uz"] > 7.01:
			l.append(["uz", 7.0, maxf(m["y"], 0.0)])
		l.append(["z", merkez])
		if absf(m["x"] - x) > 0.05:
			var yan := PI / 2 if x > m["x"] else -PI / 2
			l.append(["ve", [["uz", 7.0, tas], ["don", yan]]])
			l.append(["x", x])
		l.append(["ve", [["don", wrapf(yaw, -PI, PI)], ["uz", 7.0, gec_y]]])
	else:
		l.append(["uz", 7.0, gec_y])
	l.append(["z", z])
	l.append(["uz", uz, gec_y])
	l.append(["uz", uz, y])
	l.append(["dur", float(_d["istif"]["kilit"])])
	l.append(["al" if al else "koy", tur, no])
	l.append(["uz", uz, gec_y])
	l.append(["uz", 7.0, gec_y])
	l.append(["z", merkez])
	return l


func _al(m: Dictionary, tur: String, no: int) -> void:
	if tur == "yigin":
		m["kutu"] = yigin[no].pop_back()
		surum += 1
	else:
		var c := _arac(tur, no)
		m["kutu"] = c["kutu"]
		c["kutu"] = {}
		if tur == "cekici":
			c["is"] = ""
			c["yer"] = -1
		else:
			c["durum"] = 2
			c["yer"] = -1


func _koy(m: Dictionary, tur: String, no: int, sim: LimanSim) -> void:
	m["tasinan"] += 1
	if tur == "yigin":
		if soguk.has(no / 3):
			if m["kutu"]["isi"] > 0.0 and not m["kutu"]["bozuk"]:
				sim.olay.emit("istif_duzeltildi", 1)
				sim.bildirim.emit("BILDIRIM_DUZELDI", [], "iyi")
			m["kutu"]["isi"] = 0.0
		yigin[no].append(m["kutu"])
		rez[no] = maxi(0, rez[no] - 1)
		surum += 1
	else:
		var c := _arac(tur, no)
		c["kutu"] = m["kutu"]
		if tur == "cekici":
			c["is"] = "yukle"
			c["ist"] = -1
		else:
			c["durum"] = 2
			c["yuklendi"] = true
			c["gec"] = c["t"] > float(_d["tir_bekleme_sn"])
			if c["gec"]:
				gec_tir += 1
				sim.olay.emit("tir_gec", 1)
	m["kutu"] = {}


func _bolme_bos(mi: int, i: int) -> bool:
	for j in makine.size():
		if j != mi and makine[j]["kilit"].has(i / 3):
			return false
	return true


## Ayni seritteki diger makine; yoksa -1.
func _komsu(mi: int) -> int:
	var j := mi + 2 if mi < 2 else mi - 2
	return j if j < makine.size() else -1


## Isin gecegi x araligi: makinenin yerinden alinacak ve konacak yere kadar.
func _alan(mi: int, xs: Array) -> Array:
	return [minf(makine[mi]["x"], xs.min()), maxf(makine[mi]["x"], xs.max())]


## Komsu makineye carpmadan yapilabilir mi? 0 evet, 1 komsunun cekilmesi gerek, 2 hayir.
func _sigar(mi: int, xs: Array) -> int:
	var j := _komsu(mi)
	if j < 0:
		return 0
	var a := _alan(mi, xs)
	var o: Dictionary = makine[j]
	var b: Array = o["alan"] if not o["alan"].is_empty() else [o["x"], o["x"]]
	if (b[0] - a[1] if mi < j else a[0] - b[1]) >= MAK_ARA - 0.01:
		return 0
	var uc: float = a[1] + MAK_ARA if mi < j else a[0] - MAK_ARA
	return 1 if uc >= bolme_x(0) - 6.0 and uc <= bolme_x(int(_h["bolme"]["adet"]) - 1) + 6.0 else 2


## Bosta duran makine komsusuna yer acar.
func _cekil(mi: int, x: float) -> void:
	var m: Dictionary = makine[mi]
	if absf(m["x"] - x) < 0.05:
		return
	m["alan"] = [minf(m["x"], x), maxf(m["x"], x)]
	m["is"] = [["z", float(_h["istif_z"][mi % 2])], ["ve", [["uz", 7.0, 2.4], ["don", PI / 2 if x > m["x"] else -PI / 2]]], ["x", x]]


func _is_x(tur: String, no: int) -> float:
	if tur == "yigin":
		return bolme_x(no / 3)
	var c := _arac(tur, no)
	return (halka.konum(c["s"]).x if tur == "cekici" else tir_yol.konum(c["s"]).x) + 4.9


## Kaynaktan hedefe tasima isi; bolmeler kilitlenir.
func _tasi(mi: int, kt: String, kn: int, ht: String, hn: int, gorev: String) -> bool:
	var m: Dictionary = makine[mi]
	for q in [[kt, kn], [ht, hn]]:
		if q[0] == "yigin":
			if not _bolme_bos(mi, q[1]):
				return false
	var xs := [_is_x(kt, kn), _is_x(ht, hn)]
	var ko := _komsu(mi)
	if ko >= 0:
		var yer := _sigar(mi, xs)
		var bos: bool = makine[ko]["is"].is_empty()
		# is komsuya daha yakinsa onu bekler
		if yer == 2 or (bos and _sigar(ko, xs) < 2 and absf(makine[ko]["x"] - xs[0]) < absf(m["x"] - xs[0]) - 0.5):
			return false
		if yer == 1:
			if bos:
				_cekil(ko, _alan(mi, xs)[1] + MAK_ARA if mi < ko else _alan(mi, xs)[0] - MAK_ARA)
			return false
		m["alan"] = _alan(mi, xs)
	for q in [[kt, kn], [ht, hn]]:
		if q[0] == "yigin":
			m["kilit"][q[1] / 3] = true
	m["is"] = _yaklas(mi, kt, kn, true) + [["plan", ht, hn]]
	m["gorev"] = gorev
	return true


## Istenen kutuyu araca verir; ustunde kutu varsa once onu baska yigina aktarir.
func _cikar(mi: int, no: int, ht: String, hn: int) -> bool:
	var i := _bul(no)
	if i < 0 or not _bolme_bos(mi, i):
		return false
	if yigin[i][-1]["no"] == no:
		return _tasi(mi, "yigin", i, ht, hn, "MAK_TESLIM" if mi % 2 == 1 else "MAK_YUKLEME")
	var ust: Dictionary = yigin[i][-1]
	if ht == "tir" and not ust["ih"] and _yer_sec(ust, bolme_x(i / 3), false, i) < 0:
		# ustteki kutuyu koyacak yer yok: tir ustteki kutuyu alir, istenen kutu sonraki tira kalir
		var t := _arac("tir", hn)
		var alt := {}
		for q in yigin[i]:
			if q["no"] == no:
				alt = q
		alt["tir"] = ust["tir"]
		for q in tirlar:
			if q["ist"] == ust["no"]:
				q["ist"] = no
		ust["tir"] = true
		t["ist"] = ust["no"]
		return _tasi(mi, "yigin", i, ht, hn, "MAK_TESLIM")
	return _aktar(mi, i, "MAK_AKTARMA")


func _aktar(mi: int, i: int, gorev: String) -> bool:
	var k: Dictionary = yigin[i][-1]
	var j := _yer_sec(k, bolme_x(i / 3), false, i)
	if j < 0 or not _bolme_bos(mi, j) or not _bolme_bos(mi, i):
		return false
	rez[j] += 1
	if _tasi(mi, "yigin", i, "yigin", j, gorev):
		return true
	rez[j] -= 1
	return false


func _is_bul(mi: int, sim: LimanSim) -> bool:
	if mi % 2 == 0:
		var l := cekiciler.filter(func(c: Dictionary) -> bool: return c["vardi"] and c["is"] in ["istif", "ihrac_al"])
		l.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["t"] > b["t"])
		for c in l:
			if c["is"] == "istif":
				if _tasi(mi, "cekici", c["no"], "yigin", c["yer"], "MAK_ISTIF"):
					return true
			elif _cikar(mi, c["ist"], "cekici", c["no"]):
				return true
		return false
	# once fissiz kalan sogutmali kutular
	if duzelt or _oto:
		for q in yanlislar():
			if q[1] == yigin[q[0]].size() - 1:
				if _aktar(mi, q[0], "MAK_DUZELTME"):
					return true
			elif _aktar(mi, q[0], "MAK_AKTARMA"):
				return true
	# serit tek yonlu: ondeki tir cikmadan arkadakiler cikamaz
	var l := tirlar.filter(func(t: Dictionary) -> bool: return t["durum"] == 1)
	for t in l:
		if t["yer"] >= 0:
			if _tasi(mi, "tir", t["no"], "yigin", t["yer"], "MAK_ISTIF"):
				return true
		elif _cikar(mi, t["ist"], "tir", t["no"]):
			return true
	if duzenle_kalan > 0:
		return _duzenle_hamle(mi)
	return false


## Saha duzenleme: erken cikacak kutunun ustundekini daha uygun yigina alir.
func _duzenle_hamle(mi: int) -> bool:
	for i in yigin.size():
		var y: Array = yigin[i]
		if y.size() < 2 or rez[i] > 0:
			continue
		var ust: Dictionary = y[-1]
		var gomer := false
		for k in y.size() - 1:
			if y[k]["cikis"] < ust["cikis"] - 1.0:
				gomer = true
		if not gomer:
			continue
		var j := _yer_sec(ust, bolme_x(i / 3), false, i)
		if j < 0 or (not yigin[j].is_empty() and yigin[j].any(func(q: Dictionary) -> bool: return q["cikis"] < ust["cikis"] - 1.0)):
			continue
		if _aktar(mi, i, "MAK_DUZENLEME"):
			duzenle_kalan -= 1
			return true
	duzenle_kalan = 0
	return false


# ------------------------------------------------------------------ oyuncu kararlari
func duzelt_iste() -> bool:
	if yanlislar().is_empty():
		return false
	duzelt = true
	return true


func duzenle_iste(sim: LimanSim) -> bool:
	var u: float = _d["duzenle_ucret"]
	if duzenle_kalan > 0 or gomulu() == 0 or sim.para < u:
		return false
	sim._isle("isletme", -u)
	duzenle_kalan = 12
	return true


## Denetim: sistemdeki kutu sayisi (sahada, makinelerde, cekicilerde, vinclerde).
func icerdeki() -> int:
	var n := kutu_sayisi()
	for l in [makine, cekiciler, vincler]:
		for q in l:
			if not q["kutu"].is_empty():
				n += 1
	return n


# ------------------------------------------------------------------ kayit
func kaydet() -> Dictionary:
	var d := LimanSim._al(self, SAKLA)
	for a in ["yigin", "rez", "vincler", "makine", "cekiciler", "tirlar"]:
		d[a] = get(a).duplicate(true) if a != "rez" else rez.duplicate()
	return d


func yukle(d: Dictionary) -> void:
	LimanSim._koy(self, d, SAKLA)
	if d["yigin"].size() == yigin.size():
		yigin = d["yigin"].duplicate(true)
		rez = d["rez"]
	for a in ["makine", "cekiciler", "tirlar"]:
		set(a, d[a].duplicate(true))
	for m in makine:
		m["hiz"] = m.get("hiz", {})
		m["alan"] = m.get("alan", [])
	for t in tirlar:
		if not t.has("ray"):
			t.merge({"ray": -1, "ray_s": 0.0})
	for i in mini(vincler.size(), d["vincler"].size()):
		vincler[i] = d["vincler"][i].duplicate(true)
	surum += 1
