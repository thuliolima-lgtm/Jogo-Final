
extends Control
# Tela principal: o aluno segue as dicas (botões ou W A S D) e depois cava.

const Mapa := preload("res://mapa.gd")
const Pato := preload("res://pato.gd")
const MiniMapaTesouro := preload("res://mapa_tesouro.gd")

var _mapa: Mapa
var _lbl_rodada: Label
var _lbl_pontos: Label
var _vidas: Control
var _lbl_msg: Label
var _lbl_dica: Label
var _lbl_pistas: Array[Label] = []
var _botoes: Dictionary = {}
var _btn_cavar: Button
var _btn_reiniciar: Button
var _coord_x: SpinBox
var _coord_y: SpinBox
var _lbl_coord: Label

var _cfg: Dictionary
var _cardeais := false
var _pistas: Array = []
var _tesouro := Vector2i.ZERO
var _pos := Mapa.CENTRO
var _passos_dados := 0
var _tentativas := 0
var _ativo := false

var _pato_cel := Vector2i(-1, -1)
var _pato_achado := false
var _montado_pato := false
var _montar_apos_dica := false
var _pato_perto := false
var _dica_pato := ""
var _overlay: Control
var _mini_mapa: MapaTesouro
var _bussola: Control
var _invulnerabilidade := 0.0
var _vida_pato := 5
var _invulnerabilidade_pato := 0.0
var _vida_maxima := Game.VIDAS_INICIAIS
var _bonus_vida_pato_aplicado := false


func _draw() -> void:
	Game.desenhar_fundo(self, Game.fase - 1)


func _ready() -> void:
	_cfg = Game.FASES[Game.fase - 1]
	_cardeais = _cfg["cardeais"]

	var margem: MarginContainer = $Interface/Margem
	var raiz: VBoxContainer = $Interface/Margem/Layout
	var hud: PanelContainer = $Interface/Margem/Layout/HUD
	var area: HBoxContainer = $Interface/Margem/Layout/AreaPrincipal
	_mapa = $Interface/Margem/Layout/AreaPrincipal/Mapa as Mapa
	var painel_lateral: PanelContainer = $Interface/Margem/Layout/AreaPrincipal/ShadowBox
	var conteudo_lateral: VBoxContainer = $Interface/Margem/Layout/AreaPrincipal/ShadowBox/PainelLateral

	for lado in ["left", "right", "top", "bottom"]:
		margem.add_theme_constant_override("margin_" + lado, 18)

	raiz.add_theme_constant_override("separation", 12)
	area.add_theme_constant_override("separation", 20)

	_mapa.fase = Game.fase
	_mapa.custom_minimum_size = Vector2(660, 660)
	_mapa.jogador_mudou.connect(_ao_mudou_celula)
	_mapa.jogador_atingido.connect(_ao_receber_dano)
	_mapa.pato_atingido.connect(_ao_pato_receber_dano)
	_mapa.fragmento_mapa_coletado.connect(_ao_coletar_fragmento_mapa)

	_criar_topo(hud)
	_criar_painel_direito(conteudo_lateral, painel_lateral)
	_mini_mapa.fase = Game.fase
	_mapa.configurar_inimigos()
	_configurar_interface_exploracao(margem, raiz, area, hud, painel_lateral)
	_configurar_hud_vida()

	_nova_rodada()


func _dir_ok(d: int) -> bool:
	return (not _cardeais) or d % 2 == 0


# ---------- construção da interface ----------

func _criar_topo(painel: PanelContainer) -> void:
	painel.add_theme_stylebox_override("panel", Game.caixa(Color(0.05, 0.12, 0.2, 0.75), 12, 10, 18))

	var h := HBoxContainer.new()
	painel.add_child(h)

	_lbl_rodada = Game.rotulo("", 24, Color("f3e3b3"))
	_lbl_rodada.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(_lbl_rodada)

	_lbl_pontos = Game.rotulo("", 24, Color("f3e3b3"))
	_lbl_pontos.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lbl_pontos.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	h.add_child(_lbl_pontos)

	_vidas = Control.new()
	_vidas.custom_minimum_size = Vector2(110, 32)
	_vidas.draw.connect(_desenhar_vidas)
	h.add_child(_vidas)


