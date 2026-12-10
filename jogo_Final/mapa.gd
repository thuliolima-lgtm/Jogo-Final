
extends Control
class_name Mapa

## Mundo aberto 2D: a lógica continua usando coordenadas, mas o personagem
## anda livremente em pixels e a câmera acompanha sua exploração.

signal jogador_mudou(celula: Vector2i)
signal jogador_atingido
signal pato_atingido
signal fragmento_mapa_coletado(coletados: int, total: int)

const GRADE := 25
const CENTRO := Vector2i(12, 12)
const TAM_CELULA := 96.0
const VELOCIDADE := 245.0
const VELOCIDADE_PATO := 455.0
const RAIO_ILHA := 11.65

var fase := 1
var buracos: Array[Vector2i] = []
var bau_visivel := false
var jogador := CENTRO
var personagem: Marker2D
var posicao_mundo := Vector2((CENTRO.x + 0.5) * TAM_CELULA, (CENTRO.y + 0.5) * TAM_CELULA)
var camera_mundo := posicao_mundo
var tesouro := Vector2i(-1, -1)
var _ultima_celula := CENTRO
var _tempo := 0.0
var pato_posicao := Vector2(-1000, -1000)
var pato_visivel := false
var montado_no_pato := false
var _inimigos: Array[Dictionary] = []
var _tempo_ataque := 0.0
var _itens_mapa: Array[Vector2] = []
var fragmentos_mapa_coletados := 0
var total_fragmentos_mapa := 0
var tesouro_revelado := false

var _arvores := [
	Vector2i(3,3), Vector2i(7,3), Vector2i(19,3),
	Vector2i(22,7), Vector2i(3,18), Vector2i(7,22),
	Vector2i(18,21), Vector2i(22,17), Vector2i(5,10),
	Vector2i(17,6), Vector2i(10,20), Vector2i(14,4),
	Vector2i(20,13), Vector2i(4,14), Vector2i(15,16),
	Vector2i(9,8), Vector2i(18,9)
]

var _pedras := [
	Vector2i(10,5), Vector2i(15,18), Vector2i(4,14),
	Vector2i(20,12), Vector2i(8,16), Vector2i(17,4),
	Vector2i(5,6), Vector2i(19,18)
]


func _ready() -> void:
	custom_minimum_size = Vector2(660, 660)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	personagem = get_node_or_null("Mundo/Entidades/Personagem1") as Marker2D

	if personagem:
		personagem.scale = Vector2(1.45, 1.45)

	_atualizar_visibilidade_fases()
	_atualizar_personagem()
	_atualizar_nos_da_cena()


func _process(delta: float) -> void:
	_tempo += delta
	_tempo_ataque = maxf(0.0, _tempo_ataque - delta)
	_atualizar_inimigos(delta)
	_atualizar_itens_mapa()
	camera_mundo = camera_mundo.lerp(posicao_mundo, minf(1.0, delta * 7.0))
	_atualizar_personagem()
	_atualizar_nos_da_cena()
	queue_redraw()


func _atualizar_visibilidade_fases() -> void:
	# As camadas ficam organizadas no editor. A renderização original do mapa
	# continua no _draw() deste script para preservar exatamente o visual do jogo.
	var fase1 := get_node_or_null("Mundo/Fase1_IlhaDaCaveira") as Node2D
	var fase2 := get_node_or_null("Mundo/Fase2_IlhaDoVulcao") as Node2D
	if fase1:
		fase1.visible = fase == 1
	if fase2:
		fase2.visible = fase == 2


func _atualizar_nos_da_cena() -> void:
	# Marcadores reais no Scene Tree espelham as entidades que o mapa desenha.
	var entidades := get_node_or_null("Mundo/Entidades")
	if entidades == null:
		return

	var jogador_node := entidades.get_node_or_null("Personagem1") as Marker2D
	if jogador_node:
		jogador_node.position = _tela(posicao_mundo) + (Vector2(0, -22) if montado_no_pato else Vector2.ZERO)

	var pato_node := entidades.get_node_or_null("Montaria/Pato") as Marker2D
	if pato_node:
		pato_node.visible = pato_visivel
		pato_node.position = _tela(posicao_mundo if montado_no_pato else pato_posicao) if pato_visivel else Vector2.ZERO

	var grupo_inimigos := entidades.get_node_or_null("Inimigos")
	if grupo_inimigos:
		for i in 6:
			var marcador := grupo_inimigos.get_node_or_null("Guarda%02d" % (i + 1)) as Marker2D
			if marcador:
				marcador.visible = i < _inimigos.size() and bool(_inimigos[i]["vivo"])
				if marcador.visible:
					marcador.position = _tela(_inimigos[i]["pos"])

	var grupo_fragmentos := entidades.get_node_or_null("FragmentosMapa")
	if grupo_fragmentos:
		for i in 6:
			var marcador := grupo_fragmentos.get_node_or_null("Fragmento%02d" % (i + 1)) as Marker2D
			if marcador:
				marcador.visible = i < _itens_mapa.size()
				if marcador.visible:
					marcador.position = _tela(_itens_mapa[i])

	for fase_nome in ["Fase1_IlhaDaCaveira", "Fase2_IlhaDoVulcao"]:
		var fase_node := get_node_or_null("Mundo/" + fase_nome)
		if fase_node:
			var tesouro_node := fase_node.get_node_or_null("Tesouro/MarcadorTesouro") as Marker2D
			if tesouro_node:
				tesouro_node.visible = tesouro_revelado and fase_node.visible
				if tesouro_node.visible:
					tesouro_node.position = _tela(_centro_celula(tesouro))


