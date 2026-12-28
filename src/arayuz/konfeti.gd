class_name Konfeti
extends Node2D
## Ekranin ustunden dokulen kagit parcalari; bitince kendini siler.

const RENK := [Color(0.16, 0.62, 0.95), Color(0.97, 0.69, 0.25), Color(0.38, 0.83, 0.50), Color(0.93, 0.39, 0.32), Color(0.95, 0.95, 0.98)]


func baslat() -> void:
	var g := get_viewport_rect().size
	for r in RENK:
		var p := CPUParticles2D.new()
		p.position = Vector2(g.x * 0.5, -30.0)
		p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
		p.emission_rect_extents = Vector2(g.x * 0.5, 10.0)
		p.amount = 14
		p.lifetime = 2.8
		p.one_shot = true
		p.explosiveness = 0.55
		p.direction = Vector2.DOWN
		p.spread = 30.0
		p.initial_velocity_min = 150.0
		p.initial_velocity_max = 520.0
		p.gravity = Vector2(0, 420)
		p.angle_max = 360.0
		p.angular_velocity_min = -420.0
		p.angular_velocity_max = 420.0
		p.scale_amount_min = 9.0
		p.scale_amount_max = 17.0
		p.color = r
		var s := Gradient.new()
		s.set_color(0, Color.WHITE)
		s.set_color(1, Color(1, 1, 1, 0))
		s.set_offset(0, 0.7)
		p.color_ramp = s
		add_child(p)
		p.emitting = true
	get_tree().create_timer(3.4).timeout.connect(queue_free)