func _criar_painel_direito(v: VBoxContainer, shadow_box: PanelContainer) -> void:
	var shadow_style := StyleBoxFlat.new()
	shadow_style.bg_color = Color(0.04, 0.12, 0.19, 0.94)
	shadow_style.set_corner_radius_all(18)
	shadow_style.shadow_color = Color(0, 0, 0, 0.42)
	shadow_style.shadow_size = 18
	shadow_style.shadow_offset = Vector2(5, 7)
	shadow_box.add_theme_stylebox_override("panel", shadow_style)

	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	v.add_theme_constant_override("separation", 14)

	var linha := HBoxContainer.new()
	linha.add_theme_constant_override("separation", 12)
	v.add_child(linha)

	var perg := PanelContainer.new()
	perg.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	perg.add_theme_stylebox_override("panel", Game.caixa(Color("f0deb0"), 14, 12, 10))

	var pv := VBoxContainer.new()
	pv.add_theme_constant_override("separation", 2)
	perg.add_child(pv)

	var titulo := Game.rotulo("MAPA DA ILHA", 20, Color("5a3a1c"))
	titulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pv.add_child(titulo)

	_mini_mapa = MiniMapaTesouro.new()
	_mini_mapa.custom_minimum_size = Vector2(220, 132)
	pv.add_child(_mini_mapa)

	for i in 8:
		var l := Game.rotulo("", 17, Color("5a3a1c"))
		pv.add_child(l)
		_lbl_pistas.append(l)

	_lbl_dica = Game.rotulo("", 15, Color("8a2f1c"))
	_lbl_dica.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_lbl_dica.custom_minimum_size = Vector2(260, 66)
	pv.add_child(_lbl_dica)

	linha.add_child(perg)

	var centro := CenterContainer.new()
	linha.add_child(centro)

	var grade := GridContainer.new()
	grade.columns = 3
	grade.add_theme_constant_override("h_separation", 8)
	grade.add_theme_constant_override("v_separation", 8)
	centro.add_child(grade)

	var ordem := [7, 0, 1, 6, -1, 2, 5, 4, 3]

	for d in ordem:
		var b := Button.new()
		b.custom_minimum_size = Vector2(80, 60)
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_font_size_override("font_size", 20)

		if d == -1:
			b.text = "Cavar"
			Game.estilo_botao(b, Color("e8b93c"))
			b.pressed.connect(_cavar)
			_btn_cavar = b
		else:
			b.text = Game.SIGLAS[d]
			Game.estilo_botao(b, Color("f0deb0"))
			b.pressed.connect(_andar.bind(d))
			_botoes[d] = b

			if not _dir_ok(d):
				b.modulate.a = 0.0
				b.mouse_filter = Control.MOUSE_FILTER_IGNORE

		grade.add_child(b)

	var coord_painel := PanelContainer.new()
	coord_painel.name = "PainelCoordenadas_ShadowBox"

	var coord_style := StyleBoxFlat.new()
	coord_style.bg_color = Color(0.04, 0.12, 0.19, 0.9)
	coord_style.set_corner_radius_all(14)
	coord_style.shadow_color = Color(0, 0, 0, 0.35)
	coord_style.shadow_size = 10
	coord_style.shadow_offset = Vector2(3, 4)
	coord_painel.add_theme_stylebox_override("panel", coord_style)

	var coord_v := VBoxContainer.new()
	coord_v.add_theme_constant_override("separation", 6)
	coord_painel.add_child(coord_v)

	var coord_titulo := Game.rotulo("COORDENADAS DO BAÚ", 19, Color("f3c64a"))
	coord_titulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	coord_v.add_child(coord_titulo)

	_lbl_coord = Game.rotulo("Descubra X e Y pelas pistas e pelo mapa.", 14, Color("f3e3b3"))
	_lbl_coord.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	coord_v.add_child(_lbl_coord)

	var coord_h := HBoxContainer.new()
	coord_h.alignment = BoxContainer.ALIGNMENT_CENTER

	var lx := Game.rotulo("X:", 18, Color.WHITE)
	coord_h.add_child(lx)

	_coord_x = SpinBox.new()
	_coord_x.min_value = -12
	_coord_x.max_value = 12
	_coord_x.step = 1
	_coord_x.custom_minimum_size = Vector2(100, 38)
	coord_h.add_child(_coord_x)

	var ly := Game.rotulo("Y:", 18, Color.WHITE)
	coord_h.add_child(ly)

	_coord_y = SpinBox.new()
	_coord_y.min_value = -12
	_coord_y.max_value = 12
	_coord_y.step = 1
	_coord_y.custom_minimum_size = Vector2(100, 38)
	coord_h.add_child(_coord_y)

	coord_v.add_child(coord_h)
	v.add_child(coord_painel)

	_lbl_msg = Game.rotulo("", 20, Color("f3e3b3"))
	_lbl_msg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_lbl_msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_msg.custom_minimum_size = Vector2(0, 56)
	v.add_child(_lbl_msg)

	var teclas := "W A S D: mover   |   E: montar/descer do pato   |   Espaço: cavar   |   X: atacar"

	if not _cardeais:
		teclas = "W A S D + Q F Z C: mover   |   E: montar/descer do pato   |   Espaço: cavar   |   X: atacar"

	var lbl_teclas := Game.rotulo(teclas, 16, Color("cfe3ea"))
	lbl_teclas.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(lbl_teclas)

	_btn_reiniciar = Button.new()
	_btn_reiniciar.text = "Recomeçar percurso"
	_btn_reiniciar.focus_mode = Control.FOCUS_NONE
	_btn_reiniciar.custom_minimum_size = Vector2(0, 44)
	_btn_reiniciar.add_theme_font_size_override("font_size", 18)
	Game.estilo_botao(_btn_reiniciar, Color("2c6580"), Color("f3e3b3"))
	_btn_reiniciar.pressed.connect(_ao_reiniciar)
	v.add_child(_btn_reiniciar)


