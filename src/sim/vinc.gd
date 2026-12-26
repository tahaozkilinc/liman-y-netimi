class_name Vinc
extends RefCounted
## Kepceli rihtim vinci cevrimi.

enum Faz { BEKLE, KOPRU, INIS, KAPMA, KALDIRMA, TASIMA, BOSALTMA, DONUS }

const SAKLA := ["faz", "t", "sure", "z", "hedef", "kepce", "cevrim", "neden", "tasinan"]

var faz := Faz.BEKLE
var t := 0.0
var sure := 1.0
var z := 0.0            ## kopru konumu (rihtim boyunca)
var hedef := -1         ## calisilan ambar
var kepce := 0.0        ## kepcedeki yuk (ton)
var kapasite := 16.0
var cevrim := 0
var neden := "BEKLE_GEMI"
var tasinan := 0.0
var hiz_olcum := 0.0    ## yumusatilmis ton/sn


func gec(f: Faz, s: float) -> void:
	faz = f
	t = 0.0
	sure = maxf(s, 0.0001)


func oran() -> float:
	return clampf(t / sure, 0.0, 1.0)
