extends SceneTree
## Denge denemesi: tipik bir oyuncuyu gun gun oynatir (gunde 4 oturum x 8 dk, ortalama 2x hiz, araliklar kapali).
## godot --headless --path . -s test/denge_testi.gd   (ortam: LIMAN=mercan|fiyort, TOHUM, GUN, HIZ, TARZ=normal|tembel|acele, BAS=1: konteyner terminali yeni kurulmus, BAS=2: sivi terminali kurulmak uzere, BAS=3: derin su kurulmak uzere baslar; OYUNCU=1: ekip kapali)

const OTURUM_DK := 8.0
const ARALIK_SA := [4.4, 4.4, 4.4, 10.3]

var s: LimanSim
var alinan := []
var acilan := []
var bilgi := {}


func _init() -> void:
	var ms := Time.get_ticks_msec()
	var tohum := int(OS.get_environment("TOHUM")) if OS.get_environment("TOHUM") != "" else 1
	var gun := int(OS.get_environment("GUN")) if OS.get_environment("GUN") != "" else 10
	var hiz := float(OS.get_environment("HIZ")) if OS.get_environment("HIZ") != "" else 2.0
	var tarz := OS.get_environment("TARZ") if OS.get_environment("TARZ") != "" else "normal"
	var veri = load("res://src/veri.gd").new()
	var liman := OS.get_environment("LIMAN")
	if liman != "":
		veri.liman = liman
		veri.yukle()
	s = LimanSim.new(veri, tohum)
	if veri.liman_bilgi.has("basla"):
		s.hazir_baslat(veri.liman_bilgi["basla"])
	var bot := RandomNumberGenerator.new()
	bot.seed = tohum
	s.seviye_atladi.connect(func(sv: int, _o: float) -> void: acilan.append(sv))
	s.bildirim.connect(func(a: String, _g: Array, _t: String) -> void: bilgi[a] = int(bilgi.get(a, 0)) + 1)
	print("tohum %d, tarz %s, hiz %.1fx" % [tohum, tarz, hiz])
	print("gun | seviye | kasa | satis | konteyner | sivi | tren | ceza | prim-ceza | sozlesme | gider | yatirim | kapaliyken | gemi (zamaninda) | derin | olay | itibar | alinan")
	if OS.get_environment("BAS") != "":
		var iki := OS.get_environment("BAS") != "1"
		var uc := OS.get_environment("BAS") == "3"
		s.liman_seviyesi = 43 if uc else (30 if iki else 23)
		s.xp = veri.seviyeler["xp"][s.liman_seviyesi - 1]
		s.para = float(OS.get_environment("PARA")) if OS.get_environment("PARA") != "" else (6.0e7 if uc else (3.0e6 if iki else 1.4e6))
		for q in s.gl.liste:
			for i in q["seviyeler"].size():
				if i > 0 and int(q["seviyeler"][i]["sv"]) <= (42 if uc else (28 if iki else 17)):
					s.gl.seviye[q["id"]] = i
		s.gl.seviye["konteyner"] = 1
		s._uygula()
	var kutu0 := 0
	var bos_oturum := 0
	var azami_bos := 0
	for g in gun:
		var once := _toplamlar()
		alinan.clear()
		var kap := 0.0
		_gun = 20000 + g
		for o in 4:
			var yeni := alinan.size() + acilan.size()
			var t := 0.0
			var karar := 0.0
			while t < OTURUM_DK * 60.0 * hiz:
				s.ilerlet(1.0 / 15.0)
				t += 1.0 / 15.0
				karar += 1.0 / 15.0
				if int(t * 15.0) % 15 == 0:
					s.gorev.guncelle(1.0, s.liman_seviyesi)
				if karar > (6.0 if tarz != "tembel" else 25.0) * hiz:
					karar = 0.0
					_karar(tarz, bot)
			var kt: int = s.konteyner.toplam_ithal + s.konteyner.toplam_ihrac
			if s.konteyner.acik and kt == kutu0 and kt > 0:
				var ko := s.konteyner
				print("TIKANDI gun %d oturum %d: kutu %d/%d ihrac %d bozuk yanlis %d tir %s" % [g + 1, o + 1, ko.kutu_sayisi(), ko.kapasite(), ko.kutu_sayisi(1), ko.yanlislar().size(), ko.tirlar.map(func(q): return [int(q["s"]), q["durum"], q["yer"]])])
				if OS.get_environment("AYRINTI") != "": print("   gemi ", s.gemiler.map(func(q: Gemi) -> Array: return [q.yuk, q.durum, q.rihtim, q.kutular.size(), q.ihrac, q.yuklenen.size()]), " vinc ", ko.vincler.map(func(q): return [q["neden"], q["faz"]]), " makine ", ko.makine.map(func(q): return [q["gorev"], q["is"], q["kutu"]]))
				if OS.get_environment("AYRINTI") != "": print("   cekici ", ko.cekiciler.map(func(q): return [int(q["s"]), q["is"], q["kutu"].size(), q["vinc"]]), " aktif ", s.sozlesme.aktif)
			if OS.get_environment("GEMI") != "" and g + 1 >= int(OS.get_environment("GEMI")):
				print("  %d.%d gemiler %s vinc %s silo %.0f/%.0f durma %s tempo %s firtina %s tut %s" % [g + 1, o + 1, s.gemiler.map(func(q: Gemi) -> Array: return [q.ad, q.yuk, Gemi.Durum.keys()[q.durum], q.rihtim, q.ozel, int(q.kalan()), int(q.toplam())]), s.iskeleler.map(func(q): return q.vinc.get("neden", "") if q.vinc is Dictionary else str(q.vinc.neden if "neden" in q.vinc else "")), s.silo_toplam(), s.silo_kapasite(), s.olaylar.durma, s.olaylar.tempo, s.olaylar.aktif, s.piyasa.tut])
			kutu0 = kt
			bos_oturum = bos_oturum + 1 if alinan.size() + acilan.size() == yeni else 0
			azami_bos = maxi(azami_bos, bos_oturum)
			kap += s.uzakta_ilerle(ARALIK_SA[o] * 3600.0).get("tutar", 0.0)
		var son := _toplamlar()
		print("%3d | %2d | %s | %s | %s | %s | %s | %s | %s | %s | %s | %s | %s | %d (%d) | %s | %s | %.0f | %s" % [g + 1, s.liman_seviyesi, _b(s.para), _b(son[0] - once[0]), _b(son[7] - once[7]), _b(son[8] - once[8]), _b(son[9] - once[9]), _b(son[10] - once[10]), _b(son[1] - once[1]),
			_b(son[2] - once[2]), _b(son[3] - once[3]), _b(son[4] - once[4]), _b(kap), son[5] - once[5], son[6] - once[6], _b(son[11] - once[11]), _b(son[12] - once[12]), s.itibar, ", ".join(PackedStringArray(alinan))])
	print("yeni bir sey olmayan en uzun oturum dizisi: %d, kutle hatasi %.4f, bildirim: depo dolu %d, gec gemi %d, kacan gemi %d, itibar %.0f" % [azami_bos, s.kutle_hatasi(), bilgi.get("BILDIRIM_DEPO_DOLU", 0), bilgi.get("BILDIRIM_GEMI_GEC", 0), s.kacan_gemi, s.itibar])
	print("sivi: pompalanan %.0f, dokulen %.0f, kirlenen %.0f; tren %d; vana %d, sizinti %d, ceza %d, tank dolu %d" % [s.sivi.toplam_ton if "toplam_ton" in s.sivi else 0.0, s.sivi.dokulen, s.sivi.kirlenen, s.demiryolu.toplam_tren, bilgi.get("BILDIRIM_VANA", 0), bilgi.get("BILDIRIM_SIZINTI", 0), bilgi.get("BILDIRIM_CEVRE_CEZA", 0), bilgi.get("BILDIRIM_TANK_DOLU", 0)])
	print("derin: ton %.0f gemi %d ceza %d; olay %s; ekip zeka %s hata %s karar %s zarar %s; hafta %d gunluk %d basarim %d; gec olay %d" % [s.derin.toplam, s.derin.toplam_gemi, s.derin.ceza_say, s.olaylar.say, s.ekip.zeka, s.ekip.hata_say, s.ekip.karar_say, s.ekip.zarar, int(s.gorev.sayac.get("hafta_gemisi", 0)), int(s.gorev.sayac.get("gunluk_gorev", 0)), s.hedef.yildiz(), bilgi.get("BILDIRIM_OLAY_GEC", 0)])
	print("sure %.0f sn; kutu ithal %d ihrac %d, bozulan %d, gec tir %d" % [(Time.get_ticks_msec() - ms) / 1000.0, s.konteyner.toplam_ithal, s.konteyner.toplam_ihrac, s.konteyner.bozulan, s.konteyner.gec_tir])
	veri.free()
	quit()