func _configurar_interface_exploracao(margem: MarginContainer, raiz: VBoxContainer, area: HBoxContainer, hud: PanelContainer, painel_lateral: PanelContainer) -> void:
	hud.visible = false
	painel_lateral.visible = false

	for lado in ["left", "right", "top", "bottom"]:
		margem.add_theme_constant_override("margin_" + lado, 0)

	raiz.add_theme_constant_override("separation", 0)
	area.add_theme_constant_override("separation", 0)

	_mapa.custom_minimum_size = Vector2.ZERO
	_mapa.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_mapa.size_flags_vertical = Control.SIZE_EXPAND_FILL

	if _mini_mapa.get_parent() != null:
		_mini_mapa.get_parent().remove_child(_mini_mapa)

	$Interface.add_child(_mini_mapa)
	_mini_mapa.name = "Minimapa"
	_mini_mapa.custom_minimum_size = Vector2(190, 190)
	_mini_mapa.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_mini_mapa.offset_left = -205.0
	_mini_mapa.offset_top = 16.0
	_mini_mapa.offset_right = -15.0
	_mini_mapa.offset_bottom = 206.0
	_mini_mapa.mouse_filter = Control.MOUSE_FILTER_IGNORE

	_bussola = Control.new()
	_bussola.name = "Bussola"
	_bussola.custom_minimum_size = Vector2(108, 108)
	_bussola.position = Vector2(16, 16)
	_bussola.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bussola.draw.connect(_desenhar_bussola)
	$Interface.add_child(_bussola)


func _configurar_hud_vida() -> void:
	# O HUD de vida fica sempre visível mesmo com o painel antigo oculto.
	_vidas.reparent($Interface)
	_vidas.custom_minimum_size = Vector2(220, 78)
	_vidas.set_anchors_preset(Control.PRESET_TOP_LEFT)
	# Posiciona as vidas ao lado da bússola, sem cobri-la.
	_vidas.offset_left = 140
	_vidas.offset_top = 14
	_vidas.offset_right = 360
	_vidas.offset_bottom = 92
	_vidas.z_index = 20
	_vidas.queue_redraw()


