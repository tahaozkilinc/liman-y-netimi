class_name Egri
extends Control
## Kucuk fiyat grafigi: son 2 oyun gunu, taban cizgisi ve son nokta.

var deger: PackedFloat32Array = []
var renk := Tema.VURGU
var alt := 0.7
var ust := 1.36


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func koy(d: PackedFloat32Array, r: Color) -> void:
	deger = d
	renk = r
	queue_redraw()


func _nokta(i: int) -> Vector2:
	var pay := 8.0
	return Vector2(pay + (size.x - 2.0 * pay) * i / maxf(deger.size() - 1, 1), pay + (size.y - 2.0 * pay) * (1.0 - (deger[i] - alt) / (ust - alt)))


func _draw() -> void:
	draw_style_box(Tema.kutu(Color(0.02, 0.05, 0.08, 0.7), 10), Rect2(Vector2.ZERO, size))
	var y := 8.0 + (size.y - 16.0) * (1.0 - (1.0 - alt) / (ust - alt))
	draw_dashed_line(Vector2(8, y), Vector2(size.x - 8, y), Color(1, 1, 1, 0.22), 2.0, 8.0)
	if deger.size() < 2:
		return
	var p: PackedVector2Array = []
	for i in deger.size():
		p.append(_nokta(i))
	draw_polyline(p, renk, 4.0, true)
	draw_circle(p[-1], 7.0, renk)
	draw_circle(p[-1], 3.0, Color.WHITE)
