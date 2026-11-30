class_name EventManager
extends Node

## Gerencia aviso -> ativação -> duração -> limpeza.
## Pode combinar dois eventos ao mesmo tempo (o caos combinado do conceito).
##
## Toda a apresentação do evento vai para o letreiro no céu (`game.sky`): aviso,
## nome, tempo restante e barra. O HUD cuida só de placar, relógio e mensagens
## de lance — não existe mais banner central nem ficha no canto da tela.
##
## Cadência padrão: 12–18 s entre anúncios, 2,4 s de preparação, 8–10 s de efeito
## e 22% de chance de combo (no máximo dois ao mesmo tempo). Os números-base
## ficam em `scripts/balance.gd`. Os valores vêm das opções (Settings.event_*),
## então a tela de opções continua mandando.
##
## Anti-repetição: os três últimos eventos usados ficam fora do sorteio até o
## pool dar a volta — sem isso, com 13 eventos, o mesmo caos voltava seguido.

const Pace := preload("res://scripts/balance.gd")

const POOL := [
	preload("res://scripts/events/giant_legs.gd"),
	preload("res://scripts/events/big_head.gd"),
	preload("res://scripts/events/rubber_ball.gd"),
	preload("res://scripts/events/trampoline_field.gd"),
	preload("res://scripts/events/turbo_speed.gd"),
	preload("res://scripts/events/brawl.gd"),
	preload("res://scripts/events/giant_invasion.gd"),
	preload("res://scripts/events/moon_gravity.gd"),
	preload("res://scripts/events/tilted_field.gd"),
	preload("res://scripts/events/miniatures.gd"),
	preload("res://scripts/events/slippery_field.gd"),
	preload("res://scripts/events/wind.gd"),
	preload("res://scripts/events/heavy_ball.gd"),
]

var game: Node
var pool: Array = []
var active: Array[GameEvent] = []
var pending: Array[GameEvent] = []
var fired_ids: Dictionary = {}

## Quanto eventos simultâneos são permitidos (o combo acrescenta no máximo um).
const MAX_SIMULTANEOUS := 2
const REPEAT_WINDOW := 3
## Limite de caracteres do letreiro no céu (acima disso, combo vira "+1").
const SKY_TITLE_MAX := 20

## Scripts usados recentemente, para não repetir o mesmo evento em sequência.
var _recent: Array = []

## Combos que não fazem sentido: um anula o outro (bola de borracha + bola de
## chumbo) ou empilha o mesmo efeito até virar ruído (turbo + miniaturas).
## Só se aplica ao segundo evento do combo.
const INCOMPATIBLE := {
	"turbo_speed": ["slippery", "miniatures"],
	"slippery": ["turbo_speed"],
	"miniatures": ["giant_invasion", "turbo_speed"],
	"giant_invasion": ["miniatures", "big_head"],
	"big_head": ["giant_invasion"],
	"rubber_ball": ["heavy_ball"],
	"heavy_ball": ["rubber_ball", "trampoline", "moon_gravity"],
	"trampoline": ["heavy_ball", "moon_gravity"],
	"moon_gravity": ["trampoline", "heavy_ball"],
}

## Cache script -> id (ver `_id_of`).
var _ids: Dictionary = {}

var enabled := true
var timer := 6.0
var warn_left := 0.0
var min_gap := Pace.EVENT_MIN_GAP
var max_gap := Pace.EVENT_MAX_GAP
var warn_time := Pace.EVENT_WARN
var combo_chance := Pace.EVENT_COMBO
var duration_override := -1.0
var use_sequence := false

var _seq := 0


func setup(g: Node) -> void:
	game = g
	pool = POOL.duplicate()
	timer = randf_range(4.0, 6.0)


func tick(delta: float) -> void:
	if game == null or not enabled:
		return
	if game.match_state != "play":
		return

	for e in active.duplicate():
		e.time_left -= delta
		if e.time_left <= 0.0:
			_deactivate(e)

	if not pending.is_empty():
		warn_left -= delta
		_update_display()
		if warn_left <= 0.0:
			_activate()
		return

	if not active.is_empty():
		_update_display()
		return

	timer -= delta
	if timer <= 0.0:
		_queue_new()


func _physics_process(delta: float) -> void:
	tick(delta)