func configurar_inimigos() -> void:
	_inimigos.clear()
	_itens_mapa.clear()
	fragmentos_mapa_coletados = 0
	total_fragmentos_mapa = 0
	tesouro_revelado = false
	if tesouro == Vector2i(-1, -1):
		return

	# As duas ilhas têm guardas protegendo o baú. A segunda fase é mais difícil.
	var quantidade := 4 if fase == 1 else 6
	var vida_inimigo := 3 if fase == 1 else 4
	var raio := 175.0 if fase == 1 else 205.0
	var centro_tesouro := _centro_celula(tesouro)
	total_fragmentos_mapa = quantidade
	for i in quantidade:
		var angulo := TAU * float(i) / float(quantidade) - PI / 2.0
		var ponto := centro_tesouro + Vector2(cos(angulo), sin(angulo)) * raio
		var centro_ilha := Vector2(12.5, 12.5) * TAM_CELULA
		var limite := RAIO_ILHA * TAM_CELULA - 65.0
		var vetor := ponto - centro_ilha
		if vetor.length() > limite:
			ponto = centro_ilha + vetor.normalized() * limite
		_inimigos.append({
			"pos": ponto, "base": ponto, "vida": vida_inimigo, "vivo": true,
			"anim": randf() * TAU, "ferido": 0.0, "ataque": randf() * 0.45
		})
	queue_redraw()


func _atualizar_itens_mapa() -> void:
	if _itens_mapa.is_empty():
		return
	for i in range(_itens_mapa.size() - 1, -1, -1):
		if posicao_mundo.distance_to(_itens_mapa[i]) <= 58.0:
			_itens_mapa.remove_at(i)
			fragmentos_mapa_coletados += 1
			fragmento_mapa_coletado.emit(fragmentos_mapa_coletados, total_fragmentos_mapa)
			if fragmentos_mapa_coletados >= total_fragmentos_mapa and inimigos_restantes() == 0:
				tesouro_revelado = true
		queue_redraw()


func _atualizar_inimigos(delta: float) -> void:
	if _inimigos.is_empty():
		return
	var centro_tesouro := _centro_celula(tesouro)
	for i in _inimigos.size():
		if not _inimigos[i]["vivo"]:
			continue
		_inimigos[i]["anim"] = float(_inimigos[i]["anim"]) + delta * 7.0
		_inimigos[i]["ferido"] = maxf(0.0, float(_inimigos[i]["ferido"]) - delta)
		_inimigos[i]["ataque"] = maxf(0.0, float(_inimigos[i]["ataque"]) - delta)
		var p: Vector2 = _inimigos[i]["pos"]
		var base: Vector2 = _inimigos[i]["base"]
		var distancia_jogador := p.distance_to(posicao_mundo)
		var distancia_base := p.distance_to(base)
		var alcance_perseguicao := 650.0 if fase == 1 else 760.0
		var velocidade_guarda := 92.0 if fase == 1 else 128.0
		if distancia_jogador < alcance_perseguicao and p.distance_to(centro_tesouro) < 520.0:
			if distancia_jogador > 54.0:
				p = p.move_toward(posicao_mundo, velocidade_guarda * delta)
			elif float(_inimigos[i]["ataque"]) <= 0.0:
				_inimigos[i]["ataque"] = 1.15 if fase == 1 else 0.85
				if montado_no_pato and pato_visivel:
					pato_atingido.emit()
				else:
					jogador_atingido.emit()
		elif distancia_base > 5.0:
			p = p.move_toward(base, 72.0 * delta)
		_inimigos[i]["pos"] = p