func _ao_receber_dano() -> void:
	if not _ativo or _invulnerabilidade > 0.0:
		return
	Game.vidas = maxi(0, Game.vidas - 1)
	_invulnerabilidade = 1.25
	_vidas.queue_redraw()
	if _mapa.personagem:
		_mapa.personagem.modulate = Color(1.0, 0.35, 0.35, 1.0)
		var tween := create_tween()
		tween.tween_property(_mapa.personagem, "modulate", Color.WHITE, 0.45)
	if Game.vidas <= 0:
		_ativo = false
		_definir_botoes(false)
		_msg("Os guardas derrotaram você! Fim de jogo.")
		await get_tree().create_timer(0.8).timeout
		Game.venceu = false
		Game.ir_para("res://fim.tscn")
	else:
		_msg("Você foi atingido! Restam %d vidas. Afaste-se ou ataque com X." % Game.vidas)


func _desenhar_bussola() -> void:
	var c := _bussola.size * 0.5

	_bussola.draw_circle(c + Vector2(0, 3), 49.0, Color(0.0, 0.0, 0.0, 0.30))
	_bussola.draw_circle(c, 46.0, Color(0.035, 0.10, 0.14, 0.88))
	_bussola.draw_arc(c, 43.0, 0.0, TAU, 64, Color("e8d3a0"), 2.0, true)

	_bussola.draw_string(ThemeDB.fallback_font, c + Vector2(-5, -29), "N", HORIZONTAL_ALIGNMENT_CENTER, -1, 14, Color("f3d36b"))
	_bussola.draw_string(ThemeDB.fallback_font, c + Vector2(-5, 39), "S", HORIZONTAL_ALIGNMENT_CENTER, -1, 12, Color("e8d3a0"))
	_bussola.draw_string(ThemeDB.fallback_font, c + Vector2(-34, 5), "O", HORIZONTAL_ALIGNMENT_CENTER, -1, 12, Color("e8d3a0"))
	_bussola.draw_string(ThemeDB.fallback_font, c + Vector2(24, 5), "L", HORIZONTAL_ALIGNMENT_CENTER, -1, 12, Color("e8d3a0"))

	_bussola.draw_colored_polygon(PackedVector2Array([
		c + Vector2(0, -32),
		c + Vector2(-10, 5),
		c,
		c + Vector2(10, 5)
	]), Color("c83c35"))

	_bussola.draw_colored_polygon(PackedVector2Array([
		c,
		c + Vector2(-10, 5),
		c + Vector2(0, 32),
		c + Vector2(10, 5)
	]), Color("eee4cf"))

	_bussola.draw_circle(c, 4.0, Color("e8c45c"))


func _desenhar_vidas() -> void:
	_vidas.draw_string(ThemeDB.fallback_font, Vector2(4, 13), "VIDA", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("fff0c9"))
	for i in _vida_maxima:
		_desenhar_coracao(_vidas, Vector2(16 + i * 36, 31), i < Game.vidas, Color("e8505b"))
	if _montado_pato and _mapa.pato_visivel:
		_vidas.draw_string(ThemeDB.fallback_font, Vector2(4, 67), "PATO", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("ffe88a"))
		for i in 5:
			_desenhar_coracao(_vidas, Vector2(76 + i * 28, 61), i < _vida_pato, Color("f2c94c"), 5.0)


func _desenhar_coracao(alvo: Control, c: Vector2, ativo: bool, cor_ativa: Color, escala: float = 1.0) -> void:
	var cor := cor_ativa if ativo else Color(1, 1, 1, 0.18)
	alvo.draw_circle(c + Vector2(-4.5, -2) * escala, 5.5 * escala, cor)
	alvo.draw_circle(c + Vector2(4.5, -2) * escala, 5.5 * escala, cor)
	alvo.draw_colored_polygon(PackedVector2Array([
		c + Vector2(-10, -1) * escala,
		c + Vector2(10, -1) * escala,
		c + Vector2(0, 11) * escala
	]), cor)


