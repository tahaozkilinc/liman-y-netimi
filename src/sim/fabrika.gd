class_name Fabrika
extends RefCounted
## Yem fabrikasi: silodaki tahili isler; yem ayni kamyonlarla, islenmemis tahildan pahaliya satilir.

const SAKLA := ["calis", "stok", "kalite", "toplam"]

var acik := false
var calis := true                ## oyuncu fabrikayi durdurabilir
var stok := 0.0
var kalite := 1.0
var toplam := 0.0
var ton_sn := 2.0
var carpan := 1.0                ## paketleme: satis fiyati carpani
var hiz := 0.0                   ## yumusatilmis uretim hizi; gosterge ve duman icin
var girdi := ""                  ## su an ogutulen tahil

var _d: Dictionary


func kur(d: Dictionary) -> void:
	_d = d


func uygula(gl: Gelistirme) -> void:
	acik = gl.deger("fabrika", "acik") > 0.0
	ton_sn = gl.deger("fhat", "ton_sn")
	carpan = gl.deger("fpaket", "carpan")


func kapasite() -> float:
	return ton_sn * float(_d["kap_sn"])


func dolu() -> bool:
	return stok > kapasite() - 1.0


func ilerlet(dt: float, sim: LimanSim) -> void:
	if not acik:
		return
	girdi = _sec(sim) if calis and not dolu() else ""
	var a := 0.0
	if girdi != "":
		var r := sim.silodan_al(girdi, minf(minf(ton_sn * dt, kapasite() - stok), sim._serbest_stok(girdi)))
		a = r[0]
		if a > 0.0:
			kalite = (kalite * stok + r[1] * a) / (stok + a)
			stok += a
			toplam += a
			sim._isle("isletme", -a * float(_d["ton_enerji"]))
			sim.olay.emit("yem_ton", a)
			sim.xp_ekle(a * float(_d["tecrube_ton"]))
	hiz = lerpf(hiz, a / dt, 1.0 - exp(-dt * 1.2))


## Satista tutulmayan, ihracata ayrilmamis en ucuz tahil.
func _sec(sim: LimanSim) -> String:
	if sim.silo_toplam() < float(_d["asgari_ton"]):
		return ""
	var en := ""
	for id in _d["girdi"]:
		if not sim.piyasa.tut[id] and sim._serbest_stok(id) > 1.0 and (en == "" or sim.fiyat(id) < sim.fiyat(en)):
			en = id
	return en


func al(ton: float) -> float:
	var a := minf(ton, stok)
	stok -= a
	if stok < 0.01:
		a += stok
		stok = 0.0
	return a


func kaydet() -> Dictionary:
	return LimanSim._al(self, SAKLA)


func yukle(d: Dictionary) -> void:
	LimanSim._koy(self, d, SAKLA)
