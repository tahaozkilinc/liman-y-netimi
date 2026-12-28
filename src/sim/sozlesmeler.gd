class_name Sozlesmeler
extends RefCounted
## Sozlesme teklifleri ve suren sozlesme.

var teklifler: Array = []        ## {tip, yuk, gemi, ton, serbest, odul, ...}
var aktif := {}                  ## bos ise sozlesme yok
var yeni := false                ## oyuncu yeni teklifleri henuz gormedi
var _t := 0.0
var _s: Dictionary


func kur(s: Dictionary) -> void:
	_s = s


func tur(id: String) -> Dictionary:
	if id == "spot":
		return _s["spot"]
	for t in _s["turler"]:
		if t["id"] == id:
			return t
	return {}


## Serbest sure: beklenen hizla bosaltma + yanasma payi, turun gevsekligiyle carpilir.
func serbest_sure(ton: float, norm: float, tip: String) -> float:
	return (ton / norm + _s["serbest_sabit_sn"]) * _s["serbest_carpani"] * tur(tip)["sure"]


func yenile(sim: LimanSim) -> void:
	teklifler.clear()
	for t in _s["turler"]:
		var yuk: String = sim.rastgele_yuk()
		var ton := roundf(sim.ortalama_ton() * t["ton"] / 10.0) * 10.0
		var serbest := serbest_sure(ton, sim.norm_hizi(), t["id"])
		if sim.konteyner.acik and sim.rng.randf() < 0.45:
			# konteyner hatti: ton yerine kutu sayisi
			yuk = "konteyner"
			ton = roundf(sim.ortalama_kutu() * t["ton"])
			serbest = sim.kutu_serbest(ton + sim.konteyner.ihrac_hedefi(sim), t["id"])
		elif sim.sivi.acik and sim.rng.randf() < 0.5:
			var l: Array = sim.sivi._y.keys()
			yuk = l[sim.rng.randi() % l.size()]
			ton = roundf(minf(sim.ortalama_sivi() * t["ton"], sim.sivi.kapasite() * 0.6) / 10.0) * 10.0
			serbest = sim.sivi_serbest(ton, yuk, t["id"])
		var n := sim.rng.randi_range(t["gemi"][0], t["gemi"][1])
		teklifler.append({"tip": t["id"], "yuk": yuk, "gemi": n, "ton": ton,
			"serbest": serbest,
			"odul": roundf(n * ton * sim.taban_fiyat(yuk) * t["odul"] * sim.itibar_carpani() / 100.0) * 100.0})
	yeni = true
	_t = 0.0


func ilerlet(dt: float, sim: LimanSim) -> void:
	if sim.liman_seviyesi < int(_s["acilis_seviyesi"]) or not aktif.is_empty():
		return
	_t += dt
	if teklifler.is_empty() or _t > _s["yenileme_sn"]:
		yenile(sim)


func imzala(i: int) -> bool:
	if not aktif.is_empty() or i < 0 or i >= teklifler.size():
		return false
	aktif = teklifler[i].duplicate()
	aktif.merge({"gonderilen": 0, "biten": 0, "geciken": 0, "prim": 0.0})
	teklifler.clear()
	yeni = false
	return true


## Sozlesme gemisi bitti. Sozlesme tamamlandiysa odenecek ikramiyeyi dondurur, yoksa -1.
func gemi_bitti(gec: bool, prim: float) -> float:
	if aktif.is_empty():
		return -1.0
	aktif["biten"] += 1
	aktif["prim"] += prim
	if gec:
		aktif["geciken"] += 1
	if aktif["biten"] < aktif["gemi"]:
		return -1.0
	return beklenen_odul()


func beklenen_odul() -> float:
	var asim: int = aktif["geciken"] - int(tur(aktif["tip"])["hak"])
	return roundf(aktif["odul"] * maxf(0.0, 1.0 - maxi(asim, 0) * 0.5))


func kaydet() -> Dictionary:
	return {"teklifler": teklifler, "aktif": aktif, "yeni": yeni, "t": _t}


func yukle(d: Dictionary) -> void:
	teklifler = d["teklifler"]
	aktif = d["aktif"]
	yeni = d["yeni"]
	_t = d["t"]
