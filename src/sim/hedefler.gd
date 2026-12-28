class_name Hedefler
extends RefCounted
## Her gun uc gorev, haftanin gemisi ve basarimlar. Gun ve hafta gercek takvimle degisir (internet gerekmez).

const SAKLA := ["gun", "gunluk", "seri", "tamam_gun", "hafta", "haftalik", "alinan"]

var gun := -1                   ## 1970'ten beri yerel gun
var gunluk: Array = []          ## {"id", "hedef", "bas", "odul", "bitti"}
var seri := 0                   ## ust uste uc gorevi biten gun sayisi
var tamam_gun := -1
var hafta := -1
var haftalik := "yok"           ## yok, hazir, yolda, bitti
var alinan := {}                ## basarim -> alinan kademe
var _d: Dictionary
var _tanim := {}


func kur(d: Dictionary) -> void:
	_d = d
	for q in d["gunluk"]:
		_tanim[q["id"]] = q


## Bugunun gun sayisi verilir; gun degistiyse yeni gorevler secilir.
func gun_ayarla(n: int, sim: LimanSim) -> void:
	if sim.liman_seviyesi < int(_d["acilis_seviyesi"]):
		return
	if n != gun:
		if tamam_gun < n - 1:
			seri = 0
		gun = n
		_yeni_gun(sim)
	# hafta pazartesi baslar (1 Ocak 1970 persembeydi)
	var h := (n + 3) / 7
	if h != hafta and sim.liman_seviyesi >= int(_d["haftalik"]["sv"]) and haftalik != "yolda":
		hafta = h
		haftalik = "hazir"
		sim.bildirim.emit("BILDIRIM_HAFTA_HAZIR", [], "bilgi")


func _yeni_gun(sim: LimanSim) -> void:
	gunluk.clear()
	var l: Array = _d["gunluk"].filter(func(q: Dictionary) -> bool:
		return sim.liman_seviyesi >= int(q["sv"]) and (not q.has("bolge") or sim.bolge_acik(q["bolge"])))
	var o := Olaylar.olcek(sim)
	while gunluk.size() < 3 and not l.is_empty():
		var q: Dictionary = l.pop_at(sim.rng.randi() % l.size())
		var h: float = q["hedef"]
		match q.get("olcu", ""):
			"gelir":
				h = _yuvarla(h * o)
			"ton":
				h = _yuvarla(h * sim.ortalama_ton())
		gunluk.append({"id": q["id"], "hedef": h, "bas": _sayac(sim, q["olay"]), "odul": _yuvarla(float(_d["gunluk_odul_dk"]) * o), "bitti": false})


static func _yuvarla(x: float) -> float:
	var b := pow(10.0, maxf(floorf(log(maxf(x, 1.0)) / log(10.0)) - 1.0, 0.0))
	return roundf(x / b) * b


static func _sayac(sim: LimanSim, ad: String) -> float:
	return float(sim.gorev.sayac.get(ad, 0.0))


func tanim(id: String) -> Dictionary:
	return _tanim[id]


func ilerleme(q: Dictionary, sim: LimanSim) -> float:
	return q["hedef"] if q["bitti"] else clampf(_sayac(sim, _tanim[q["id"]]["olay"]) - q["bas"], 0.0, q["hedef"])


func gunluk_biten() -> int:
	return gunluk.filter(func(q: Dictionary) -> bool: return q["bitti"]).size()


func ilerlet(_dt: float, sim: LimanSim) -> void:
	for q in gunluk:
		if q["bitti"] or not _tanim.has(q["id"]) or ilerleme(q, sim) < q["hedef"] - 0.001:
			continue
		q["bitti"] = true
		sim._isle("odul", q["odul"])
		sim.xp_ekle((sim.sonraki_xp() - sim._sv["xp"][sim.liman_seviyesi - 1]) * float(_d["gunluk_xp"]) if sim.sonraki_xp() < INF else 0.0)
		sim.bildirim.emit("BILDIRIM_GUNLUK", ["@" + _tanim[q["id"]]["ad"], "$" + Tema.sayi(q["odul"])], "iyi")
		sim.olay.emit("gunluk_gorev", 1)
		if gunluk_biten() == gunluk.size():
			seri = seri + 1 if tamam_gun == gun - 1 else 1
			tamam_gun = gun
			var o := gun_odulu(sim)
			sim._isle("odul", o)
			sim.bildirim.emit("BILDIRIM_GUNLUK_HEPSI", ["$" + Tema.sayi(o), seri], "iyi")
			sim.olay.emit("gunluk_hepsi", 1)


