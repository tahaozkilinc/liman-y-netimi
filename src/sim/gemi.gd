class_name Gemi
extends RefCounted
## Bir geminin benzetim durumu.

enum Durum { GIRIS, DEMIR, YANASMA, BAGLAMA, CALISMA, KAPAMA, AYRILMA, GITTI }

const SAKLA := ["no", "ad", "model", "yuk", "ambar", "ambar_ilk", "durum", "t", "sure", "kapak", "kazanc", "rihtim",
	"serbest", "gecen", "kizgin", "prim_c", "ceza_c", "sozlesme", "deger", "sirada",
	"sabir", "sabir_ilk", "uyari", "kacti",
	"ozel", "tur", "yukle", "fiyat", "kalite", "kutular", "yuklenen", "ihrac", "ihrac_no", "hareket_ilk"]

var no := 0
var ad := ""
var model := ""
var yuk := ""
var ambar: PackedFloat32Array = [0, 0, 0]
var ambar_ilk: PackedFloat32Array = [0, 0, 0]
var durum := Durum.GIRIS
var t := 0.0
var sure := 1.0
var kapak: PackedFloat32Array = [0, 0, 0]   ## 0 kapali, 1 acik
var kazanc := 0.0            ## bosaltilan malin o anki piyasa degeri
var rihtim := -1             ## verilen rihtim; demirdeyken -1 ya da siraya alindigi rihtim
var sirada := false          ## liman agzinda, demir yerinin bosalmasini bekliyor
var serbest := 0.0           ## serbest sure (sn): demirden bosaltma sonuna
var gecen := 0.0             ## kullanilan sure (sn)
var prim_c := 1.0            ## erken bitirme primi carpani
var ceza_c := 1.0            ## demuraj carpani
var sozlesme := false
var deger := 0.0             ## malin taban degeri
var sabir := 0.0             ## demirde daha ne kadar bekler (sn)
var sabir_ilk := 0.0         ## 0: henuz islemiyor
var uyari := 0               ## verilen sabir uyarisi sayisi
var kacti := false           ## beklemekten bikip yukuyle gitti
var kizgin := false          ## kalkista refakat romorkoru yok diye kaptan kizdi
var halat_bekler := false    ## ekrandaki romorkorler daha yanasmadi (kaydedilmez)
var halat_t := 0.0
var ozel := false            ## haftanin gemisi
var tur := "dokme"           ## dokme, konteyner, sivi ya da dev; konteynerde kalan() ve toplam() kutu sayisidir
var yukle := false           ## bos gelir, silodan doldurulur (dokme ihracat)
var fiyat := 0.0             ## ihracatta anlasilan ton fiyati
var kalite := 1.0
var kutular: Array = []      ## indirilecek kutular (yuva: guvertedeki yeri)
var yuklenen: Array = []     ## bu limanda yuklenen ihrac kutulari
var ihrac := 0               ## yuklenecek kutu sayisi
var ihrac_no: Array = []     ## sahadan henuz istenmemis ihrac kutulari
var hareket_ilk := 0


func konteyner() -> bool:
	return tur == "konteyner"


## Konteyner gemisinin tasima hatti (KonteynerGorsel.MARKA sirasi).
func hat() -> int:
	return no % 8


func sivi() -> bool:
	return tur == "sivi"


func dev() -> bool:
	return tur == "dev"


func dokme() -> bool:
	return tur == "dokme"


## Kac ambari var: kucuk yuku tek ambarli koster, buyugunu uc ambarli gemi getirir.
func ambar_say() -> int:
	var n := 0
	for t0 in ambar_ilk:
		n += 1 if t0 > 0.0 else 0
	return clampi(n, 1, 3) if dokme() else 3


## Ambarlarin gemi ortasina gore yeri. Iki ambarlida 0. ve 2. ambar ortaya yakindir.
func ambar_yeri(temel: Array) -> Array:
	return [temel[0] * 0.5, 0.0, temel[2] * 0.5] if ambar_say() == 2 else temel


## Kalan sabir orani (1 tam). Sabri islemeyen gemide hep 1.
func sabir_orani() -> float:
	return clampf(sabir / sabir_ilk, 0.0, 1.0) if sabir_ilk > 0.0 else 1.0


func toplam() -> float:
	if konteyner():
		return hareket_ilk
	return ambar_ilk[0] + ambar_ilk[1] + ambar_ilk[2]


func kalan() -> float:
	if konteyner():
		return kutular.size() + ihrac - yuklenen.size()
	if yukle:
		return maxf(0.0, toplam() - icinde())
	return icinde()


## Ambarlarda o an duran mal.
func icinde() -> float:
	return ambar[0] + ambar[1] + ambar[2]


func oran() -> float:
	return 1.0 - kalan() / maxf(toplam(), 1.0)


## Ayrilmanin p aninda yolun ne kadari gecildi: rihtimdan agir agir acilir, acik denizde sabit hizla gider.
static func ayrilma_yolu(p: float) -> float:
	return 0.8 * pow(p / 0.7, 1.3) if p < 0.7 else lerpf(0.8, 1.0, (p - 0.7) / 0.3)


func ilerleme() -> float:
	return clampf(t / maxf(sure, 0.001), 0.0, 1.0)


func gec(d: Durum, s: float) -> void:
	durum = d
	t = 0.0
	sure = s


func rihtimda() -> bool:
	return durum == Durum.BAGLAMA or durum == Durum.CALISMA or durum == Durum.KAPAMA
