extends Node
## Giris noktasi: benzetim, dunya ve arayuzu baglar.

var sim: LimanSim
var dunya: Dunya
var arayuz: CanvasLayer
var hiz := 1.0


func _ready() -> void:
	Engine.max_fps = 60
	sim = LimanSim.new(Veri)
	dunya = Dunya.new()
	add_child(dunya)
	dunya.kur(sim)


func _process(dt: float) -> void:
	dt = minf(dt, 0.1)
	var sdt := dt * hiz
	if sdt > 0.0:
		sim.ilerlet(sdt)
	dunya.guncelle(dt, sdt)
