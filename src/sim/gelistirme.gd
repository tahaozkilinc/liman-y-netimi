class_name Gelistirme
extends RefCounted
## Gelistirme seviyeleri ve suren insaatlar. Sayilar data/gelistirmeler.json dosyasindadir.

var liste: Array = []
var tanim := {}         ## id -> tanim
var seviye := {}        ## id -> kurulu seviye
var indirim := 0.0      ## kalici bonus: maliyetlerden dusulur
var insaat := {}        ## id -> {"t", "sure"}


func kur(l: Array) -> void:
	liste = l
	for g in l:
		tanim[g["id"]] = g
		seviye[g["id"]] = 0


func deger(id: String, alan: String) -> float:
	return tanim[id]["seviyeler"][seviye[id]][alan]


## Bu gelistirmenin 3B model kademesi (0 ilk hal).
func gorunum(id: String) -> int:
	var g: Array = tanim[id].get("gorunum", [0])
	return int(g[mini(seviye[id], g.size() - 1)])


## Siradaki seviyenin verisi; son seviyedeyse bos sozluk.
func sonraki(id: String) -> Dictionary:
	var s: Array = tanim[id]["seviyeler"]
	if seviye[id] + 1 >= s.size():
		return {}
	if indirim <= 0.0:
		return s[seviye[id] + 1]
	var q: Dictionary = s[seviye[id] + 1].duplicate()
	q["maliyet"] = roundf(float(q["maliyet"]) * (1.0 - indirim) / 100.0) * 100.0
	return q


func gerek_tamam(id: String) -> bool:
	var g: String = tanim[id].get("gerek", "")
	return g == "" or seviye[g] > 0


func toplam() -> int:
	var t := 0
	for id in seviye:
		t += seviye[id]
	return t


func ilerleme(id: String) -> float:
	return clampf(insaat[id]["t"] / maxf(insaat[id]["sure"], 0.01), 0.0, 1.0) if insaat.has(id) else 1.0


func kaydet() -> Dictionary:
	return {"seviye": seviye, "insaat": insaat}


func yukle(d: Dictionary) -> void:
	for id in d["seviye"]:
		if tanim.has(id):
			seviye[id] = clampi(d["seviye"][id], 0, tanim[id]["seviyeler"].size() - 1)
	for id in d["insaat"]:
		if tanim.has(id) and not sonraki(id).is_empty():
			insaat[id] = d["insaat"][id]
