class_name DebugOverlay
extends CanvasLayer

## Overlay de diagnóstico (F3 ou `--debug`), fora da interface do jogador.
##
## Desenha, sobre a tela do jogo:
##   - limites do gramado (em XZ, projetados pela câmera);
##   - cada jogador: estado físico, alvo da IA, vaga de formação, distância da bola;
##   - vetor de velocidade da bola e do jogador controlado;
##   - relógio, estado da partida e janela de eventos.
##
## É de propósito feio e barato: um Control com _draw e a fonte de fallback.

var game: Node
var _canvas: Control


func _ready() -> void:
	layer = 9
	_canvas = Control.new()
	_canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_canvas)
	_canvas.draw.connect(_paint)


func _process(_delta: float) -> void:
	if not visible or game == null:
		return
	_canvas.queue_redraw()


func _paint() -> void:
	if game == null or game.cam == null or game.ball == null:
		return
	var cam: Camera3D = game.cam
	var font := ThemeDB.fallback_font

	# ---------------------------------------------------------- limites do campo
	var h: float = Cfg.field_half
	var hz: float = Cfg.field_half_z
	if hz > 0.01:
		var corners := [Vector3(-h, 0.02, -hz), Vector3(h, 0.02, -hz), Vector3(h, 0.02, hz), Vector3(-h, 0.02, hz)]
		var pts := PackedVector2Array()
		for c in corners:
			pts.append(cam.unproject_position(c))
		pts.append(pts[0])
		_canvas.draw_polyline(pts, Color(0.3, 1.0, 0.65, 0.5), 1.5)
		# linha do meio e círculo central
		var mid_a := cam.unproject_position(Vector3(0.0, 0.02, -hz))
		var mid_b := cam.unproject_position(Vector3(0.0, 0.02, hz))
		_canvas.draw_line(mid_a, mid_b, Color(0.3, 1.0, 0.65, 0.35), 1.0)

	# ---------------------------------------------------------------- jogadores
	for node in game.players:
		var p: Player = node
		if p == null:
			continue
		var feet := cam.unproject_position(p.global_position - Vector3(0.0, p.height() * 0.5, 0.0))
		var color := Color(0.45, 0.75, 1.0) if p.team == 0 else Color(1.0, 0.55, 0.5)
		if p == game.controlled:
			color = Color(1.0, 0.95, 0.35)
		if p.stance == Player.Stance.DOWN:
			color = Color(1.0, 0.3, 0.3)
		elif p.stance != Player.Stance.STEADY:
			color = Color(1.0, 0.7, 0.3)
		_canvas.draw_circle(feet, 7.0, Color(color.r, color.g, color.b, 0.22))
		_canvas.draw_arc(feet, 7.0, 0.0, TAU, 16, color, 1.6)

		# vaga de formação (linha tracejada de onde ele deveria estar)
		var home := cam.unproject_position(p.home_pos + Vector3(0.0, 0.02, 0.0))
		_canvas.draw_line(feet, home, Color(color.r, color.g, color.b, 0.28), 1.0)
		_canvas.draw_rect(Rect2(home - Vector2(2.0, 2.0), Vector2(4.0, 4.0)), color)

		# alvo da IA
		if p.brain != null:
			var t := cam.unproject_position(Vector3(p.brain.target.x, 0.05, p.brain.target.y))
			_canvas.draw_line(feet, t, Color(1.0, 0.85, 0.35, 0.55), 1.2)
			_canvas.draw_circle(t, 3.0, Color(1.0, 0.85, 0.35, 0.8))
			_canvas.draw_string(font, t + Vector2(5, -4), p.brain.intent, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(1.0, 0.9, 0.5, 0.9))

		# estado físico
		var label := "%s %.2f" % [p.stance_name(), Vector2(p.linear_velocity.x, p.linear_velocity.z).length()]
		_canvas.draw_string(font, feet + Vector2(9, 12), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, color)

		# vetor de movimento
		var planar := Vector3(p.linear_velocity.x, 0.0, p.linear_velocity.z)
		if planar.length() > 0.5:
			var tip := cam.unproject_position(p.global_position + planar * 0.18 + Vector3(0.0, 0.05, 0.0))
			_canvas.draw_line(feet, tip, color, 1.4)

	# -------------------------------------------------------------------- bola
	var ball: Ball = game.ball
	var bp := cam.unproject_position(ball.global_position)
	_canvas.draw_circle(bp, 5.0, Color(1.0, 1.0, 1.0, 0.85))
	var bv := Vector3(ball.linear_velocity.x, 0.0, ball.linear_velocity.z)
	if bv.length() > 0.5:
		_canvas.draw_line(bp, cam.unproject_position(ball.global_position + bv * 0.12), Color(1.0, 1.0, 1.0, 0.6), 1.6)

	# -------------------------------------------------------------- texto fixo
	var lines := [
		"FUTCRAZY DEBUG · F3 para sair",
		"modo %s · estado %s · relógio %.1fs" % [String(game._mode_label()), String(game.match_state), float(game.clock)],
		"campo %.1f x %.1f m · câmera %s size %.1f" % [
			Cfg.field_half * 2.0, Cfg.field_half_z * 2.0,
			"iso" if Cfg.is_two_dimensional() else "lateral", cam.size
		],
		"eventos: ativos %d · aviso %.1fs · próximo %.1fs" % [
			game.events.active.size(), float(game.events.warn_left), float(game.events.timer)
		],
		"vento %.1f · inclinação %.1f · quedas %d" % [game.wind.length(), float(game.slope), int(game.stats.get("falls", 0))],
	]
	var y := 70.0
	for line in lines:
		_canvas.draw_string(font, Vector2(18.0, y), line, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.85, 1.0, 0.9, 0.9))
		y += 15.0