func _queue_new() -> void:
	pending.clear()
	var taken: Array = []

	var first: GameEvent = _make_one(taken)
	if first == null:
		return
	pending.append(first)
	_remember(_script_of(first))
	taken.append(_script_of(first))

	if randf() < combo_chance and pending.size() < MAX_SIMULTANEOUS:
		# o segundo evento precisa conviver com o primeiro
		var avoid: Array = []
		for e in pending:
			avoid.append_array(INCOMPATIBLE.get(e.id, []))
		var second: GameEvent = _make_one(taken, avoid)
		if second != null:
			pending.append(second)
			_remember(_script_of(second))

	warn_left = warn_time
	_update_display()
	if game.has_method("sfx_play"):
		game.sfx_play("event", -14.0, 1.0)
	print("[EVENTO] aviso: ", _join(pending))


func _make_one(exclude: Array, avoid: Array = []) -> GameEvent:
	var options: Array = []
	for s in pool:
		if s in exclude or s in _recent:
			continue
		if _id_of(s) in avoid:
			continue
		options.append(s)
	if options.is_empty():
		# pool pequeno ou todo mundo recente: libera os recentes em vez de parar
		for s in pool:
			if not (s in exclude) and not _id_of(s) in avoid:
				options.append(s)
	if options.is_empty():
		return null
	var script: GDScript
	if use_sequence:
		script = pool[_seq % pool.size()]
		_seq += 1
	else:
		script = options.pick_random()
	return script.new(game)


## Id de um script do pool. O `id` só existe na instância, então criamos uma de
## sondagem uma vez por evento. `GameEvent` é `RefCounted`: sai sozinho de cena.
func _id_of(s: GDScript) -> String:
	if not _ids.has(s):
		var probe: GameEvent = s.new(game)
		_ids[s] = probe.id
	return _ids[s]


func _script_of(ev: GameEvent) -> GDScript:
	for s in pool:
		if ev.get_script() == s:
			return s
	return null


func _activate() -> void:
	for e in pending:
		e.apply()
		# duração de transmissão: 8–10 s (o valor do evento é a intenção, o
		# gerenciador mantém o ritmo). Testes e combos podem sobrescrever.
		if duration_override > 0.0:
			e.time_left = duration_override
		else:
			e.time_left = clampf(e.duration, 8.0, 10.0)
		active.append(e)
		fired_ids[e.id] = true
		if game.has_method("sfx_play"):
			game.sfx_play("event", -4.0, 1.32)
		if game.has_method("on_event_started"):
			game.on_event_started(e)
		print("[EVENTO] ativo: ", e.id)
	pending.clear()
	_update_display()


func _deactivate(e: GameEvent) -> void:
	e.clear()
	active.erase(e)
	if active.is_empty():
		timer = randf_range(min_gap, max_gap)
		if game.sky != null:
			game.sky.clear()
	else:
		_update_display()


## Letreiro no céu: aviso (PREPARE-SE) ou evento ativo com tempo e barra.
func _update_display() -> void:
	if game == null or game.sky == null:
		return
	if not pending.is_empty():
		game.sky.show_warning(_join(pending, SKY_TITLE_MAX), warn_left, pending[0].color)
		return
	if active.is_empty():
		game.sky.clear()
		return
	var left := 0.0
	var total := 0.01
	for e in active:
		left = maxf(left, e.time_left)
		total = maxf(total, e.duration)
	game.sky.show_active(_join(active, SKY_TITLE_MAX), left, left / total, active[0].color)


## Título do letreiro. Combos longos viram "EVENTO +1" para continuarem
## legíveis no céu; as fichas laterais seguem mostrando os dois por extenso.
func _join(list: Array, max_len := 0) -> String:
	var parts: Array[String] = []
	for e in list:
		parts.append(e.title)
	var full := " + ".join(parts)
	if max_len > 0 and full.length() > max_len and parts.size() > 1:
		return "%s +%d" % [parts[0], parts.size() - 1]
	return full


## Guarda o script usado para o anti-repetição.
func _remember(script: GDScript) -> void:
	if script == null:
		return
	_recent.append(script)
	while _recent.size() > REPEAT_WINDOW:
		_recent.pop_front()


func reset() -> void:
	for e in active.duplicate():
		e.clear()
	active.clear()
	pending.clear()
	_recent.clear()
	warn_left = 0.0
	timer = randf_range(min_gap, max_gap)
	if game != null and game.sky != null:
		game.sky.clear()


func all_ids() -> Array:
	var ids: Array = []
	for s in POOL:
		ids.append(s.new(game).id)
	return ids
