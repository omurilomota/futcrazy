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
##   goleiro      cobre a boca do gol nos dois eixos, agarra a bola defensável
##                com as mãos e rebate a que vem rápido demais para segurar.
##
## No arcade (Cfg.field_half_z == 0) o eixo Z é simplesmente ignorado, então o
## comportamento continua o 2.5D de antes.

## Quanto maior, mais afiado o bot. Indice = Settings.bot_difficulty().
## TRANQUILO erra mais e hesita; MALVADO fecha o angulo e arrisca mais carrinho.
const SKILL := [0.62, 1.0, 1.22]

const Pace := preload("res://scripts/balance.gd")

## Separação e apoio vêm de Balance (o amontoado de cinco corpos era parte do
## problema de leitura do 5x5).
const SEPARATION_RADIUS := Pace.BOT_SEPARATION
const SUPPORT_DISTANCE := Pace.BOT_SUPPORT_DISTANCE

## Defesa do goleiro: alcance das mãos, altura máxima da bola agarrada e
## velocidade a partir da qual só dá para rebater.
const GK_CATCH_REACH := Pace.GK_CATCH_REACH
const GK_CATCH_HEIGHT := Pace.GK_CATCH_HEIGHT
const GK_PARRY_SPEED := Pace.GK_PARRY_SPEED
const GK_PARRY_IMPULSE := Pace.GK_PARRY_IMPULSE

var role := "field"
## Posição base no plano XZ (z = 0 no arcade).
var slot := Vector2.ZERO

## Intenção atual: "gol", "perseguir", "apoiar" ou "formação".
## Só serve para depuração (o overlay desenha o alvo e o rótulo).
var intent := "formação"
var target := Vector2.ZERO
## Dificuldade 1.0 = normal; menor = bot menos atrapalhado/menos agressivo; maior = mais afiado.
var skill := 1.0

var _jitter := 0.0
var _jitter_t := 0.0
var _panic_t := 0.0
## Tempo até a próxima decisão e o tempo acumulado desde a última (os timers
## internos usam o acumulado, então continuam em segundos reais).
var _decision_t := 0.0
var _accum := 0.0
## Impede reencostar na bola que o próprio bot acabou de empurrar.
var _kick_gate := 0.0
## Última decisão, reaplicada entre uma decisão e outra.
## [move, move_z, jump, kick, tackle, catch, kick_power_scale]
var _cache := [0.0, 0.0, false, false, false, false, 1.0]


func _init(new_role := "field", new_slot := Vector2.ZERO, new_skill := 1.0) -> void:
	role = new_role
	slot = new_slot
	skill = new_skill


func think(p: Player, ball: Ball, delta: float) -> void:
	if ball == null or p.game == null:
		return
	if p.game.match_state != "play":
		_clear(p)
		return

	# com a bola presa o goleiro não decide nada (o cache não pode continuar
	# movendo quem segura a bola, nem virando as mãos dele para o próprio gol);
	# os jogadores de linha seguem voltando para a formação no fluxo normal
	if ball.is_held() and role == "gk":
		_clear(p)
		_decision_t = 0.0
		if ball.holder == p:
			p.face_dir = Vector3(p.goal_dir, 0.0, 0.0)
			p.facing = p.goal_dir
		return

	_accum += delta
	_decision_t -= delta
	if _decision_t <= 0.0:
		# ninguém pensa a 60 Hz: o bot decide ~6 vezes por segundo, com uma
		# fase diferente por jogador, e mantém a intenção entre as decisões.
		# Isso cria a hesitação que faz o bot parecer um jogador, não um botão.
		_decision_t = Pace.bot_decision_time(SKILL[Settings.bot_difficulty()]) * randf_range(0.9, 1.2)
		_clear(p)
		if role == "gk":
			_think_gk(p, ball, _accum)
		else:
			_think_field(p, ball, _accum)
		_store(p)
		_accum = 0.0
	else:
		_apply_cache(p)

	# a mão do goleiro não espera a próxima decisão: a 12 m/s a bola anda 1,8 m
	# no intervalo entre decisões
	if role == "gk":
		_gk_hands(p, ball)