func atacar_inimigo() -> int:
	if _tempo_ataque > 0.0:
		return -1
	var escolhido := -1
	var menor := 155.0
	for i in _inimigos.size():
		if not _inimigos[i]["vivo"]:
			continue
		var p: Vector2 = _inimigos[i]["pos"]
		var d := p.distance_to(posicao_mundo)
		if d < menor:
			menor = d
			escolhido = i
	if escolhido == -1:
		return -1

	var dano := 3 if montado_no_pato and pato_visivel else 1
	_inimigos[escolhido]["vida"] = int(_inimigos[escolhido]["vida"]) - dano
	_inimigos[escolhido]["ferido"] = 0.28
	_tempo_ataque = 0.32
	if personagem and personagem.has_method("animar_ataque"):
		var dx: float = float(_inimigos[escolhido]["pos"].x - posicao_mundo.x)
		personagem.animar_ataque(signf(dx) if not is_zero_approx(dx) else 1.0)
	if int(_inimigos[escolhido]["vida"]) <= 0:
		_inimigos[escolhido]["vivo"] = false
		# Cada guarda derrotado deixa cair um fragmento do mapa do tesouro.
		_itens_mapa.append(_inimigos[escolhido]["pos"])
		queue_redraw()
		return 1
	queue_redraw()
	return 0


func inimigos_restantes() -> int:
	var total := 0
	for inimigo in _inimigos:
		if inimigo["vivo"]:
			total += 1
	return total


func posicoes_inimigos() -> Array[Vector2i]:
	var resultado: Array[Vector2i] = []
	for inimigo in _inimigos:
		if inimigo["vivo"]:
			var p: Vector2 = inimigo["pos"]
			resultado.append(Vector2i(
				clampi(floori(p.x / TAM_CELULA), 0, GRADE - 1),
				clampi(floori(p.y / TAM_CELULA), 0, GRADE - 1)
			))
	return resultado


func terra(c: Vector2i) -> bool:
	if c.x < 0 or c.y < 0 or c.x >= GRADE or c.y >= GRADE:
		return false

	var centro := Vector2(12.5, 12.5)

	return Vector2(c).distance_to(centro) <= RAIO_ILHA


func definir_pato(c: Vector2i) -> void:
	pato_posicao = _centro_celula(c)
	pato_visivel = true
	montado_no_pato = false
	_atualizar_personagem()
	queue_redraw()


func perder_pato() -> void:
	pato_visivel = false
	montado_no_pato = false
	pato_posicao = Vector2(-1000, -1000)
	queue_redraw()


func perto_do_pato() -> bool:
	if not pato_visivel or montado_no_pato:
		return false

	return posicao_mundo.distance_to(pato_posicao) <= 105.0


func distancia_pato() -> float:
	return posicao_mundo.distance_to(pato_posicao)


func alternar_montaria(montar: bool) -> void:
	montado_no_pato = montar
	_atualizar_personagem()
	queue_redraw()


func resetar() -> void:
	jogador = CENTRO
	_ultima_celula = CENTRO
	posicao_mundo = _centro_celula(CENTRO)
	camera_mundo = posicao_mundo
	bau_visivel = false
	_atualizar_personagem()
	queue_redraw()


func set_tesouro(c: Vector2i) -> void:
	tesouro = c
	queue_redraw()


func mover_para(c: Vector2i) -> void:
	if not terra(c):
		return

	var anterior := jogador

	jogador = c
	_ultima_celula = c
	posicao_mundo = _centro_celula(c)

	if personagem and personagem.has_method("animar_movimento"):
		personagem.animar_movimento(
			float(c.x - anterior.x)
			if c.x != anterior.x
			else float(anterior.y - c.y)
		)

	_atualizar_personagem()
	queue_redraw()


func mover_livre(direcao: Vector2, delta: float) -> void:
	if direcao.length_squared() < 0.01:
		return

	var velocidade_atual := VELOCIDADE_PATO if montado_no_pato else VELOCIDADE
	var movimento := direcao.normalized() * velocidade_atual * delta
	var tentativa := posicao_mundo + movimento

	var centro := Vector2(12.5, 12.5) * TAM_CELULA
	var limite := RAIO_ILHA * TAM_CELULA - 22.0
	var deslocamento := tentativa - centro

	if deslocamento.length() > limite:
		tentativa = centro + deslocamento.normalized() * limite

	var celula_tentativa := Vector2i(
		floori(tentativa.x / TAM_CELULA),
		floori(tentativa.y / TAM_CELULA)
	)

	if not terra(celula_tentativa):
		return

	posicao_mundo = tentativa

	if personagem and personagem.has_method("animar_movimento"):
		if absf(direcao.x) > 0.05:
			personagem.set("direcao", signf(direcao.x))

		personagem.set("passo", 1.0)

	var nova := _celula_atual()

	if nova != _ultima_celula and terra(nova):
		jogador = nova
		_ultima_celula = nova
		jogador_mudou.emit(nova)

	queue_redraw()


