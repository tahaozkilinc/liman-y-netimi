extends Node
## Ses denetimi: olaylar dogru sesi cagiriyor mu, donguler basliyor mu, kapatinca susuyor mu.
## xvfb gerekmez: godot --headless --path . res://test/ses_testi.tscn

func _ready() -> void:
	Veri.liman_sec("fiyort")
	var ana: Node = load("res://src/ana.tscn").instantiate()
	ana.kayitli = false
	add_child(ana)
	ana.set_process(false)
	var s: Ses = ana.ses
	ana.dunya.kamera.hedef = ana.dunya.rihtim_yeri(0)
	for i in 15 * 1500:
		ana.sim.ilerlet(1.0 / 15.0)
		if i % 4 == 0:
			for g in ana.sim.gemiler:
				if g.durum == Gemi.Durum.DEMIR and g.rihtim < 0:
					for r in 3:
						ana.sim.rihtim_ver(g, r)
		s.guncelle(1.0 / 15.0, 1.0 / 15.0)
		for p in s._kanal:
			if i % 30 == 0:
				p.stop()
	print("calanlar: ", s.calan)
	var hata := []
	for ad in ["gemi", "romorkor", "gemi_iki", "kepce", "kutu", "para", "marti"]:
		if not s.calan.has(ad):
			hata.append(ad)
	if not s._dongu["deniz"].playing:
		hata.append("deniz dongusu")
	var tik: Button = ana.arayuz._ayar_dugme["efekt"]
	var once: int = s.calan.get("dokun", 0)
	tik.pressed.emit()
	if s.efekt or tik.text.ends_with(tr("SES_ACIK")):
		hata.append("efekt kapanmadi")
	ana.arayuz._ayar_dugme["ortam"].pressed.emit()
	for i in 60:
		s.guncelle(0.1, 0.1)
	if s._dongu.values().any(func(p: AudioStreamPlayer) -> bool: return p.playing):
		hata.append("ortam susmadi")
	if s.calan.get("dokun", 0) > once + 1:
		hata.append("kapaliyken dokunma sesi")
	print("ses: ", "TAMAM" if hata.is_empty() else str(hata))
	get_tree().quit(0 if hata.is_empty() else 1)