func _clear(p: Player) -> void:
	p.input_move = 0.0
	p.input_move_z = 0.0
	p.want_jump = false
	p.want_kick = false
	p.want_tackle = false
	p.want_catch = false


func _store(p: Player) -> void:
	_cache = [p.input_move, p.input_move_z, p.want_jump, p.want_kick, p.want_tackle, p.want_catch, p.kick_power_scale]


func _apply_cache(p: Player) -> void:
	p.input_move = _cache[0]
	p.input_move_z = _cache[1]
	p.want_jump = _cache[2]
	p.want_kick = _cache[3]
	p.want_tackle = _cache[4]
	p.want_catch = _cache[5]
	p.kick_power_scale = _cache[6]


# ------------------------------------------------------------------ goleiro

func _think_gk(p: Player, ball: Ball, delta: float) -> void:
	# com a bola nas mãos o goleiro só espera o momento de devolver
	if ball.is_held():
		intent = "posse"
		if ball.holder == p:
			p.input_move = 0.0
			p.input_move_z = 0.0
			p.want_catch = false
			p.want_kick = false
			p.want_tackle = false
			p.face_dir = Vector3(p.goal_dir, 0.0, 0.0)
		return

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
	# encara a bola: a defesa com as mãos acontece à frente do corpo
	var to_ball := ball_flat - _flat(p.global_position)
	if to_ball.length() > 0.05:
		p.face_dir = Vector3(to_ball.x, 0.0, to_ball.y).normalized()

	# chutar só quando não dá para agarrar: a mão tem prioridade na defesa
	var reach: float = 1.65 * p.get_stat("kick_range") + p.body_radius()
	if d < reach and not ball.is_held() and not p.want_catch:
		p.want_kick = true
	if ball.global_position.y > p.global_position.y + 0.9 and d < 3.0 and p.is_grounded():
		p.want_jump = true

	# carrinho de goleiro só em bola realmente perigosa e perto: ele não sai
	# perseguindo a jogada pelo campo
	var to_goal := signf(own_x - ball_flat.x)
	var coming := absf(ball.linear_velocity.x) > Pace.GK_TACKLE_SPEED and signf(ball.linear_velocity.x) == to_goal
	if coming and d < 2.6 and p.is_grounded() and not ball.is_held():
		p.want_tackle = true


## Defesa com as mãos: roda todo frame (fora do ritmo de decisão), porque é a
## única ação do goleiro em que 0,15 s de atraso custa a defesa.
func _gk_hands(p: Player, ball: Ball) -> void:
	if ball.is_held():
		return
	var rel := ball.global_position - p.global_position
	var flat := Vector3(rel.x, 0.0, rel.z)
	if flat.length() < 0.001:
		return
	var d := flat.length()
	var closing := ball.linear_velocity.dot(flat.normalized())
	var in_reach := d < GK_CATCH_REACH + p.body_radius() and ball.global_position.y < GK_CATCH_HEIGHT
	var own_x := -Cfg.field_half * p.goal_dir
	var ball_in_own_half: bool = signf(ball.global_position.x - own_x) == p.goal_dir or d < 4.0
	if not in_reach or not ball_in_own_half or closing >= -1.5:
		return
	if ball.linear_velocity.length() <= GK_PARRY_SPEED:
		p.want_catch = true
		p.want_kick = false
	else:
		_parry(p, ball, rel)


## Bola rápida demais para segurar: o goleiro rebate para longe do próprio gol.
## Tem cooldown (o carrinho do jogador) para não virar um ventilador.
func _parry(p: Player, ball: Ball, rel: Vector3) -> void:
	if p.catch_cd_left > 0.0 or ball.is_held():
		return
	p.catch_cd_left = 0.6
	var away := Vector3(p.goal_dir, 0.0, clampf(-rel.z * 0.08, -0.5, 0.5)).normalized()
	ball.apply_central_impulse(away * GK_PARRY_IMPULSE)
	ball.squash(0.2)
	if p.game != null and p.game.has_method("on_gk_parry"):
		p.game.on_gk_parry(p)


# ------------------------------------------------------------------- linha