func _ao_pato_receber_dano() -> void:
	if not _ativo or not _montado_pato or _invulnerabilidade_pato > 0.0:
		return
	_vida_pato = maxi(0, _vida_pato - 1)
	_invulnerabilidade_pato = 0.8
	_vidas.queue_redraw()
	if _vida_pato <= 0:
		_montado_pato = false
		_mapa.perder_pato()
		_mapa.alternar_montaria(false)
		_mini_mapa.atualizar_pato(_mapa.jogador)
		_msg("O pato perdeu os 5 corações e foi derrotado! Você perdeu o bônus de força e velocidade.")
	else:
		_msg("O pato foi atingido! Restam %d corações." % _vida_pato)


func _ao_coletar_fragmento_mapa(coletados: int, total: int) -> void:
	if coletados >= total and _mapa.inimigos_restantes() == 0:
		_mini_mapa.revelar_tesouro()
		_msg("Mapa completo! O X do tesouro apareceu no mapa. Vá até ele e cave!")
	else:
		_msg("Você pegou um pedaço do mapa (%d/%d). Procure os fragmentos deixados pelos guardas." % [coletados, total])


# ---------- teclado ----------

func _unhandled_input(event: InputEvent) -> void:
	var k := event as InputEventKey

	if k == null or not k.pressed or k.echo:
		return

	if _overlay != null:
		if k.keycode in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER, KEY_ESCAPE]:
			_fechar_pato()
			get_viewport().set_input_as_handled()
		return

	if k.keycode == KEY_X:
		var resultado := _mapa.atacar_inimigo()
		_mini_mapa.definir_guardas(_mapa.posicoes_inimigos())
		if resultado == 1:
			var restantes := _mapa.inimigos_restantes()
			if restantes == 0:
				_msg("Todos os guardas foram derrotados! Eles deixaram fragmentos do mapa. Recolha todos para revelar o X.")
			else:
				_msg("Guarda derrotado! Ainda faltam %d para liberar o tesouro." % restantes)
		elif resultado == 0:
			_msg("Você acertou o guarda! Continue atacando com X.")
		else:
			_msg("Chegue mais perto de um inimigo para atacar.")
		get_viewport().set_input_as_handled()
		return

	if k.keycode == KEY_E:
		_interagir_pato()
		get_viewport().set_input_as_handled()
		return

	if k.keycode in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER]:
		_cavar()
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	_invulnerabilidade = maxf(0.0, _invulnerabilidade - delta)
	_invulnerabilidade_pato = maxf(0.0, _invulnerabilidade_pato - delta)
	if not _ativo or _overlay != null:
		return

	var direcao := Vector2.ZERO

	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		direcao.y -= 1.0

	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		direcao.y += 1.0

	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		direcao.x -= 1.0

	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		direcao.x += 1.0

	if not _cardeais:
		if Input.is_key_pressed(KEY_Q):
			direcao += Vector2(-1, -1)
		if Input.is_key_pressed(KEY_F):
			direcao += Vector2(1, -1)
		if Input.is_key_pressed(KEY_Z):
			direcao += Vector2(-1, 1)
		if Input.is_key_pressed(KEY_C):
			direcao += Vector2(1, 1)
	elif absf(direcao.x) > 0.0 and absf(direcao.y) > 0.0:
		if absf(direcao.x) > absf(direcao.y):
			direcao.y = 0.0
		else:
			direcao.x = 0.0

	if direcao.length_squared() > 0.0:
		_mapa.mover_livre(direcao, delta)

	var perto_agora := _mapa.perto_do_pato()

	if perto_agora != _pato_perto:
		_pato_perto = perto_agora

		if perto_agora:
			_msg("Pato encontrado! Pressione E para subir nele.")
		elif _lbl_msg.text.begins_with("Pato encontrado!"):
			_msg("")

	if _montado_pato:
		_mini_mapa.atualizar_pato(_mapa.jogador)
	_mini_mapa.definir_guardas(_mapa.posicoes_inimigos())


