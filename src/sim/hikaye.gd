class_name Hikaye
extends RefCounted
## Limanin hikayesi: seviyeyle acilan bolumler, secimler ve kisa gorevler. Bolumler data/hikaye.json dosyasindadir.

const SAKLA := ["sira", "iz", "gecmis", "gorev", "sunu", "_ara"]

var liste: Array = []
var sira := 0                    ## siradaki bolum
var iz := {}                     ## secimlerin biraktigi puanlar
var gecmis: Array = []           ## [bolum id, secim (-1 yok), sonuc: "" | "K" | "Y"]
var gorev := {}                  ## suren gorev: {id, bas, t}
var sunu := {}                   ## gosterilecek pencere: {id, metin, secimli}

var _ara := 0.0
var _para_t := 0.0                ## secimin bedeli icin beklenen sure
var _d: Dictionary


func kur(d: Dictionary, liman: String) -> void:
	_d = d
	liste = d["bolumler"].get(liman, [])
	_ara = float(d["ilk_sn"])


func bolum(id: String) -> Dictionary:
	for b in liste:
		if b["id"] == id:
			return b
	return {}


static func anahtar(id: String, ek: String) -> String:
	return "HK_%s_%s" % [id.to_upper(), ek]


func ilerlet(dt: float, sim: LimanSim) -> void:
	if sim.uzakta or not sunu.is_empty():
		return
	if not gorev.is_empty():
		_gorev(dt, sim)
		return
	if sira >= liste.size() or sim.liman_seviyesi < int(liste[sira]["sv"]):
		return
	_ara -= dt
	if _ara > 0.0:
		return
	var b: Dictionary = liste[sira]
	# iyi secenegin parasi yoksa bolum biraz bekler
	if b.has("secim") and _para_t < float(_d["para_bekle_sn"]):
		_para_t += dt
		for s in b["secim"]:
			if sim.para < -etki_dk(float(s.get("para_dk", 0.0)), sim):
				return
	_para_t = 0.0
	sira += 1
	var metin := "M"
	if b.has("son"):
		metin = "M0" if int(iz.get(b["son"]["iz"], 0)) >= int(b["son"]["en_az"]) else "M1"
	gecmis.append([b["id"], -1, ""])
	sunu = {"id": b["id"], "metin": metin, "secimli": b.has("secim")}


## Pencere kapandi: n secilen secenek, secim yoksa -1.
func cevap(n: int, sim: LimanSim) -> void:
	if sunu.is_empty():
		return
	var b := bolum(sunu["id"])
	var secimli: bool = sunu["secimli"]
	var ilk: bool = (sunu["metin"] as String).begins_with("M")
	sunu = {}
	if secimli and n >= 0:
		gecmis[-1][1] = n
		var s: Dictionary = b["secim"][n]
		_etki(s, sim)
		sim.olay.emit("hikaye_secim", 1)
		sunu = {"id": b["id"], "metin": "R%d" % n, "secimli": false}
		return
	var sec: int = gecmis[-1][1]
	if b.has("gorev") and gecmis[-1][2] == "" and (ilk or sec >= 0) and int(b["gorev"].get("secim", sec)) == sec:
		var g: Dictionary = b["gorev"]
		gorev = {"id": b["id"], "bas": 0.0 if g.get("mutlak", false) else float(sim.gorev.sayac.get(g["olay"], 0.0)), "t": 0.0}
		return
	_ara = float(_d["ara_sn"])


## Secenegin parasi; bedel eldeki paradan cok olmaz.
func tutar(s: Dictionary, sim: LimanSim) -> float:
	return maxf(etki_dk(float(s.get("para_dk", 0.0)), sim), -maxf(sim.para, 0.0))


func etki_dk(x: float, sim: LimanSim) -> float:
	return signf(x) * maxf(roundf(absf(x) * Olaylar.olcek(sim) / 500.0), 1.0) * 500.0 if x != 0.0 else 0.0


func _etki(s: Dictionary, sim: LimanSim) -> void:
	var p := tutar(s, sim)
	if p != 0.0:
		sim._isle("odul" if p > 0.0 else "olay", p)
	if float(s.get("itibar", 0.0)) != 0.0:
		sim.itibar_degis(float(s["itibar"]))
	for k in s.get("iz", {}):
		iz[k] = int(iz.get(k, 0)) + int(s["iz"][k])


func gorev_deger(sim: LimanSim) -> float:
	var g: Dictionary = bolum(gorev["id"])["gorev"]
	return clampf(float(sim.gorev.sayac.get(g["olay"], 0.0)) - float(gorev["bas"]), 0.0, float(g["hedef"]))


## Yarista kalan sure; yaris degilse -1.
func kalan() -> float:
	if gorev.is_empty():
		return -1.0
	var g: Dictionary = bolum(gorev["id"])["gorev"]
	return maxf(float(g["sure"]) - gorev["t"], 0.0) if g.has("sure") else -1.0


func _gorev(dt: float, sim: LimanSim) -> void:
	gorev["t"] += dt
	var b := bolum(gorev["id"])
	if b.is_empty():
		gorev = {}
		return
	var g: Dictionary = b["gorev"]
	if gorev_deger(sim) >= float(g["hedef"]) - 0.001:
		_etki({"para_dk": g.get("odul_dk", 0.0), "itibar": g.get("itibar", 0.0), "iz": g.get("iz", {})}, sim)
		sim.olay.emit("hikaye_gorev", 1)
		_bitir(b, "K")
	elif g.has("sure") and gorev["t"] >= float(g["sure"]):
		_etki({"para_dk": -float(g.get("ceza_dk", 0.0)), "itibar": g.get("ceza_itibar", 0.0)}, sim)
		_bitir(b, "Y")


func _bitir(b: Dictionary, sonuc: String) -> void:
	gorev = {}
	gecmis[-1][2] = sonuc
	sunu = {"id": b["id"], "metin": sonuc, "secimli": false}


## Yasanmis bir bolumun butun metni: soz, secim, karsilik ve sonuc.
func okunan(i: int) -> String:
	var q: Array = gecmis[i]
	var b := bolum(q[0])
	var m := "M"
	if b.has("son"):
		m = "M0" if int(iz.get(b["son"]["iz"], 0)) >= int(b["son"]["en_az"]) else "M1"
	var l := [TranslationServer.translate(anahtar(q[0], m))]
	if int(q[1]) >= 0:
		l.append("> " + TranslationServer.translate(anahtar(q[0], "S%d" % int(q[1]))))
		l.append(TranslationServer.translate(anahtar(q[0], "R%d" % int(q[1]))))
	if q[2] != "":
		l.append(TranslationServer.translate(anahtar(q[0], q[2])))
	return "\n\n".join(PackedStringArray(l))


func kaydet() -> Dictionary:
	return LimanSim._al(self, SAKLA)


func yukle(d: Dictionary) -> void:
	LimanSim._koy(self, d, SAKLA)