func _centro_celula(c: Vector2i) -> Vector2:
	return (Vector2(c) + Vector2(0.5, 0.5)) * TAM_CELULA


func _celula_atual() -> Vector2i:
	return Vector2i(
		floori(posicao_mundo.x / TAM_CELULA),
		floori(posicao_mundo.y / TAM_CELULA)
	)


func _tela(p: Vector2) -> Vector2:
	return p - camera_mundo + size * 0.5


func _atualizar_personagem() -> void:
	if personagem == null:
		return

	personagem.position = _tela(posicao_mundo) + (
		Vector2(0, -22) if montado_no_pato else Vector2.ZERO
	)

	personagem.queue_redraw()


func _poligono_ilha(
	raio: float,
	irregularidade: float,
	centro: Vector2
) -> PackedVector2Array:

	var pontos := PackedVector2Array()

	for i in 96:
		var a := TAU * float(i) / 96.0

		var ondulacao := (
			1.0
			+ sin(a * 5.0 + 0.8) * irregularidade
			+ cos(a * 9.0) * irregularidade * 0.35
		)

		pontos.append(
			_tela(
				centro + Vector2(cos(a), sin(a)) * raio * ondulacao
			)
		)

	return pontos


# ============================================================
# DESENHO PRINCIPAL
# ============================================================

func _draw() -> void:

	# O mar muda de cor de acordo com a ilha.
	var mar := Color("17617b") if fase == 1 else Color("352f42")

	draw_rect(Rect2(Vector2.ZERO, size), mar, true)

	# Ondas do oceano.
	for i in 18:
		for j in 4:
			var p := Vector2(
				float(i) * 115.0 + float(j % 2) * 48.0,
				fposmod(
					float(i * 53 + j * 91) + _tempo * 9.0,
					size.y + 30.0
				)
			)

			var cor_onda := (
				Color(0.65, 0.88, 0.92, 0.20)
				if fase == 1
				else Color(0.95, 0.48, 0.20, 0.18)
			)

			draw_arc(p, 13.0, 0.15, 2.8, 12, cor_onda, 2.0)

	var centro_mundo := Vector2(12.5, 12.5) * TAM_CELULA

	# Escolhe o desenho de acordo com a fase.
	if fase == 1:
		_desenhar_ilha_tropical(centro_mundo)
	else:
		_desenhar_ilha_vulcao(centro_mundo)

	# Pato que pode ser utilizado como montaria.
	if pato_visivel:
		var pato_tela := _tela(
			posicao_mundo if montado_no_pato else pato_posicao
		)

		_desenhar_pato(pato_tela, montado_no_pato)

	# Inimigos da Ilha do Vulcão.
	for inimigo in _inimigos:
		if inimigo["vivo"]:
			_desenhar_inimigo(
				_tela(inimigo["pos"]), int(inimigo["vida"]),
				float(inimigo["anim"]), float(inimigo["ferido"]),
				float(inimigo["ataque"])
			)

	if _tempo_ataque > 0.0:
		var lado := 1.0
		if personagem != null and float(personagem.get("direcao")) < 0.0:
			lado = -1.0
		var origem := _tela(posicao_mundo) + Vector2(18.0 * lado, -8.0)
		draw_line(origem, origem + Vector2(52.0 * lado, -18.0), Color("#fff2c2"), 7.0, true)

	# Fragmentos de mapa deixados pelos guardas derrotados.
	for item_mapa in _itens_mapa:
		var item_tela := _tela(item_mapa)
		draw_circle(item_tela + Vector2(0, 3), 13.0, Color(0, 0, 0, 0.25))
		draw_circle(item_tela, 11.0, Color("#f1d58a"))
		draw_rect(Rect2(item_tela + Vector2(-6, -7), Vector2(12, 14)), Color("#fff0c2"), true)
		draw_line(item_tela + Vector2(-3, -3), item_tela + Vector2(3, -3), Color("#8b4b2a"), 1.5)
		draw_line(item_tela + Vector2(-3, 1), item_tela + Vector2(3, 1), Color("#8b4b2a"), 1.5)
		draw_line(item_tela + Vector2(-3, 5), item_tela + Vector2(2, 5), Color("#8b4b2a"), 1.5)

	# O X do tesouro só aparece depois de recolher todos os fragmentos.
	if tesouro_revelado and tesouro != Vector2i(-1, -1) and terra(tesouro):
		var alvo := _tela(_centro_celula(tesouro))

		draw_circle(
			alvo + Vector2(0, 2),
			19.0,
			Color(0.0, 0.0, 0.0, 0.25)
		)

		draw_circle(alvo, 16.0, Color("#f3d7a0"))

		draw_line(
			alvo + Vector2(-12, -12),
			alvo + Vector2(12, 12),
			Color("#4a241b"),
			10.0,
			true
		)

		draw_line(
			alvo + Vector2(12, -12),
			alvo + Vector2(-12, 12),
			Color("#4a241b"),
			10.0,
			true
		)

		draw_line(
			alvo + Vector2(-12, -12),
			alvo + Vector2(12, 12),
			Color("#e31b23"),
			6.0,
			true
		)

		draw_line(
			alvo + Vector2(12, -12),
			alvo + Vector2(-12, 12),
			Color("#e31b23"),
			6.0,
			true
		)

	# Coordenadas nas bordas do mapa.
	var fonte := ThemeDB.fallback_font

	for i in range(0, GRADE, 4):
		var px := _tela(
			Vector2((i + 0.5) * TAM_CELULA, 1.2 * TAM_CELULA)
		)

		if px.x > 20 and px.x < size.x - 20:
			draw_string(
				fonte,
				px,
				str(i - CENTRO.x),
				HORIZONTAL_ALIGNMENT_CENTER,
				42.0,
				13,
				Color("fff0c9", 0.8)
			)

	# Buracos feitos pelo jogador.
	for buraco in buracos:
		var p := _tela(_centro_celula(buraco))

		draw_circle(p, 13.0, Color("4a2c1b"))
		draw_arc(p, 13.0, 0.0, TAU, 20, Color("d1a36b"), 3.0)

	# Baú do tesouro.
	if bau_visivel:
		var p := _tela(_centro_celula(jogador))

		draw_rect(
			Rect2(p + Vector2(-19, -11), Vector2(38, 25)),
			Color("965222"),
			true,
			5.0
		)

		draw_rect(
			Rect2(p + Vector2(-19, -11), Vector2(38, 10)),
			Color("e8b744"),
			true,
			4.0
		)

		draw_circle(p, 35.0, Color("ffe36b", 0.25))


