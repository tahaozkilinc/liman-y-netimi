class_name Gorevler
extends RefCounted
## Gorev ilerlemesi. Adimlar data/gorevler.json dosyasindan gelir; panel yalniz gosterir.

signal tamamlandi(gorev: Dictionary)

const EN_COK := 3

var liste: Array = []
var sayac := {}          ## olay -> bastan beri toplam
var biten := {}          ## gorev id -> tamamlandigi andaki sure
var _bas := {}           ## gorev id -> gorundugu andaki sayac
var _t := 0.0


func olay(ad: String, miktar: float) -> void:
	sayac[ad] = float(sayac.get(ad, 0.0)) + miktar


func deger(g: Dictionary) -> float:
	return float(sayac.get(g["olay"], 0.0)) - (float(_bas.get(g["id"], 0.0)) if g.get("gorununce", false) else 0.0)


## En ustteki tamamlanmamis gorev (ogretici isareti icin).
func siradaki(seviye: int) -> String:
	for g in liste:
		if not biten.has(g["id"]) and int(g.get("sv", 1)) <= seviye:
			return g["id"]
	return ""


## Gosterilecek gorevler: suren en cok 3 gorev ve yeni bitenler. sv verilen gorev, o seviyeye kadar gizlidir.
func guncelle(dt: float, seviye: int) -> Array:
	_t += dt
	var aktif: Array = []
	for g in liste:
		var id: String = g["id"]
		if biten.has(id):
			if _t - biten[id] < 2.2:
				aktif.append(g)
			continue
		if int(g.get("sv", 1)) > seviye:
			continue
		if aktif.size() >= EN_COK:
			break
		if not _bas.has(id):
			_bas[id] = float(sayac.get(g["olay"], 0.0))
		if deger(g) >= float(g["hedef"]) - 0.001:
			biten[id] = _t
			tamamlandi.emit(g)
		aktif.append(g)
	return aktif


func kaydet() -> Dictionary:
	var b := {}
	for id in biten:
		b[id] = -99.0
	return {"sayac": sayac, "biten": b, "bas": _bas}


func yukle(d: Dictionary) -> void:
	sayac = d["sayac"]
	biten = d["biten"]
	_bas = d["bas"]
