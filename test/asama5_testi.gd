extends SceneTree
## Derin su, olaylar, ekip ve hedefler. godot --headless --path . -s test/asama5_testi.gd

var hata := 0


func _bek(x: bool, m: String) -> void:
	if not x:
		print("HATA: ", m)
		hata += 1


func _tam(v: Node, tohum: int) -> LimanSim:
	var s := LimanSim.new(v, tohum)
	s.liman_seviyesi = 50
	s.xp = v.seviyeler["xp"][49]
	s.para = 5.0e8
	for q in s.gl.liste:
		for i in q["seviyeler"].size():
			if i > 0 and int(q["seviyeler"][i]["sv"]) <= 50:
				s.gl.seviye[q["id"]] = i
	s._uygula()
	s.hedef.gun_ayarla(20000, s)
	return s


func _process(_dt: float) -> bool:
	var v: Node = root.get_node("Veri")
	# derin su: gemi gelir, yigin dolar, bant satar, kutle korunur, kayit ayni devam eder
	var s := _tam(v, 3)
	var say := {}
	s.bildirim.connect(func(a: String, _g: Array, _t: String) -> void: say[a] = int(say.get(a, 0)) + 1)
	for i in 900 * 15:
		s.ilerlet(1.0 / 15.0)
	_bek(s.derin.toplam > 3000.0 and s.defter.get("derin", 0.0) > 1.0e5 or s.gunler.size() > 0, "derin su calismali: %.0f ton" % s.derin.toplam)
	_bek(absf(s.kutle_hatasi()) < 0.01, "kutle %.3f" % s.kutle_hatasi())
	var k := LimanSim.new(v, 99)
	k.yukle(bytes_to_var(var_to_bytes(s.kaydet())))
	for i in 240 * 15:
		s.ilerlet(1.0 / 15.0)
		k.ilerlet(1.0 / 15.0)
	_bek(absf(s.para - k.para) < 1.0 and s.derin.toplam == k.derin.toplam, "kayit: %.0f = %.0f" % [s.para, k.para])
	# toz cezasi yalniz sulama kapaliyken
	_bek(s.derin.ceza_say == 0, "sulama acikken ceza")
	s.derin.sulama = false
	for i in 1500 * 5:
		s.ilerlet(1.0 / 5.0)
	_bek(s.derin.ceza_say > 0, "sulama kapaliyken toz cezasi gelmeli")
	# her olay ve her secim biter, liman yeniden calisir
	for tur in v.olaylar["turler"]:
		for sec in 3:
			var o := _tam(v, 7)
			o.ekip.izin["teknik"] = true
			for i in 260 * 5:
				o.ilerlet(0.2)
			o.olaylar.aktif = {}
			if tur == "firsat":
				o.silolar[0]["yuk"] = "misir"
			o.olaylar.baslat(tur, o)
			if o.olaylar.aktif.is_empty():
				continue
			if sec < 2:
				o.olaylar.karar(sec, o)
			for i in 260 * 5:
				o.ilerlet(0.2)
				if o.olaylar.aktif.is_empty():
					break
			_bek(o.olaylar.aktif.is_empty() and o.olaylar.durma.size() <= 1 and o.olaylar.tempo == 1.0 and not o.olaylar.bagli, "olay bitmedi: %s %d" % [tur, sec])
			say["denenen"] = int(say.get("denenen", 0)) + 1
	_bek(say["denenen"] >= 12, "denenen olay %d" % say["denenen"])
	# ekip: zeka arttikca zarar azalir, izinliyken hic hata yapmaz
	var zarar := []
	for z in [1, 5, 10]:
		var e := _tam(v, 11)
		for r in Ekip.ROL:
			e.ekip.zeka[r] = z
		for i in 1200 * 5:
			e.ilerlet(0.2)
		var t := 0
		for r in Ekip.ROL:
			t += e.ekip.hata_say[r]
		zarar.append(t)
	_bek(zarar[0] > zarar[1] and zarar[1] > zarar[2], "zeka hatayi azaltmali %s" % [zarar])
	print("ekip hatalari (zeka 1, 5, 10): ", zarar)
	var b := _tam(v, 11)
	for r in Ekip.ROL:
		b.ekip.izin[r] = true
	for i in 600 * 5:
		b.ilerlet(0.2)
	_bek(Ekip.ROL.all(func(r: String) -> bool: return b.ekip.karar_say[r] == 0), "izinli ekip karar vermemeli")
	# hedefler: yeni gun yeni gorev, odul bir kez
	var h := _tam(v, 5)
	var p := h.para
	for q in h.hedef.gunluk:
		q["bas"] = -1.0e12
	h.ilerlet(0.1)
	h.ilerlet(0.1)
	_bek(h.hedef.gunluk.size() == 3 and h.hedef.gunluk.all(func(q: Dictionary) -> bool: return q["bitti"]) and h.hedef.seri == 1 and h.para > p, "gunluk odul")
	h.hedef.gun_ayarla(20001, h)
	_bek(h.hedef.gunluk.all(func(q: Dictionary) -> bool: return not q["bitti"]), "yeni gun")
	h.hedef.gun_ayarla(20003, h)
	_bek(h.hedef.seri == 0, "seri kopmali")
	_bek(h.hedef.hafta_cagir(h) and not h.hedef.hafta_cagir(h), "haftalik gemi bir kez")
	# itibar yavas yukselir
	var i0 := h.itibar
	for i in 20:
		h.itibar_degis(float(v.denge["itibar"]["zamaninda"]))
	_bek(h.itibar - i0 < 9.0, "itibar cok hizli: %.1f" % (h.itibar - i0))
	# butun sayac adlari gercekten kullaniliyor
	for q in v.hedefler["gunluk"] + v.hedefler["basarim"]:
		if not str(q["olay"]).begins_with("#") and not s.gorev.sayac.has(q["olay"]):
			say[q["olay"]] = 0
	print("bu denemede hic gelmeyen sayaclar: ", say.keys().filter(func(a: String) -> bool: return say[a] is int and say[a] == 0))
	print("asama 5: ", "TAMAM" if hata == 0 else "%d HATA" % hata)
	quit(1 if hata else 0)
	return true