func _ao_mudou_celula(nova: Vector2i) -> void:
	var anterior := _pos
	_pos = nova

	_passos_dados += maxi(absi(nova.x - anterior.x), absi(nova.y - anterior.y))

	_lbl_coord.text = "Sua posição: X %d | Y %d — explore a ilha e encontre o ponto do baú." % [
		_pos.x - Mapa.CENTRO.x,
		Mapa.CENTRO.y - _pos.y
	]

	_atualizar_pistas()
	_mini_mapa.atualizar_pato(_mapa.jogador)
	_mini_mapa.atualizar_jogador(_mapa.jogador)


# ---------- lógica do jogo ----------

func _gerar_pistas() -> void:
	var dirs: Array[int] = []

	for k in 8:
		if _dir_ok(k):
			dirs.append(k)

	var total: int = _cfg["pistas"]

	while true:
		var pos := Mapa.CENTRO
		var lista: Array = []
		var ok := true

		for i in total:
			var d: int = dirs.pick_random()

			while i > 0 and d == lista[i - 1]["dir"]:
				d = dirs.pick_random()

			var n: int = [1, 1, 2, 2, 3].pick_random()
			var sub := pos

			for s in n:
				sub += Game.VETORES[d]

				if not _mapa.terra(sub):
					ok = false
					break

			if not ok:
				break

			pos = sub
			lista.append({"dir": d, "passos": n})

		if ok and pos != Mapa.CENTRO:
			_pistas = lista
			_tesouro = pos
			break


func _texto_dica() -> String:
	var d := _tesouro - Mapa.CENTRO
	var ang := atan2(float(d.x), float(-d.y))
	var mult := 2 if _cardeais else 1
	var k := int(round(ang / (PI / 4.0 * mult)))
	var idx := ((k * mult) % 8 + 8) % 8
	var minimo := absi(d.x) + absi(d.y) if _cardeais else maxi(absi(d.x), absi(d.y))

	return "o tesouro fica pro lado %s do ponto de partida, a pelo menos %d passos de lá." % [
		Game.NOMES[idx],
		minimo
	]


func _nova_rodada() -> void:
	_gerar_pistas()

	_mapa.set_tesouro(_tesouro)
	_mini_mapa.definir_tesouro(_tesouro)

	_tentativas = 0
	_mapa.buracos.clear()
	_mapa.bau_visivel = false
	_mapa.queue_redraw()

	var terras: Array[Vector2i] = []

	for y in Mapa.GRADE:
		for x in Mapa.GRADE:
			var cel := Vector2i(x, y)

			if _mapa.terra(cel) and cel != Mapa.CENTRO and cel != _tesouro:
				terras.append(cel)

	_pato_cel = terras.pick_random()
	_pato_achado = false
	_vida_pato = 5
	_invulnerabilidade_pato = 0.0
	_bonus_vida_pato_aplicado = false
	_montado_pato = false
	_montar_apos_dica = false
	_pato_perto = false

	_mapa.definir_pato(_pato_cel)
	_mapa.alternar_montaria(false)
	_mini_mapa.definir_pato(_pato_cel)

	_dica_pato = _texto_dica()
	_lbl_dica.text = ""
	_coord_x.value = 0
	_coord_y.value = 0
	_lbl_coord.text = "Derrote os guardas e recolha os fragmentos do mapa para revelar o X."

	for i in 8:
		_lbl_pistas[i].visible = i < _pistas.size()

	_reiniciar_percurso()
	_mapa.configurar_inimigos()
	_mini_mapa.definir_guardas(_mapa.posicoes_inimigos())
	_atualizar_hud()
	_msg("Derrote os guardas: cada um deixa um fragmento de mapa. Recolha todos para revelar o X do tesouro!")

	_ativo = true
	_definir_botoes(true)


func _reiniciar_percurso() -> void:
	_pos = Mapa.CENTRO
	_passos_dados = 0
	_montado_pato = false

	_mapa.alternar_montaria(false)
	_mapa.resetar()

	_mini_mapa.atualizar_pato(_pato_cel)
	_atualizar_pistas()


func _ao_reiniciar() -> void:
	if not _ativo:
		return

	_reiniciar_percurso()
	_msg("Percurso reiniciado.")