func _desenhar_inimigo(p: Vector2, vida: int, anim: float, ferido: float, atacando: float) -> void:
	var balanço := sin(anim) * 3.0
	var salto := absf(sin(anim * 1.7)) * 2.0
	var cor_corpo := Color("#29252a").lerp(Color("#ff8a45"), 0.75 if ferido > 0.0 else 0.0)
	draw_circle(p + Vector2(0, 14), 19, Color(0.0, 0.0, 0.0, 0.3))
	draw_colored_polygon(PackedVector2Array([
		p + Vector2(-14, 12 + salto), p + Vector2(-16, -8 + balanço),
		p + Vector2(-8, -23 + salto), p + Vector2(9, -23 - salto),
		p + Vector2(16, -7 - balanço), p + Vector2(12, 13 + salto)
	]), cor_corpo)
	draw_colored_polygon(PackedVector2Array([
		p + Vector2(-12, -17), p + Vector2(-20, -29), p + Vector2(-6, -23)
	]), Color("#5b3730"))
	draw_colored_polygon(PackedVector2Array([
		p + Vector2(7, -23), p + Vector2(19, -31), p + Vector2(13, -14)
	]), Color("#5b3730"))
	draw_circle(p + Vector2(-5, -10 + salto), 3.5, Color("#ff4b16"))
	draw_circle(p + Vector2(6, -10 + salto), 3.5, Color("#ff4b16"))
	draw_circle(p + Vector2(-5, -10 + salto), 1.2, Color("#fff0a0"))
	draw_circle(p + Vector2(6, -10 + salto), 1.2, Color("#fff0a0"))
	var avancar := 8.0 if atacando > 0.0 else 0.0
	draw_line(p + Vector2(-10, 1), p + Vector2(-22, 12 + balanço), Color("#51413c"), 6.0)
	draw_line(p + Vector2(10, 1), p + Vector2(22 + avancar, 12 - balanço), Color("#51413c"), 6.0)
	draw_rect(Rect2(p + Vector2(-15, -37), Vector2(30, 5)), Color("#311b1b"), true)
	draw_rect(Rect2(p + Vector2(-15, -37), Vector2(30.0 * float(vida) / (3.0 if fase == 1 else 4.0), 5)), Color("#f04b25"), true)


