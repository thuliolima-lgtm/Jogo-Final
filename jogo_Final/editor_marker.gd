@tool
extends Marker2D

@export_enum("Personagem", "Pato", "Inimigo", "Fragmento", "Tesouro") var tipo := "Inimigo":
	set(value):
		tipo = value
		queue_redraw()

func _draw() -> void:
	if not Engine.is_editor_hint():
		return
	match tipo:
		"Personagem":
			# Pirata estilizado para identificação no editor.
			draw_ellipse(Vector2(0, 17), 15.0, 5.0, Color(0.02, 0.04, 0.03, 0.35))
			draw_rect(Rect2(-11, -2, 22, 24), Color("a92e32"), true)
			draw_circle(Vector2(0, -17), 12, Color("d99b70"))
			draw_colored_polygon(PackedVector2Array([Vector2(-17,-24),Vector2(-10,-38),Vector2(0,-33),Vector2(11,-38),Vector2(17,-24)]), Color("29252a"))
			draw_line(Vector2(-12, 22), Vector2(-17, 31), Color("211a17"), 5.0)
			draw_line(Vector2(12, 22), Vector2(17, 31), Color("211a17"), 5.0)
			draw_circle(Vector2(5, -19), 1.8, Color("241916"))
		"Pato":
			draw_ellipse(Vector2(0, 20), 24.0, 7.0, Color(0.02, 0.04, 0.03, 0.3))
			draw_circle(Vector2(0, 0), 22, Color("f2c83e"))
			draw_circle(Vector2(8, -19), 15, Color("ffe36a"))
			draw_colored_polygon(PackedVector2Array([Vector2(19,-21),Vector2(38,-15),Vector2(19,-10)]), Color("ed8b25"))
			draw_circle(Vector2(13,-25), 2.2, Color("241b16"))
		"Inimigo":
			draw_circle(Vector2(0, 0), 17, Color("70402f"))
			draw_circle(Vector2(-6, -4), 4, Color("e7c49a"))
			draw_circle(Vector2(6, -4), 4, Color("e7c49a"))
			draw_line(Vector2(-8, 9), Vector2(8, 9), Color("211916"), 3.0)
		"Fragmento":
			draw_colored_polygon(PackedVector2Array([Vector2(0,-13),Vector2(11,-5),Vector2(8,12),Vector2(-8,12),Vector2(-11,-5)]), Color("f3d99a"))
			draw_line(Vector2(-5,-3), Vector2(5,-3), Color("80502d"), 2.0)
			draw_line(Vector2(-4,3), Vector2(4,3), Color("80502d"), 2.0)
		"Tesouro":
			draw_circle(Vector2.ZERO, 18, Color("e7bd45"))
			draw_line(Vector2(-10,-10), Vector2(10,10), Color("c52e2e"), 5.0)
			draw_line(Vector2(10,-10), Vector2(-10,10), Color("c52e2e"), 5.0)