func _andar(d: int) -> void:
	if not _ativo or not _dir_ok(d):
		return

	var nova: Vector2i = _pos + Game.VETORES[d]

	if not _mapa.terra(nova):
		_msg("Opa, aí é água! O pirata não sabe nadar.")
		return

	_pos = nova
	_passos_dados += 1

	_lbl_coord.text = "Sua posição: X %d | Y %d — encontre o ponto do baú." % [
		_pos.x - Mapa.CENTRO.x,
		Mapa.CENTRO.y - _pos.y
	]

	_mapa.mover_para(nova)
	_atualizar_pistas()
	_msg("")
	_mini_mapa.atualizar_pato(_mapa.jogador)


func _cavar() -> void:
	if not _ativo:
		return

	# Atualiza a posição com a célula real do mapa.
	var posicao_atual: Vector2i = _mapa.jogador

	# Os guardas protegem o mapa. Cada um deixa um fragmento; recolha todos para revelar o X.
	if _mapa.inimigos_restantes() > 0:
		_msg("O mapa está protegido! Derrote os %d guardas usando X." % _mapa.inimigos_restantes())
		return
	if not _mapa.tesouro_revelado:
		_msg("Você derrotou os guardas! Recolha todos os fragmentos de mapa que eles deixaram.")
		return

	# Só encontra o tesouro se estiver exatamente sobre o X revelado.
	if posicao_atual != _tesouro:
		Game.vidas = maxi(0, Game.vidas - 1)
		_tentativas += 1
		_atualizar_hud()

		if Game.vidas <= 0:
			_ativo = false
			_definir_botoes(false)
			Game.venceu = false
			Game.ir_para("res://fim.tscn")
		else:
			_msg("Não há tesouro aqui! Você perdeu uma vida. Recolha os fragmentos e procure o X.")
		return

	# Tesouro encontrado.
	_ativo = false
	_definir_botoes(false)

	var ganho := 100 if _tentativas == 0 else 50
	Game.pontos += ganho

	_mapa.bau_visivel = true
	_mapa.queue_redraw()

	_atualizar_hud()
	_msg("Achou o tesouro! +%d pontos" % ganho)

	await get_tree().create_timer(1.8).timeout

	if Game.rodada >= Game.RODADAS_POR_FASE:
		if Game.fase >= Game.FASES.size():
			Game.venceu = true
			Game.ir_para("res://fim.tscn")
		else:
			Game.fase += 1
			Game.rodada = 1
			Game.ir_para("res://fase.tscn")
	else:
		Game.rodada += 1
		_nova_rodada()


# ---------- pato montável ----------

func _aplicar_bonus_vida_pato() -> void:
	if _bonus_vida_pato_aplicado:
		return
	_bonus_vida_pato_aplicado = true
	_vida_maxima = 5
	Game.vidas = mini(_vida_maxima, Game.vidas + 2)
	_vidas.queue_redraw()
	_msg("Você montou no pato! Ganhou 2 corações extras: %d/%d de vida. O pato também tem 5 corações!" % [Game.vidas, _vida_maxima])


func _interagir_pato() -> void:
	if not _ativo or _overlay != null:
		return

	if _montado_pato:
		_montado_pato = false
		_mapa.alternar_montaria(false)
		_pato_perto = false
		_mini_mapa.atualizar_pato(_pato_cel)
		_msg("Você desceu do pato. Pressione E perto dele para montar novamente.")
		return

	if not _mapa.perto_do_pato():
		_msg("Chegue mais perto do pato para montar nele.")
		return

	if not _pato_achado:
		_montar_apos_dica = true
		_achar_pato()
	else:
		_montado_pato = true
		_mapa.alternar_montaria(true)
		_aplicar_bonus_vida_pato()
		_msg("Montado no pato: +2 corações para você, mais velocidade e 3 de dano por golpe! O pato tem 5 corações.")


