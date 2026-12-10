@tool
extends Node2D

## Pré-visualização exclusiva do editor. Não participa da execução do jogo.

func _enter_tree() -> void:
	visible = Engine.is_editor_hint()
	set_process(Engine.is_editor_hint())

func _draw() -> void:
	if not Engine.is_editor_hint():
		return

	# Área de água e moldura do mapa.
	draw_rect(Rect2(Vector2(24, 24), Vector2(850, 760)), Color("174b62"), true)
	draw_rect(Rect2(Vector2(24, 24), Vector2(850, 760)), Color("e2c58c"), false, 8.0)
	for i in range(10):
		for j in range(8):
			var p := Vector2(65 + i * 82 + (j % 2) * 24, 65 + j * 88)
			draw_arc(p, 13.0, 0.2, 2.8, 12, Color(0.75, 0.9, 0.92, 0.35), 2.0)

	# Ilha principal, praia e vegetação.
	var ilha := PackedVector2Array([
		Vector2(190, 160), Vector2(330, 105), Vector2(510, 130),
		Vector2(690, 220), Vector2(770, 365), Vector2(700, 560),
		Vector2(540, 690), Vector2(330, 675), Vector2(155, 555),
		Vector2(105, 365)
	])
	draw_colored_polygon(ilha, Color("d5b77d"))
	var ilha_fechada := ilha.duplicate()
	ilha_fechada.append(ilha[0])
	draw_polyline(ilha_fechada, Color("6f5235"), 5.0, true)
	draw_circle(Vector2(440, 390), 235, Color("477d4b"))
	draw_circle(Vector2(440, 390), 198, Color("5c9652"))

	# Rochas, vegetação e trilha.
	for p in [Vector2(270,245), Vector2(600,250), Vector2(620,485), Vector2(280,520), Vector2(450,205)]:
		draw_colored_polygon(PackedVector2Array([p + Vector2(-22,12), p + Vector2(-10,-20), p + Vector2(14,-25), p + Vector2(28,10)]), Color("777b70"))
	for p in [Vector2(220,350), Vector2(650,370), Vector2(350,590), Vector2(540,570), Vector2(470,280)]:
		draw_line(p, p + Vector2(0,-25), Color("76502c"), 6.0)
		draw_circle(p + Vector2(0,-31), 17, Color("245c3c"))
	draw_polyline(PackedVector2Array([Vector2(420,650), Vector2(370,560), Vector2(440,475), Vector2(380,385), Vector2(465,300)]), Color("d4bd8b"), 18.0, true)

	# Título e legenda do preview.
	draw_string(ThemeDB.fallback_font, Vector2(55, 65), "ILHA DA CAVEIRA — VISUALIZAÇÃO DO EDITOR", HORIZONTAL_ALIGNMENT_LEFT, 700, 22, Color("fff0c9"))
	draw_string(ThemeDB.fallback_font, Vector2(55, 745), "Personagem • Pato • Guardas • Fragmentos • Tesouro bloqueado", HORIZONTAL_ALIGNMENT_LEFT, 780, 16, Color("fff0c9"))
