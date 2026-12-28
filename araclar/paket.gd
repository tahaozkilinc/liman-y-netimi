extends SceneTree
## Indirilen liman paketlerini uretir: cikti/limanlar/<id>.pck ve data/limanlar.json icindeki boyut, sha256.
## Once: LIMAN=<id> python3 araclar/model/harita.py dunya, godot --headless --path . --import
## Kullanim: godot --headless --path . -s araclar/paket.gd      Paketlere kod girmez.

func _init() -> void:
	DirAccess.make_dir_recursive_absolute("res://cikti/limanlar")
	var yol := "res://data/limanlar.json"
	var metin := FileAccess.get_file_as_string(yol)
	for b in JSON.parse_string(metin)["limanlar"]:
		if b["id"] == "ana":
			continue
		var kok := "res://limanlar/%s/" % b["id"]
		var p := PCKPacker.new()
		var pck := "res://cikti/limanlar/%s.pck" % b["id"]
		p.pck_start(pck)
		p.add_file(kok + "harita_uretim.json", kok + "harita_uretim.json")
		var n := 1
		for alt in ["modeller/", "dokular/"]:
			for f in DirAccess.get_files_at(kok + alt):
				if not f.ends_with(".import"):
					continue
				var c := ConfigFile.new()
				c.load(kok + alt + f)
				p.add_file(kok + alt + f, kok + alt + f)
				n += 1
				for d in c.get_value("deps", "dest_files"):
					p.add_file(d, d)
					n += 1
		p.flush()
		var boy := FileAccess.open(pck, FileAccess.READ).get_length()
		var oz := FileAccess.get_sha256(pck)
		var r := RegEx.create_from_string('("id": "%s".*?"boyut": )\\d+(, "sha256": ")[0-9a-f]*' % b["id"])
		metin = r.sub(metin, "${1}%d${2}%s" % [boy, oz])
		print("%s: %d dosya, %.1f MB, %s" % [b["id"], n, boy / 1.0e6, oz.left(12)])
	FileAccess.open(yol, FileAccess.WRITE).store_string(metin)
	quit()
