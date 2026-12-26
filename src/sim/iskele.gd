class_name Iskele
extends RefCounted
## Bir rihtim: vinci, hunisi ve hunideki mal.
## 0. rihtim huniden banda, 1. rihtim huniden dogrudan kamyona bosaltir.

const SAKLA := ["acik", "bunker", "bunker_islak", "hat_yuk"]

var no := 0
var acik := true
var vinc := Vinc.new()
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
var _pay_t := 1.0


func kur(n: int, r: Dictionary, e: Dictionary, bunker_t: float, az: Array, z0: float) -> void:
	no = n
	merkez_z = r["z"]
	ambar_z = az
	pay = e["sure"]
	kopru_hizi = e["kopru_hizi"]
	fark = e["ambar_degistirme_farki_ton"]
	bunker_kap = bunker_t
	vinc.z = z0
	_pay_t = 0.0
	for k in pay:
		_pay_t += pay[k]
	cevrim_sn = _pay_t


## Cevrim parcasinin gercek suresi (sn).
func parca(ad: String) -> float:
	return pay[ad] * cevrim_sn / _pay_t


func ton_sn() -> float:
	return vinc.kapasite / cevrim_sn


func ambar_yeri(i: int) -> float:
	return merkez_z + ambar_z[i]
