class_name BotBrain
extends RefCounted

## Cérebro do bot em dois papéis, agora ciente da profundidade do 5x5.
##
## As regras são poucas de propósito (fáceis de depurar e ajustar):
##   perseguição  só o jogador de linha mais perto da bola corre atrás dela,
##                aproximando-se por trás (lado do próprio gol) para empurrar
##                a bola para frente;
##   apoio        o segundo mais perto se oferece deslocado para o lado;
##   formação     os demais mantêm a posição tática, deslocada pela bola;
##   separação    todos se afastam de companheiros muito próximos (evita pilha);
##   goleiro      cobre a boca do gol nos dois eixos e corta a bola que chega.
##
## No arcade (Cfg.field_half_z == 0) o eixo Z é simplesmente ignorado, então o
## comportamento continua o 2.5D de antes.

## Quanto maior, mais afiado o bot. Indice = Settings.bot_difficulty().
## TRANQUILO erra mais e hesita; MALVADO fecha o angulo e arrisca mais carrinho.
const SKILL := [0.62, 1.0, 1.22]

const SEPARATION_RADIUS := 2.2
const SUPPORT_DISTANCE := 3.4

var role := "field"
## Posição base no plano XZ (z = 0 no arcade).
var slot := Vector2.ZERO

## Intenção atual: "gol", "perseguir", "apoiar" ou "formação".
## Só serve para depuração (o overlay desenha o alvo e o rótulo).
var intent := "formação"
var target := Vector2.ZERO

var _jitter := 0.0
var _jitter_t := 0.0
var _panic_t := 0.0


func _init(new_role := "field", new_slot := Vector2.ZERO) -> void:
	role = new_role
	slot = new_slot


func think(p: Player, ball: Ball, delta: float) -> void:
	p.input_move = 0.0
	p.input_move_z = 0.0
	p.want_jump = false
	p.want_kick = false
	p.want_tackle = false
	if ball == null or p.game == null:
		return
	if p.game.match_state != "play":
		return

	if role == "gk":
		_think_gk(p, ball, delta)
	else:
		_think_field(p, ball, delta)


# ------------------------------------------------------------------ goleiro

func _think_gk(p: Player, ball: Ball, delta: float) -> void:
	var h: float = Cfg.field_half
	var hz: float = Cfg.field_half_z
	var own_x := -h * p.goal_dir
	var ball_flat := _flat(ball.global_position)
	var inward := signf(ball_flat.x - own_x)
	if inward == 0.0:
		inward = p.goal_dir

	var skill: float = SKILL[Settings.bot_difficulty()]

	# fica perto da linha, mas sai um pouco na direção da bola
	var close := absf(ball_flat.x - own_x)
	var target_x := own_x + inward * clampf(close * 0.2, 0.4, 1.3)
	# cobre a boca do gol em Z: o chute pode vir de qualquer lado
	var target_z := 0.0
	if hz > 0.01:
		var reach_z := Cfg.goal_half_w * (1.05 if close < 4.0 else 0.85)
		target_z = clampf(ball_flat.y, -reach_z, reach_z)

	var drift := Vector2(
		(target_x - p.global_position.x) * 2.6 * skill,
		(target_z - p.global_position.z) * 2.2 * skill
	).limit_length(1.0)
	p.input_move = drift.x
	p.input_move_z = drift.y if hz > 0.01 else 0.0
	target = Vector2(target_x, target_z)
	intent = "gol"

	var d := _flat(ball.global_position - p.global_position).length()
	var reach: float = 1.65 * p.get_stat("kick_range") + p.body_radius()
	if d < reach:
		p.want_kick = true
	if ball.global_position.y > p.global_position.y + 0.9 and d < 3.0 and p.is_grounded():
		p.want_jump = true

	var to_goal := signf(own_x - ball_flat.x)
	var coming := absf(ball.linear_velocity.x) > 9.0 and signf(ball.linear_velocity.x) == to_goal
	if coming and d < 3.2 and p.is_grounded():
		p.face_dir = Vector3(signf(ball_flat.x - p.global_position.x), 0.0, 0.0)
		p.want_tackle = true


# ------------------------------------------------------------------- linha

