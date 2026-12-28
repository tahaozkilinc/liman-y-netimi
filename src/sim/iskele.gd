class_name Iskele
extends RefCounted
## Bir rihtim: vinci, hunisi ve hunideki mal.
## 0. rihtim huniden banda, 1. rihtim huniden dogrudan kamyona bosaltir.

const SAKLA := ["acik", "bunker", "bunker_islak", "hat_yuk"]

var no := 0
var acik := true
var vinc := Vinc.new()       ## ilk vinc
var vincler: Array[Vinc] = [vinc]
var cift := {}              ## iki vincli calisma olculeri (data/ekipman.json vinc)
var bunker := 0.0
var bunker_islak := 0.0
var bunker_kap := 110.0
var hat_yuk := ""           ## huni (ve bant) uzerindeki mal turu
var merkez_z := 0.0
var kopru_hizi := 3.2       ## 0: vinc yurumez, ambarlara donerek uzanir
var fark := 130.0           ## ambar degistirme esigi (ton)
var pay: Dictionary = {}    ## cevrim paylari
var cevrim_sn := 6.0
var ambar_z: Array = []
var bunker_tek := 110.0
var _pay_t := 1.0


func kur(n: int, r: Dictionary, e: Dictionary, bunker_t: float, az: Array, z0: float) -> void:
	no = n
	merkez_z = r["z"]
	ambar_z = az
	pay = e["sure"]
	kopru_hizi = e["kopru_hizi"]
	fark = e["ambar_degistirme_farki_ton"]
	bunker_kap = bunker_t
	bunker_tek = bunker_t
	cift = e
	vinc.z = z0
	_pay_t = 0.0
	for k in pay:
		_pay_t += pay[k]
	cevrim_sn = _pay_t


## Cevrim parcasinin gercek suresi (sn).
func parca(ad: String) -> float:
	return pay[ad] * cevrim_sn / _pay_t


func ton_sn() -> float:
	return vinc.kapasite / cevrim_sn * vincler.size()


func ikinci_vinc() -> void:
	if vincler.size() > 1:
		return
	var v := Vinc.new()
	v.z = cift["cift_z0"]
	v.kapasite = vinc.kapasite
	vincler.append(v)
	bunker_kap = bunker_tek * 2.0


## Vincin i. ambarda duracagi yer. Iki vinc varken orta ambarda ve uclarda aralarinda guvenli mesafe kalir.
func ambar_yeri(i: int, v: Vinc = null) -> float:
	var z: float = merkez_z + ambar_z[i]
	if vincler.size() > 1 and v:
		var yon := 1.0 if v == vinc else -1.0
		z += yon * float(cift["cift_orta"] if i == 1 else cift["cift_dis"])
	return z


## Iki vincte her vinc kendi ucundaki ambara, bossa ortadakine bakar.
func ulasir(v: Vinc, i: int) -> bool:
	if vincler.size() < 2 or i == 1:
		for q in vincler:
			if q != v and q.hedef == i:
				return false
		return true
	return i == (0 if v == vinc else 2)


## Diger vince cok yaklasacaksa bekler.
func yol_acik(v: Vinc, yeni_z: float) -> bool:
	for q in vincler:
		if q != v and absf(yeni_z - q.z) < float(cift["cift_aralik"]) and absf(yeni_z - q.z) < absf(v.z - q.z):
			return false
	return true


func kepcede() -> float:
	var t := 0.0
	for v in vincler:
		t += v.kepce
	return t


## Kepceler bos ve vincler durusta.
func bosta() -> bool:
	return vincler.all(func(v: Vinc) -> bool: return v.kepce <= 0.0 and v.faz <= Vinc.Faz.KOPRU)


func hiz_olcum() -> float:
	var t := 0.0
	for v in vincler:
		t += v.hiz_olcum
	return t