func _achar_pato() -> void:
	_pato_achado = true
	_ativo = false
	_definir_botoes(false)

	await get_tree().create_timer(0.25).timeout

	_overlay = Control.new()
	_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_overlay.gui_input.connect(_ao_overlay_input)
	add_child(_overlay)

	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.07, 0.12, 0.6)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.add_child(dim)

	var centro := CenterContainer.new()
	centro.set_anchors_preset(Control.PRESET_FULL_RECT)
	centro.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.add_child(centro)

	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	centro.add_child(h)

	var pato := Pato.new()
	pato.custom_minimum_size = Vector2(260, 320)
	pato.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(pato)

	var balao := PanelContainer.new()
	balao.mouse_filter = Control.MOUSE_FILTER_IGNORE
	balao.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	balao.add_theme_stylebox_override("panel", Game.caixa(Color("fff4d6"), 18, 18, 22))

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	balao.add_child(vb)

	var t1 := Game.rotulo("Quack! Um pato montável!", 28, Color("5a3a1c"))
	vb.add_child(t1)

	var t2 := Game.rotulo("Suba em mim para ficar mais rápido e forte! Dica: " + _dica_pato, 21, Color("2b1b0e"))
	t2.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	t2.custom_minimum_size = Vector2(340, 0)
	vb.add_child(t2)

	var t3 := Game.rotulo("Clique ou aperte espaço para montar e continuar", 15, Color("8a6a3a"))
	vb.add_child(t3)

	h.add_child(balao)

	balao.modulate.a = 0.0

	var tw := create_tween()
	tw.tween_property(pato, "entrada", 1.0, 0.55).from(0.0) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(balao, "modulate:a", 1.0, 0.25)


func _ao_overlay_input(ev: InputEvent) -> void:
	var mb := ev as InputEventMouseButton

	if mb != null and mb.pressed:
		_fechar_pato()


func _fechar_pato() -> void:
	if _overlay == null:
		return

	var o := _overlay
	_overlay = null

	_lbl_dica.text = "Dica do pato: " + _dica_pato

	var tw := create_tween()
	tw.tween_property(o, "modulate:a", 0.0, 0.2)
	tw.tween_callback(o.queue_free)

	if _montar_apos_dica:
		_montar_apos_dica = false
		_montado_pato = true
		_mapa.alternar_montaria(true)
		_mini_mapa.atualizar_pato(_mapa.jogador)
		_aplicar_bonus_vida_pato()
		_msg("Montado no pato: +2 corações para você, mais velocidade e 3 de dano por golpe! O pato tem 5 corações.")

	_ativo = true
	_definir_botoes(true)


# ---------- atualização da tela ----------

func _atualizar_hud() -> void:
	_lbl_rodada.text = "Fase %d  -  Tesouro %d/%d" % [
		Game.fase,
		Game.rodada,
		Game.RODADAS_POR_FASE
	]

	_lbl_pontos.text = "Pontos: %d" % Game.pontos
	_vidas.queue_redraw()


func _atualizar_pistas() -> void:
	var acumulado := 0

	for i in _pistas.size():
		var p: Dictionary = _pistas[i]
		var ini := acumulado
		acumulado += p["passos"]

		var palavra := "passo" if p["passos"] == 1 else "passos"
		var txt := "%dº  %d %s para o %s" % [
			i + 1,
			p["passos"],
			palavra,
			Game.NOMES[p["dir"]]
		]

		var lbl := _lbl_pistas[i]

		if _passos_dados >= acumulado:
			lbl.add_theme_color_override("font_color", Color("8a9a6a"))
			lbl.add_theme_stylebox_override("normal", Game.caixa(Color(0, 0, 0, 0), 6, 3, 8))
		elif _passos_dados >= ini:
			txt += "  (%d/%d)" % [_passos_dados - ini, p["passos"]]
			lbl.add_theme_color_override("font_color", Color("2b1b0e"))
			lbl.add_theme_stylebox_override("normal", Game.caixa(Color("e8b93c", 0.55), 6, 3, 8))
		else:
			lbl.add_theme_color_override("font_color", Color("5a3a1c"))
			lbl.add_theme_stylebox_override("normal", Game.caixa(Color(0, 0, 0, 0), 6, 3, 8))

		lbl.text = txt


func _definir_botoes(ativo: bool) -> void:
	for d in _botoes:
		_botoes[d].disabled = not (ativo and _dir_ok(d))

	_btn_cavar.disabled = not ativo
	_btn_reiniciar.disabled = not ativo


func _msg(t: String) -> void:
	_lbl_msg.text = t