func _desenhar_ilha_tropical(centro: Vector2) -> void:

	# Praia e vegetação.
	draw_colored_polygon(
		_poligono_ilha(RAIO_ILHA * TAM_CELULA, 0.045, centro),
		Color("d8bd7c")
	)

	draw_colored_polygon(
		_poligono_ilha(RAIO_ILHA * TAM_CELULA - 43.0, 0.038, centro),
		Color("6d9c50")
	)

	draw_colored_polygon(
		_poligono_ilha(RAIO_ILHA * TAM_CELULA - 75.0, 0.025, centro),
		Color("78a957")
	)

	# Trilhas sinuosas.
	for trecho in 3:
		var anterior := Vector2.ZERO

		for i in 45:
			var t := float(i) / 44.0

			var p_mundo := Vector2(
				(2.0 + t * 20.0) * TAM_CELULA,
				(7.0 + trecho * 5.2 + sin(t * 8.0 + trecho) * 1.35) * TAM_CELULA
			)

			var p := _tela(p_mundo)

			if i > 0:
				draw_line(anterior, p, Color("b58a55"), 25.0, true)
				draw_line(anterior, p, Color("d5b77e"), 16.0, true)

			anterior = p

	# Árvores tropicais.
	for a in _arvores:
		var p := _tela(_centro_celula(a))

		draw_ellipse_sombra(p + Vector2(5, 15), 23.0, 9.0)

		draw_line(
			p + Vector2(0, 12),
			p + Vector2(3, -13),
			Color("79502d"),
			10.0
		)

		draw_circle(p + Vector2(-14, -16), 22.0, Color("286b43"))
		draw_circle(p + Vector2(12, -21), 25.0, Color("347b48"))
		draw_circle(p + Vector2(0, -34), 21.0, Color("43894d"))
		draw_circle(p + Vector2(-7, -30), 8.0, Color(0.62, 0.79, 0.39, 0.55))

	# Pedras comuns.
	for a in _pedras:
		var p := _tela(_centro_celula(a))

		draw_colored_polygon(
			PackedVector2Array([
				p + Vector2(-18, 8),
				p + Vector2(-12, -9),
				p + Vector2(3, -17),
				p + Vector2(19, -5),
				p + Vector2(22, 9)
			]),
			Color("89938d")
		)

		draw_line(
			p + Vector2(-9, -5),
			p + Vector2(2, -13),
			Color("c2c9bd"),
			3.0
		)


# ============================================================
# FASE 2 - ILHA DO VULCÃO
# ============================================================

func _desenhar_ilha_vulcao(centro: Vector2) -> void:

	# Costa formada por cinzas e rochas.
	draw_colored_polygon(
		_poligono_ilha(RAIO_ILHA * TAM_CELULA, 0.055, centro),
		Color("665b55")
	)

	# Terreno principal de rocha vulcânica.
	draw_colored_polygon(
		_poligono_ilha(RAIO_ILHA * TAM_CELULA - 35.0, 0.045, centro),
		Color("302f35")
	)

	# Regiões de pedra escura.
	draw_colored_polygon(
		_poligono_ilha(RAIO_ILHA * TAM_CELULA - 90.0, 0.035, centro),
		Color("403b3a")
	)

	# Manchas de cinzas espalhadas pelo terreno.
	for i in 22:
		var x := float((i * 37) % 22 + 2) * TAM_CELULA
		var y := float((i * 53) % 22 + 2) * TAM_CELULA

		var p := _tela(Vector2(x, y))

		draw_circle(
			p,
			float(18 + (i % 4) * 8),
			Color(0.62, 0.53, 0.48, 0.13)
		)

	# Fendas de lava pelo terreno.
	_desenhar_rio_lava(
		Vector2(12.5, 9.0) * TAM_CELULA,
		Vector2(9.0, 12.0) * TAM_CELULA,
		Vector2(7.0, 16.0) * TAM_CELULA
	)

	_desenhar_rio_lava(
		Vector2(12.5, 9.0) * TAM_CELULA,
		Vector2(15.0, 12.0) * TAM_CELULA,
		Vector2(18.0, 17.0) * TAM_CELULA
	)

	_desenhar_rio_lava(
		Vector2(7.0, 14.0) * TAM_CELULA,
		Vector2(5.0, 16.0) * TAM_CELULA,
		Vector2(7.0, 19.0) * TAM_CELULA
	)

	# Vulcão principal no centro da ilha.
	_desenhar_vulcao(
		centro + Vector2(0, -105)
	)

	# Rochas espalhadas pela ilha.
	var rochas := [
		Vector2i(4, 5),
		Vector2i(7, 8),
		Vector2i(19, 5),
		Vector2i(21, 10),
		Vector2i(4, 17),
		Vector2i(8, 21),
		Vector2i(18, 20),
		Vector2i(21, 16),
		Vector2i(6, 12),
		Vector2i(17, 7),
		Vector2i(10, 20),
		Vector2i(15, 4),
		Vector2i(20, 13),
		Vector2i(3, 11)
	]

	for i in rochas.size():
		var p := _tela(_centro_celula(rochas[i]))

		_desenhar_rocha_volcanica(
			p,
			1.0 + float(i % 3) * 0.25
		)

	# Pequenas rachaduras no solo.
	for i in 10:
		var x := float((i * 43) % 20 + 2) * TAM_CELULA
		var y := float((i * 29) % 20 + 2) * TAM_CELULA

		var p := _tela(Vector2(x, y))

		draw_line(
			p + Vector2(-15, -5),
			p + Vector2(0, 5),
			Color("171719"),
			4.0
		)

		draw_line(
			p + Vector2(0, 5),
			p + Vector2(13, -9),
			Color("171719"),
			4.0
		)

	# Fumaça saindo do vulcão.
	var fumaca := _tela(
		centro + Vector2(0, -430)
	)

	for i in 5:
		var deslocamento := Vector2(
			sin(_tempo * 0.8 + float(i)) * 13.0,
			-float(i) * 17.0
		)

		draw_circle(
			fumaca + deslocamento,
			18.0 + float(i) * 3.0,
			Color(0.22, 0.20, 0.21, 0.28)
		)


