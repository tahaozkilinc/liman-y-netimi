class_name Bildirimler
extends RefCounted
## Telefon bildirimleri. Uygulama arka plana gecerken liman kopyasi ileri sarilir, neyin ne zaman
## olacagi bulunur ve telefona zamanli bildirim olarak verilir. Internet gerekmez.
##   iOS: plan ve izin istegi dosya ile araclar/ios/bildirim.mm koduna gecer
##   Android: araclar/android/Bildirim.java dogrudan cagrilir

const PLAN := "user://bildirim_plan.json"
const IZIN_ISTE := "user://bildirim_izin_iste"
const DURUM := "user://bildirim_durum.txt"
const JAVA := "com.limanustasi.Bildirim"

static var acik := false
static var _java: Variant = null
static var _baktim := false


static func _java_al() -> Variant:
	if not _baktim:
		_baktim = true
		if OS.get_name() == "Android" and Engine.has_singleton("AndroidRuntime"):
			_java = JavaClassWrapper.wrap(JAVA)
	return _java


static func destek() -> bool:
	return OS.get_name() == "iOS" or _java_al() != null


static func izin_iste() -> void:
	if OS.get_name() == "iOS":
		var f := FileAccess.open(IZIN_ISTE, FileAccess.WRITE)
		if f:
			f.store_string("1")
	elif _java_al():
		OS.request_permission("android.permission.POST_NOTIFICATIONS")


## Kullanici izni telefon ayarlarindan kapatmis mi?
static func engelli() -> bool:
	if OS.get_name() == "iOS":
		return FileAccess.get_file_as_string(DURUM).strip_edges() == "red" if FileAccess.file_exists(DURUM) else false
	if _java_al():
		return not _java.izinVar(Engine.get_singleton("AndroidRuntime").getActivity())
	return false


## Uygulama kapaninca gelecek bildirimler: [{"sn", "tur", "metin"}], zamana gore sirali.
static func planla(sim: LimanSim, yerel := yerel_an()) -> Array:
	var a: Dictionary = Veri.denge["bildirim"]
	var l := []
	var k := LimanSim.new(Veri, 1)
	k.yukle(bytes_to_var(var_to_bytes(sim.kaydet())))
	k.uzakta = true
	var t := [0.0]
	var ekle := func(tur: String, sn: float, metin: String) -> void:
		if l.all(func(q: Dictionary) -> bool: return q["tur"] != tur):
			l.append({"sn": maxf(sn, float(a["en_erken_sn"])), "tur": tur, "metin": metin})
	var dinle := func(ad: String, arg: Array, _tur: String) -> void:
		match ad:
			"BILDIRIM_DEMIRDE":
				if not k.mudur_var():
					ekle.call("demir", t[0], _tr("TB_DEMIRDE").format(arg))
			"BILDIRIM_GEMI_BITTI", "BILDIRIM_GEMI_GEC":
				ekle.call("bitti", t[0], _tr("TB_GEMI_BITTI" if ad == "BILDIRIM_GEMI_BITTI" else "TB_GEMI_GEC").format(arg))
			"BILDIRIM_DEPO_DOLU":
				ekle.call("depo", t[0], _tr("TB_DEPO"))
			"BILDIRIM_TANK_DOLU":
				ekle.call("tank", t[0], _tr("TB_TANK").format([_tr(str(arg[0]).trim_prefix("@"))]))
			"BILDIRIM_YANLIS_ISTIF":
				ekle.call("istif", t[0], _tr("TB_YANLIS_ISTIF"))
			"OLAY_ARIZA", "OLAY_TIR", "OLAY_GUMRUK", "OLAY_FIRTINA", "OLAY_FIRSAT", "OLAY_GREV", "OLAY_ELEKTRIK", "OLAY_DENETIM":
				if not k.ekip.calisiyor("teknik", k):
					ekle.call("olay", t[0], _tr("TB_OLAY").format([_tr(ad)]))
	k.bildirim.connect(dinle)
	var sure: float = Veri.denge["uzakta"]["sn"]
	while t[0] < sure:
		k.ilerlet(1.0)
		t[0] += 1.0
	for id in sim.gl.insaat:
		var i: Dictionary = sim.gl.insaat[id]
		ekle.call("insaat", i["sure"] - i["t"], _tr("TB_INSAAT").format([_tr(sim.gl.tanim[id]["ad"])]))
	var b := sim.bekleyen_gemi()
	if b and b.rihtim < 0 and not sim.mudur_var():
		ekle.call("demir", float(a["bekleyen_sn"]), _tr("TB_BEKLIYOR").format([b.ad]))
	ekle.call("kasa", float(Veri.denge["cevrimdisi"]["azami_saat"]) * 3600.0, _tr("TB_KASA"))
	for r in sim.ekip.egitim:
		var e: Dictionary = sim.ekip.egitim[r]
		ekle.call("egitim", e["sure"] - e["t"], _tr("TB_EGITIM").format([_tr("EKIP_" + str(r).to_upper())]))
	if sim.liman_seviyesi >= int(Veri.hedefler["acilis_seviyesi"]):
		ekle.call("gunluk", sabah(yerel, 1, a["sabah_saat"]), _tr("TB_GUNLUK"))
	if sim.liman_seviyesi >= int(Veri.hedefler["haftalik"]["sv"]):
		if sim.hedef.haftalik == "hazir":
			ekle.call("hafta", sabah(yerel, 0, a["aksam_saat"]), _tr("TB_HAFTA_BEKLIYOR"))
		else:
			ekle.call("hafta", sabah(yerel, 7 - (int(yerel / 86400.0) + 3) % 7, a["ogle_saat"]), _tr("TB_HAFTA"))
	for n in [1, 3, 7]:
		ekle.call("don_%d" % n, sabah(yerel, n, a["aksam_saat"]), _tr("TB_DON_%d" % n))
	l.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return x["sn"] < y["sn"])
	# ust uste calmasin
	for i in range(1, l.size()):
		l[i]["sn"] = maxf(l[i]["sn"], l[i - 1]["sn"] + float(a["ara_sn"]))
	return l


static func yerel_an() -> float:
	return Time.get_unix_time_from_system() + float(Time.get_time_zone_from_system()["bias"]) * 60.0


## gun_sonra gun sonraki belli saate kalan sure (sn). O saat bugun gectiyse ertesi gune kalir.
static func sabah(yerel: float, gun_sonra: int, saat: float) -> float:
	var sn := (floorf(yerel / 86400.0) + gun_sonra) * 86400.0 + saat * 3600.0 - yerel
	return sn if sn > 600.0 else sn + 86400.0


static func _tr(m: String) -> String:
	return TranslationServer.translate(m)


## Arka plana gecerken: plani telefona verir.
static func kur(sim: LimanSim) -> void:
	if not acik or not destek():
		return
	var l := planla(sim)
	var j := JSON.stringify({"baslik": _tr("OYUN_ADI"), "liste": l})
	if OS.get_name() == "iOS":
		var f := FileAccess.open(PLAN, FileAccess.WRITE)
		if f:
			f.store_string(j)
	else:
		_java.planla(Engine.get_singleton("AndroidRuntime").getActivity(), j)


## Oyuna donunce: bekleyen ve gosterilen bildirimler silinir.
static func temizle() -> void:
	if OS.get_name() == "iOS":
		if FileAccess.file_exists(PLAN):
			DirAccess.remove_absolute(PLAN)
	elif _java_al():
		_java.temizle(Engine.get_singleton("AndroidRuntime").getActivity())