var _top := {}


func _toplamlar() -> Array:
	# defterdeki gunleri birlestir
	var k := {}
	for g in s.gunler:
		if not _top.has(g["gun"]):
			_top[g["gun"]] = g["kalem"]
	for g in _top:
		for a in _top[g]:
			k[a] = float(k.get(a, 0.0)) + _top[g][a]
	for a in s.defter:
		k[a] = float(k.get(a, 0.0)) + s.defter[a]
	return [k.get("satis", 0.0) + k.get("derin", 0.0), k.get("prim", 0.0) + k.get("demuraj", 0.0), k.get("sozlesme", 0.0) + k.get("odul", 0.0), k.get("kira", 0.0) + k.get("isletme", 0.0),
		k.get("yatirim", 0.0), s.biten_gemi, int(s.gorev.sayac.get("gemi_zamaninda", 0)), k.get("konteyner", 0.0), k.get("sivi", 0.0), k.get("demiryolu", 0.0), k.get("ceza", 0.0), k.get("derin", 0.0), k.get("olay", 0.0)]


func _b(x: float) -> String:
	return "%.0fB" % (x / 1000.0)


var _gun := 0


func _karar(tarz: String, bot: RandomNumberGenerator) -> void:
	s.hedef.gun_ayarla(_gun, s)
	var g := s.bekleyen_gemi()
	if g and g.rihtim < 0 and not s.mudur_var():
		s.rihtim_ver(g, s.onerilen_rihtim(g))
	if s.konteyner.acik and tarz != "tembel":
		s.konteyner.duzelt_iste()
	if s.sivi.acik and tarz != "tembel":
		s.sivi.titiz = tarz == "normal"
		if not s.sivi.vana.is_empty():
			s.sivi.vana_kapat(s)
		if not s.sivi.sizinti.is_empty() and s.sivi.onarim <= 0.0:
			s.sivi.onar(s)
		elif s.sivi.boru_sagligi() < 0.25 and s.sivi.bakim_olur():
			s.sivi.bakim_yap(s)
	if s.sozlesme.aktif.is_empty() and not s.sozlesme.teklifler.is_empty():
		s.sozlesme_imzala({"tembel": 0, "acele": 2}.get(tarz, [0, 1, 1, 1, 2][bot.randi() % 5]))
	if s.liman_seviyesi >= 2:
		var dolu := s.silo_toplam() / s.silo_kapasite()
		for id in s.acik_yukler():
			s.tut(id, tarz != "tembel" and s.piyasa.egilim(id) > 0 and s.piyasa.carpan[id] < 1.2 and dolu < 0.55)
	if s.olaylar.karar_bekliyor() and s.olaylar.aktif["t"] > 8.0:
		s.olaylar.karar(0 if tarz != "tembel" and (s.olaylar.aktif["tur"] in ["firtina", "firsat"] or bot.randf() < 0.5) else 1, s)
	if tarz != "tembel":
		s.hedef.hafta_cagir(s)
		for b in s.hedef.basarimlar():
			s.hedef.basarim_al(b, s)
	# ekip: OYUNCU=1 ise butun isleri oyuncu yapar
	for r in Ekip.ROL:
		s.ekip.izin[r] = OS.get_environment("OYUNCU") != ""
		if s.ekip.egitim_durumu(r, s) == "" and s.ekip.egitim_ucreti(r) < s.para * 0.25:
			alinan.append("%s zeka%d" % [r, s.ekip.zeka[r] + 1])
			s.ekip.egit(r, s)
	# once acilis yatirimlari icin biriktir, yoksa en ucuzu al
	for id in ["rihtim2", "mudur", "konteyner", "sts2", "sivi", "demiryolu", "derin"]:
		if s.gl.seviye[id] == 0 and s.gelistirme_durumu(id) == "":
			alinan.append(id)
			s.gelistir(id)
		if s.gl.seviye[id] == 0 and s.gelistirme_durumu(id) == "para" and s.gl.sonraki(id)["maliyet"] < s.para * 4.0:
			return
	var en := ""
	for u in s.gl.liste:
		if s.gelistirme_durumu(u["id"]) == "" and (en == "" or s.gl.sonraki(u["id"])["maliyet"] < s.gl.sonraki(en)["maliyet"]):
			en = u["id"]
	if en != "":
		alinan.append("%s%d" % [en, s.gl.seviye[en] + 1])
		s.gelistir(en)