# ============================================================
# VULCÃO
# ============================================================

func _desenhar_vulcao(centro: Vector2) -> void:

	var c := _tela(centro)

	# Sombra do vulcão.
	draw_ellipse_sombra(
		c + Vector2(0, 145),
		245.0,
		55.0
	)

	# Montanha principal.
	var montanha := PackedVector2Array([
		c + Vector2(-270, 145),
		c + Vector2(-220, 45),
		c + Vector2(-165, -70),
		c + Vector2(-110, -185),
		c + Vector2(-48, -280),
		c + Vector2(0, -320),
		c + Vector2(55, -275),
		c + Vector2(115, -170),
		c + Vector2(180, -40),
		c + Vector2(235, 75),
		c + Vector2(270, 145)
	])

	draw_colored_polygon(montanha, Color("211f24"))

	# Parte iluminada da montanha.
	draw_colored_polygon(
		PackedVector2Array([
			c + Vector2(-165, -70),
			c + Vector2(-110, -185),
			c + Vector2(-48, -280),
			c + Vector2(0, -320),
			c + Vector2(-12, -175),
			c + Vector2(-70, -55),
			c + Vector2(-110, 95)
		]),
		Color("49403e")
	)

	# Parte direita mais escura.
	draw_colored_polygon(
		PackedVector2Array([
			c + Vector2(0, -320),
			c + Vector2(55, -275),
			c + Vector2(115, -170),
			c + Vector2(180, -40),
			c + Vector2(235, 75),
			c + Vector2(270, 145),
			c + Vector2(80, 145),
			c + Vector2(25, -30)
		]),
		Color("302b2d")
	)

	# Cratera.
	draw_colored_polygon(
		_elipse_pontos(c + Vector2(0, -295), 78.0, 25.0),
		Color("171619")
	)

	# Lava dentro da cratera.
	draw_colored_polygon(
		_elipse_pontos(c + Vector2(0, -291), 47.0, 12.0),
		Color("e94b16")
	)

	draw_colored_polygon(
		_elipse_pontos(c + Vector2(0, -292), 25.0, 6.0),
		Color("ffb52e")
	)

	# Brilho da lava.
	draw_circle(
		c + Vector2(0, -292),
		62.0,
		Color(1.0, 0.25, 0.03, 0.10)
	)

	# Pequenos rios de lava descendo pela montanha.
	_desenhar_rio_lava(
		centro + Vector2(-10, -245),
		centro + Vector2(-90, -100),
		centro + Vector2(-190, 95)
	)

	_desenhar_rio_lava(
		centro + Vector2(20, -245),
		centro + Vector2(90, -100),
		centro + Vector2(185, 100)
	)


# ============================================================
# RIOS DE LAVA
# ============================================================