func _think_field(p: Player, ball: Ball, delta: float) -> void:
	var h: float = Cfg.field_half
	var hz: float = Cfg.field_half_z
	var wide := hz > 0.01
	var ball_flat := _flat(ball.global_position)
	var me := _flat(p.global_position)

	_kick_gate = maxf(0.0, _kick_gate - delta)
	_jitter_t -= delta
	if _jitter_t <= 0.0:
		_jitter_t = randf_range(0.6, 1.6)
		_jitter = randf_range(-0.5, 0.5) * (1.0 / maxf(skill, 0.1))
	_panic_t = maxf(0.0, _panic_t - delta)

	var skill: float = SKILL[Settings.bot_difficulty()]
	# Quanto a vaga acompanha a bola. Antes era 0,45 para todo mundo: o time
	# inteiro deslizava junto e ninguém tinha função. Agora o zagueiro cobre
	# (0,30) e o atacante acompanha (0,65) — a formação mantém espaços.
	var depth := clampf((slot.x * p.goal_dir + h) / maxf(h, 0.01), 0.0, 1.0)
	var pull := 0.5 if not wide else lerpf(0.30, 0.65, depth)
	# bola nas mãos de um goleiro: ninguém persegue, todos voltam à formação
	if ball.is_held():
		intent = "formação"
		target = Vector2(
			clampf(slot.x + ball_flat.x * pull, -h + 1.4, h - 1.4),
			clampf(slot.y * 0.75 + ball_flat.y * 0.25, -hz + 1.2, hz - 1.2) if wide else 0.0
		)
		var to_slot := target - me
		var slot_dist := to_slot.length()
		var slot_move := Vector2.ZERO if slot_dist < 0.001 else to_slot / slot_dist * clampf(slot_dist * 1.2, 0.0, 1.0)
		p.input_move = slot_move.x
		p.input_move_z = slot_move.y if wide else 0.0
		return

	var chaser := _rank(p, ball) == 0
	var support := _rank(p, ball) == 1
	var chase := chaser or (not wide and absf(ball_flat.x - me.x) < 2.4)

	var formation := Vector2(
		clampf(slot.x + ball_flat.x * pull, -h + 1.4, h - 1.4),
		0.0
	)
	if wide:
		formation.y = clampf(slot.y * 0.75 + ball_flat.y * 0.25, -hz + 1.2, hz - 1.2)

	if chase:
		intent = "perseguir"
		# fica um pouco atrás da bola, do lado do próprio gol
		var stand_off := 0.7 + p.body_radius() * 0.5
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
		drift *= 0.3

	p.input_move = drift.x
	p.input_move_z = drift.y if wide else 0.0

	# chutar só com a bola à frente (do lado do campo de ataque): antes o bot
	# chutava a bola para trás, direto no próprio gol, e cada toque desses
	# acelerava o jogo sem sentido
	var reach: float = 1.55 * p.get_stat("kick_range") + p.body_radius()
	var forward := signf(ball_flat.x - me.x) == p.goal_dir or dist < 0.45
	# longe do gol o bot empurra a bola com toque curto; perto do gol, chuta cheio
	var attacking: bool = ball_flat.x * p.goal_dir > h * Pace.BOT_KICK_FULL_ZONE
	p.kick_power_scale = 1.0 if attacking else Pace.BOT_KICK_SOFT
	if dist < reach * 0.95 and forward and _kick_gate <= 0.0:
		p.want_kick = true
		_kick_gate = Pace.BOT_KICK_GAP

	if ball.global_position.y > p.global_position.y + 1.25 and dist < 3.6 and p.is_grounded():
		p.want_jump = true

	# chances por *decisão* (não por frame): ~6 decisões/s no lugar de 60 frames/s.
	# O carrinho perto da bola vale para os DOIS times: antes só o time 0 tinha
	# essa chance, o que deixava metade dos bots passiva — defeito, não comédia
	# (carrinho fora de hora é justamente a graça).
	var tackle_chance := 0.06 if (p.game.brawl or dist < 1.6) else 0.012
	if randf() < tackle_chance * skill:
		p.want_tackle = true

	# bot atrapalhado de proposito: quanto menor a dificuldade, mais ele trava
	if randf() < 0.004 * (2.0 - skill):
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