func _think_field(p: Player, ball: Ball, delta: float) -> void:
	var h: float = Cfg.field_half
	var hz: float = Cfg.field_half_z
	var wide := hz > 0.01
	var ball_flat := _flat(ball.global_position)
	var me := _flat(p.global_position)

	_jitter_t -= delta
	if _jitter_t <= 0.0:
		_jitter_t = randf_range(0.6, 1.6)
		_jitter = randf_range(-1.0, 1.0)
	_panic_t = maxf(0.0, _panic_t - delta)

	var skill: float = SKILL[Settings.bot_difficulty()]
	var chaser := _rank(p, ball) == 0
	var support := _rank(p, ball) == 1
	var chase := chaser or (not wide and absf(ball_flat.x - me.x) < 2.4)

	var formation := Vector2(
		clampf(slot.x + ball_flat.x * (0.45 if wide else 0.5), -h + 1.4, h - 1.4),
		0.0
	)
	if wide:
		formation.y = clampf(slot.y * 0.75 + ball_flat.y * 0.25, -hz + 1.2, hz - 1.2)

	if chase:
		intent = "perseguir"
		# fica um pouco atrás da bola, do lado do próprio gol
		var stand_off := 0.55 + p.body_radius() * 0.45
		target = ball_flat - Vector2(p.goal_dir, 0.0) * stand_off
		if wide:
			# aproxima pela faixa lateral em que já está: menos cruzamento de linhas
			target.y = ball_flat.y + clampf((me.y - ball_flat.y) * 0.35, -1.4, 1.4)
	elif support:
		intent = "apoiar"
		var side := signf(slot.y)
		if side == 0.0:
			side = -p.goal_dir
		target = ball_flat + Vector2(-p.goal_dir * SUPPORT_DISTANCE, side * 2.4 if wide else 0.0)
	else:
		intent = "formação"
		target = formation

	target = target + _separation(p, target)
	target.x = clampf(target.x, -h + 1.2, h - 1.2)
	if wide:
		target.y = clampf(target.y, -hz + 1.0, hz - 1.0)
	else:
		target.y = 0.0

	var to_target := target - me
	var dist := to_target.length()
	var drift := Vector2.ZERO
	if dist > 0.001:
		var urgency := clampf(dist * (1.2 + 0.8 * skill), 0.0, 1.0)
		if dist < 0.4:
			urgency *= dist / 0.4
		drift = to_target / dist * urgency
	drift += Vector2.ZERO if wide else Vector2(_jitter * 0.12, 0.0)
	# às vezes o bot se atrapalha e trava por um instante (comédia + jogabilidade)
	if _panic_t > 0.0:
		drift *= 0.2

	p.input_move = drift.x
	p.input_move_z = drift.y if wide else 0.0

	var reach: float = 1.55 * p.get_stat("kick_range") + p.body_radius()
	if dist < reach * 0.95:
		p.want_kick = true

	if ball.global_position.y > p.global_position.y + 1.25 and dist < 3.6 and p.is_grounded():
		p.want_jump = true

	var tackle_chance := 0.02 if (p.game.brawl or p.team == 0 and dist < 1.6) else 0.004
	if randf() < tackle_chance * skill:
		p.want_tackle = true

	# bot atrapalhado de proposito: quanto menor a dificuldade, mais ele trava
	if randf() < 0.0007 * (2.0 - skill):
		_panic_t = randf_range(0.25, 0.6)


## Posição do jogador no ranking de distância à bola dentro do próprio time
## (0 = mais perto). Goleiro não entra na disputa.
func _rank(p: Player, ball: Ball) -> int:
	var mine := _flat(p.global_position).distance_to(_flat(ball.global_position))
	var ahead := 0
	for other in p.game.players:
		var mate: Player = other
		if mate == p or mate.team != p.team or mate.is_gk():
			continue
		if _flat(mate.global_position).distance_to(_flat(ball.global_position)) < mine:
			ahead += 1
	return ahead


## Empurra o alvo para longe de companheiros amontoados. Sem isso, cinco bots
## convergem para o mesmo ponto e a partida vira um emaranhado.
func _separation(p: Player, _target: Vector2) -> Vector2:
	var push := Vector2.ZERO
	var me := _flat(p.global_position)
	for other in p.game.players:
		var mate: Player = other
		if mate == p or mate.team != p.team:
			continue
		var delta := me - _flat(mate.global_position)
		var d := delta.length()
		if d > 0.001 and d < SEPARATION_RADIUS:
			push += delta / d * (SEPARATION_RADIUS - d) * 0.45
	return push


func _flat(v: Vector3) -> Vector2:
	return Vector2(v.x, v.z)