func _desenhar_rio_lava(
	inicio: Vector2,
	meio: Vector2,
	fim: Vector2
) -> void:

	var pontos := PackedVector2Array()

	# Curva suave entre os três pontos.
	for i in 31:
		var t := float(i) / 30.0
		var u := 1.0 - t

		var p := (
			inicio * u * u
			+ meio * 2.0 * u * t
			+ fim * t * t
		)

		pontos.append(_tela(p))

	# Borda escura da rachadura.
	draw_polyline(
		pontos,
		Color("171316"),
		23.0,
		true
	)

	# Lava laranja.
	draw_polyline(
		pontos,
		Color("e64a16"),
		13.0,
		true
	)

	# Centro amarelo brilhante.
	draw_polyline(
		pontos,
		Color("ffae32"),
		4.0,
		true
	)


# ============================================================
# ROCHAS VULCÂNICAS
# ============================================================

func _desenhar_rocha_volcanica(
	p: Vector2,
	escala: float
) -> void:

	var rocha := PackedVector2Array([
		p + Vector2(-22, 10) * escala,
		p + Vector2(-18, -12) * escala,
		p + Vector2(-5, -27) * escala,
		p + Vector2(12, -20) * escala,
		p + Vector2(24, 2) * escala,
		p + Vector2(19, 15) * escala
	])

	draw_colored_polygon(rocha, Color("211f21"))

	draw_colored_polygon(
		PackedVector2Array([
			p + Vector2(-18, -12) * escala,
			p + Vector2(-5, -27) * escala,
			p + Vector2(12, -20) * escala,
			p + Vector2(1, -5) * escala
		]),
		Color("625650")
	)

	draw_line(
		p + Vector2(-12, -7) * escala,
		p + Vector2(-3, -20) * escala,
		Color("89766b"),
		3.0 * escala
	)


# ============================================================
# FORMAS AUXILIARES
# ============================================================

func _elipse_pontos(
	centro: Vector2,
	rx: float,
	ry: float
) -> PackedVector2Array:

	var pontos := PackedVector2Array()

	for i in 48:
		var a := TAU * float(i) / 48.0

		pontos.append(
			centro + Vector2(
				cos(a) * rx,
				sin(a) * ry
			)
		)

	return pontos


# ============================================================
# PATO
# ============================================================

func _desenhar_pato(c: Vector2, com_montador: bool) -> void:

	var pulinho := sin(_tempo * 5.0) * 2.0
	var p := c + Vector2(0, pulinho)

	# Sombra, corpo, asa, cabeça e bico.
	draw_circle(
		p + Vector2(0, 13),
		25,
		Color(0.04, 0.08, 0.05, 0.20)
	)

	draw_circle(p + Vector2(0, 1), 22, Color("f2c83e"))
	draw_circle(p + Vector2(8, -20), 15, Color("ffe36a"))
	draw_circle(p + Vector2(-10, 2), 12, Color("e8b936"))

	draw_colored_polygon(
		PackedVector2Array([
			p + Vector2(19, -22),
			p + Vector2(35, -17),
			p + Vector2(19, -12)
		]),
		Color("ed8b25")
	)

	draw_circle(p + Vector2(13, -25), 2.5, Color("241b16"))
	draw_circle(p + Vector2(14, -26), 0.8, Color.WHITE)

	# Camiseta listrada preta e branca.
	draw_colored_polygon(
		PackedVector2Array([
			p + Vector2(-17, 2),
			p + Vector2(14, 2),
			p + Vector2(18, 17),
			p + Vector2(-15, 17)
		]),
		Color("f5f5f2")
	)

	draw_line(
		p + Vector2(-7, 4),
		p + Vector2(-6, 16),
		Color("171717"),
		5.0
	)

	draw_line(
		p + Vector2(5, 4),
		p + Vector2(7, 16),
		Color("171717"),
		5.0
	)

	draw_line(
		p + Vector2(-8, 21),
		p + Vector2(-11, 26),
		Color("e58a25"),
		4.0
	)

	draw_line(
		p + Vector2(8, 21),
		p + Vector2(11, 26),
		Color("e58a25"),
		4.0
	)

	if com_montador:
		draw_line(
			p + Vector2(-11, -2),
			p + Vector2(12, -2),
			Color("6b3e25"),
			4.0
		)


# ============================================================
# SOMBRA
# ============================================================

func draw_ellipse_sombra(
	centro: Vector2,
	rx: float,
	ry: float
) -> void:

	var pontos := PackedVector2Array()

	for i in 24:
		var a := TAU * float(i) / 24.0

		pontos.append(
			centro + Vector2(
				cos(a) * rx,
				sin(a) * ry
			)
		)

	draw_colored_polygon(
		pontos,
		Color(0.06, 0.12, 0.06, 0.22)
	)