## Uc gorevin hepsi bitince verilen; ust uste gunlerde artar.
func gun_odulu(sim: LimanSim) -> float:
	return _yuvarla(Olaylar.olcek(sim) * float(_d["gun_odul_dk"]) * (1.0 + 0.1 * minf(maxi(seri, 1) - 1, 5.0)))


# ------------------------------------------------------------------ haftanin gemisi
func hafta_cagir(sim: LimanSim) -> bool:
	if haftalik != "hazir":
		return false
	haftalik = "yolda"
	sim.ozel_gemi = true
	sim.bildirim.emit("BILDIRIM_HAFTA_YOLDA", [], "bilgi")
	return true


func hafta_odulu(sim: LimanSim) -> float:
	return _yuvarla(Olaylar.olcek(sim) * float(_d["haftalik"]["odul_dk"]))


## Haftanin gemisi bitti ya da kacti.
func hafta_bitti(durum: String, sim: LimanSim) -> void:
	haftalik = "bitti"
	if durum == "kacti":
		sim.bildirim.emit("BILDIRIM_HAFTA_KACTI", [], "kotu")
		return
	var o := hafta_odulu(sim) * (1.0 if durum == "zamaninda" else float(_d["haftalik"]["gec_c"]))
	sim._isle("odul", o)
	sim.itibar_degis(float(_d["haftalik"]["itibar"]))
	sim.bildirim.emit("BILDIRIM_HAFTA_BITTI", ["$" + Tema.sayi(o)], "iyi")
	sim.olay.emit("hafta_gemisi", 1)


# ------------------------------------------------------------------ basarimlar
func basarimlar() -> Array:
	return _d["basarim"]


func basarim_degeri(b: Dictionary, sim: LimanSim) -> float:
	match b["olay"]:
		"#seviye":
			return sim.liman_seviyesi
		"#bolge":
			return ["rihtim2", "konteyner", "sivi", "demiryolu", "derin", "fabrika", "yolcu"].filter(func(x: String) -> bool: return sim.gl.seviye[x] > 0).size()
		"#zeka":
			return Ekip.ROL.map(func(r: String) -> int: return sim.ekip.zeka[r]).min()
		"#para":
			return sim.toplam_gelir
	return _sayac(sim, b["olay"])


## Siradaki kademenin hedefi; hepsi alindiysa -1.
func basarim_hedefi(b: Dictionary) -> float:
	var k := int(alinan.get(b["id"], 0))
	return float(b["kademe"][k]) if k < b["kademe"].size() else -1.0


func basarim_hazir(b: Dictionary, sim: LimanSim) -> bool:
	var h := basarim_hedefi(b)
	return h >= 0.0 and basarim_degeri(b, sim) >= h


func hazir_sayisi(sim: LimanSim) -> int:
	return _d["basarim"].filter(func(b: Dictionary) -> bool: return basarim_hazir(b, sim)).size()


func basarim_odulu(b: Dictionary, sim: LimanSim) -> float:
	return _yuvarla(Olaylar.olcek(sim) * float(_d["basarim_odul_dk"][mini(int(alinan.get(b["id"], 0)), 2)]))


func basarim_al(b: Dictionary, sim: LimanSim) -> float:
	if not basarim_hazir(b, sim):
		return 0.0
	var o := basarim_odulu(b, sim)
	alinan[b["id"]] = int(alinan.get(b["id"], 0)) + 1
	sim._isle("odul", o)
	return o


func yildiz() -> int:
	var t := 0
	for id in alinan:
		t += alinan[id]
	return t


func kaydet() -> Dictionary:
	var d := {}
	for a in SAKLA:
		d[a] = get(a)
	return bytes_to_var(var_to_bytes(d))


func yukle(d: Dictionary) -> void:
	for a in SAKLA:
		if d.has(a):
			set(a, d[a])
	gunluk = gunluk.filter(func(q: Dictionary) -> bool: return _tanim.has(q["id"]))
