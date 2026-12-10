extends Control
# Tela de abertura de cada fase.


func _draw() -> void:
	Game.desenhar_fundo(self, Game.fase - 1)


func _ready() -> void:
	var cfg: Dictionary = Game.FASES[Game.fase - 1]

	var centro := CenterContainer.new()
	centro.set_anchors_preset(Control.PRESET_FULL_RECT)
	$Interface.add_child(centro)

	var painel := PanelContainer.new()
	painel.add_theme_stylebox_override("panel", Game.caixa(Color(0.05, 0.12, 0.2, 0.8), 20, 36, 56))
	centro.add_child(painel)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	painel.add_child(v)

	var fase := Game.rotulo("FASE %d" % Game.fase, 28, Color("f3e3b3"))
	fase.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(fase)

	var nome := Game.rotulo(cfg["nome"], 64, Color("f3c64a"))
	nome.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nome.add_theme_constant_override("outline_size", 8)
	nome.add_theme_color_override("font_outline_color", Color("5a3a1c"))
	v.add_child(nome)

	var texto := Game.rotulo(cfg["texto"], 22, Color("f3e3b3"))
	texto.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	texto.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	texto.custom_minimum_size = Vector2(560, 0)
	v.add_child(texto)

	var objetivo_texto := ""
	if Game.fase == 1:
		objetivo_texto = "OBJETIVO: siga as pistas, encontre o X vermelho no mapa e cave exatamente nesse local."
	else:
		objetivo_texto = "MISSÃO: encontre o X do tesouro, derrote os 6 guardas com X e só depois cave sobre o tesouro. Monte no pato com E para ganhar velocidade e causar mais dano. A pé: 1 de dano; montado: 2 de dano. Cuidado: os guardas perseguem e tiram 1 vida quando alcançam você! Você começa com 3 vidas."
	var objetivo := Game.rotulo(objetivo_texto, 20, Color("fff0b8"))
	objetivo.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	objetivo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	objetivo.custom_minimum_size = Vector2(600, 0)
	v.add_child(objetivo)

	if Game.fase > 1:
		var placar := Game.rotulo("Pontos: %d    Vidas: %d" % [Game.pontos, Game.vidas], 22, Color.WHITE)
		placar.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(placar)

	var espaco := Control.new()
	espaco.custom_minimum_size = Vector2(0, 8)
	v.add_child(espaco)

	if Game.fase > 1:
		var controles := Game.rotulo("CONTROLES: WASD/QFZC para mover | X para atacar | E para montar/descer do pato | Espaço para cavar", 16, Color("d9eaf0"))
		controles.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		controles.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		controles.custom_minimum_size = Vector2(600, 0)
		v.add_child(controles)

	var btn := Button.new()
	btn.text = "Começar"
	btn.custom_minimum_size = Vector2(240, 56)
	btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	btn.add_theme_font_size_override("font_size", 24)
	Game.estilo_botao(btn)
	btn.pressed.connect(func(): Game.ir_para("res://jogo.tscn"))
	v.add_child(btn)
	btn.grab_focus()

	painel.modulate.a = 0.0
	create_tween().tween_property(painel, "modulate:a", 1.0, 0.5)
