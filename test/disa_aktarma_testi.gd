extends SceneTree
## Disa aktarma ayari oyunun yukledigi hicbir modeli disarida birakmamali.
## Calistirma: godot --headless --path . -s test/disa_aktarma_testi.gd

func _init() -> void:
	var hata := 0
	var c := ConfigFile.new()
	c.load("res://export_presets.cfg")
	var harita: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/harita.json"))
	var gerek := []
	for b in harita["bolgeler"]:
		if ResourceLoader.exists("res://assets/modeller/bolge_%s.glb" % b["id"]):
			gerek.append("assets/modeller/bolge_%s.glb" % b["id"])
	# kodda adi gecen modeller
	var re := RegEx.create_from_string("aglar\\(\"([a-z0-9_]+)\"\\)")
	for d in ["dunya", "arayuz"]:
		for f in DirAccess.get_files_at("res://src/" + d):
			if f.ends_with(".gd"):
				for m in re.search_all(FileAccess.get_file_as_string("res://src/%s/%s" % [d, f])):
					gerek.append("assets/modeller/%s.glb" % m.get_string(1))
	for s in c.get_sections():
		for q in str(c.get_value(s, "exclude_filter", "")).split(",", false):
			for g in gerek:
				if g.match(q.strip_edges()):
					print("HATA: %s disarida kaliyor (%s)" % [g, c.get_value(s, "name", s)])
					hata += 1
	print("DISA AKTARMA: %d model denetlendi, %s" % [gerek.size(), "TAMAM" if hata == 0 else "%d HATA" % hata])
	quit(1 if hata else 0)
