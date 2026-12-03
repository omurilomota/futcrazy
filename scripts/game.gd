@tool
extends Node3D

## Orquestrador do jogo: estádio, jogadores, bola, câmera, HUD, áudio, efeitos e menu.
##
## A cena main.tscn é de propósito quase vazia: tudo é montado por código em _ready().
## Por isso existe o bloco @tool abaixo — no editor ele monta estádio, bola e
## jogadores para você poder inspecionar/depurar. A partida só roda ao dar play.
##
## Estados: menu -> countdown -> play -> goal/end, com pausa a qualquer momento.
##
## Modos de teste:
##   godot --headless --path . -- --smoke        (arcade bot x bot, 7 eventos)
##   godot --headless --path . -- --smoke-campo  (5x5 com goleiros)
##   godot --path . -- --shot / --shot-menu / --shot-campo

## Câmera do arcade: mais alta e mais perto que antes, para o campo ocupar o
## quadro e a arquibancada aparecer como cenário, não como parede.
const CAM_POS := Vector3(0.0, 9.2, 22.5)
const CAM_TARGET := Vector3(0.0, 2.4, 0.0)

const MODE_ARCADE := 1
const MODE_LOCAL := 2
const MODE_FIELD := 3

## Ritmo (velocidades, histerese de troca, cadência de eventos): ver
## scripts/balance.gd — este arquivo não guarda número de ritmo solto.
const Pace := preload("res://scripts/balance.gd")

## As teclas vivem no gerenciador central (Settings/InputMap); o HUD monta a dica
## a partir do que estiver configurado, então remapear não deixa a ajuda mentindo.

## Sistemas fixos vêm da cena (main.tscn) com nomes explícitos: abra a cena no
## editor e você vê Camera, Stadium, Ball, Sfx, Events, Hud e Menu na árvore.
## Só os jogadores são criados em tempo de execução, porque a quantidade depende
## do modo (2 ou 10).
@onready var stadium: Stadium = $Stadium
@onready var ball: Ball = $Ball
@onready var cam: Camera3D = $Camera
@onready var hud: Hud = $Hud
@onready var sky: SkyEvents = $SkyEvents
@onready var events: EventManager = $Events
@onready var sfx: Sfx = $Sfx
@onready var menu: MenuScreen = $Menu

## MEMES BR sempre-ligados (durante o jogo, não anunciados). Texto próprio curto, sem cópia protegida.
const MEMES_BR := [
	"EITA!", "CALMA AÍ!", "SAI FORA!", "QUE ISSO?!", "AI, AI, AI!", "OXI!", "NEGATIVO!",
	"QUE PORRA É ESSA?", "MENTIRA!", "FOI UM TRAMPOLIM!", "FOI EMPURRADO!", "GOLAÇO!",
	"MILAGRE!", "TÁ PAGO!", "VAMO QUE VAMO!", "BRABO!", "POW!", "BOOM!", "WHAM!",
	"PANCADA!", "KO!", "LEVANTA!", "GOL CONTRA!", "VAR?!", "ARBITRAGEM!", "SÉRIO?",
	"MANCADA!", "QUE GOLPE!", "DE BOA!", "GG!", "F!", "HM...",
]

var players: Array[Player] = []
var controlled: Player

## 0 = menu. 1/2/3 = entra direto no modo (útil em cenas de desenvolvimento).
@export_enum("Menu", "1 jogador", "2 jogadores", "Campo todo") var autostart_mode := 0

var match_state := "menu"
var prev_state := "play"
var mode := MODE_ARCADE
var state_timer := Cfg.START_COUNTDOWN
var score := [0, 0]
var clock := Cfg.MATCH_TIME
var trampoline := false
var brawl := false
var slope := 0.0

var stats := {"kicks": 0, "tackles": 0, "hits": 0, "goals": 0, "falls": 0, "cards": 0, "bandages": 0, "ambulance": 0}

var shake := 0.0
var smoke := false
var smoke_campo := false
var smoke_ui := false
var smoke_fisica := false
## Instrumentação de ritmo (--smoke-ritmo): mede velocidades, disputa e trocas
## sem eventos, em 1xBOT e no 5x5. Não mexe na interface normal.
var smoke_ritmo := false
var _rit_pass := 0
var _rit_t := 0.0
var _rit_frames := 0
var _rit_ps_sum := 0.0
var _rit_ps_max := 0.0
var _rit_bs_sum := 0.0
var _rit_bs_max := 0.0
var _rit_crowd_sum := 0.0
var _rit_crowd_max := 0.0
var _rit_space_sum := 0.0
var _rit_switches := 0
var _rit_sw_last := 0
## Vento ativo (evento VENTANIA): força no plano XZ aplicada em _apply_field_forces().
var wind := Vector3.ZERO
## Overlay de diagnóstico (F3 ou --debug). Nunca aparece para o jogador comum.
var debug_enabled := false
var debug: DebugOverlay
var _shot := false
var _shot_done := false
var _shot_menu := false
var _shot_feed := false
var _shot_mode := MODE_ARCADE
var _shot_screen := ""
var _shot_at := 5000
## Capturas de inspeção artística: 1 = retrato de jogador, 2 = torcida.
var _shot_camera := 0
var _shot_goal_done := false
## Foco de câmera fixo para capturas de close (usado só no modo captura).
var _shot_focus := Vector3.INF
var _excite := 0.3

var _cam_pos := CAM_POS
var _cam_focus := Vector3.ZERO
var _cam_roll := 0.0
var _feed_last_ms: Dictionary = {}
var _last_count := -1
var _start_ms := 0
var _key_latch: Dictionary = {}
var _pause_ball_frozen := true
var _layout_mode := 0
var _human_teams: Array = [0]
var _switch_cd := 0.0
var _stuck_t := 0.0
var events_override := false   ## testes fixam o ritmo dos eventos e ignoram as opções

var _finishing := false

## hitstop (congela 1-2 frames na pancada): guarda time_scale anterior
var _hitstop_until_ms := 0
var _hitstop_prev_scale := 1.0

var _smoke_t := 0.0
var _smoke_stage := 0
var _smoke_ok := true
var _smoke_finalizing := false
var _smoke_goal_at := 6.0
var _smoke_check_at := 7.5
var _smoke_end := 55.0
var _sample_t := 0.0
var _upright_samples := 0
var _upright_ok := 0
var _ball_z_peak := 0.0


func _ready() -> void:
	# ------------------------------------------------ preview dentro do editor
	if Engine.is_editor_hint():
		_setup_camera()
		ball.setup(self)
		_human_teams = [0]
		_apply_layout(MODE_ARCADE)
		ball.global_position = Vector3(0.0, 1.2, 0.0)
		_reset_positions()
		ball.freeze = true
		for p in players:
			p.global_position.y = 0.95
			p.freeze = true
		return

	randomize()
	_start_ms = Time.get_ticks_msec()

	var args := OS.get_cmdline_user_args()
	smoke = "--smoke" in args
	smoke_campo = "--smoke-campo" in args
	smoke_ui = "--smoke-ui" in args
	smoke_fisica = "--smoke-fisica" in args
	smoke_ritmo = "--smoke-ritmo" in args
	debug_enabled = "--debug" in args
	_shot_menu = "--shot-menu" in args
	_shot_feed = "--shot-feed" in args
	var shot_campo := "--shot-campo" in args
	var shot_close := "--shot-close" in args
	var shot_crowd := "--shot-crowd" in args
	var shot_goal := "--shot-goal" in args
	var shot_events := "--shot-eventos" in args
	var shot_gk := "--shot-defesa" in args
	var shot_gif := "--shot-gif" in args
	_shot = "--shot" in args or shot_events or shot_gk or shot_gif
	if shot_close:
		_shot_camera = 1
	elif shot_crowd:
		_shot_camera = 2
	elif shot_goal:
		_shot_camera = 3
	_shot_mode = MODE_FIELD if shot_campo else MODE_ARCADE
	for screen in ["modes", "options", "controls", "credits", "pause", "result"]:
		if ("--shot-%s" % screen) in args:
			_shot_screen = screen
	_shot = _shot or _shot_menu or shot_campo or _shot_feed or _shot_camera != 0 or _shot_screen != ""

	if smoke or smoke_campo:
		Engine.time_scale = 2.0

	if smoke_campo:
		_smoke_goal_at = 4.0
		_smoke_check_at = 5.5
		_smoke_end = 16.0

	Art.apply_environment($WorldEnvironment.environment)
	_setup_camera()
	ball.setup(self)
	ball.global_position = Vector3(0.0, 1.4, 0.0)
	events.setup(self)
	sky.setup(cam)

	menu.sfx = sfx
	menu.mode_selected.connect(start_match)
	menu.resume_requested.connect(_resume)
	menu.restart_requested.connect(restart)
	menu.menu_requested.connect(_open_menu)
	menu.quit_requested.connect(_quit_game)

	_human_teams = [0]
	_apply_layout(MODE_ARCADE)
	_build_debug_overlay()

	if smoke_ui:
		_run_ui_smoke()
		return

	if smoke_fisica:
		_run_physics_smoke()
		return

	if smoke:
		# bot x bot, tudo acelerado e na ordem do pool para exercitar os 13 eventos
		events_override = true
		events.use_sequence = true
		# rápido o bastante para os 13 eventos do pool caberem na janela do teste
		events.min_gap = 0.3
		events.max_gap = 0.6
		events.warn_time = 0.3
		events.combo_chance = 0.0
		events.duration_override = 1.2
		start_match(MODE_ARCADE)
		# confere a configuração do modo 2 jogadores sem precisar de teclado
		start_match(MODE_LOCAL)
		if _human_count() != 2 or players.size() != 2:
			_smoke_ok = false
			printerr("[SMOKE] FALHA: modo 2 jogadores mal configurado")
		else:
			print("[SMOKE] modo 2 jogadores OK")
		start_match(MODE_ARCADE)
		for p in players:
			p.is_human = false
			p.brain = BotBrain.new("field", Vector2(p.home_pos.x, p.home_pos.z))
	elif smoke_ritmo:
		# instrumentação: bots dos dois lados, SEM eventos, 20 s em cada modo
		events_override = true
		start_match(MODE_ARCADE)
		_rit_prepare()
	elif smoke_campo:
		events_override = true
		events.min_gap = 2.0
		events.max_gap = 3.0
		events.warn_time = 0.5
		events.combo_chance = 0.0
		events.duration_override = 2.0
		start_match(MODE_FIELD)
		for p in players:
			p.is_human = false
			p.brain = BotBrain.new(p.role, Vector2(p.home_pos.x, p.home_pos.z))
	elif _shot_feed:
		# captura de desenvolvimento: mostra três cartões do EventFeed sobre o 5x5
		start_match(MODE_FIELD)
		Engine.time_scale = 0.35
		_shot_at = 2600
		_demo_feed()
	elif _shot_camera != 0:
		# inspeção artística: partida normal com a câmera trocada por um enquadramento
		# de retrato ou de arquibancada
		start_match(MODE_ARCADE)
		Engine.time_scale = 0.35
		_shot_at = 4200 if _shot_camera == 3 else 2600
	elif shot_gif:
		# sequência de quadros para o GIF do README
		start_match(MODE_ARCADE)
		Engine.time_scale = 0.5
		_shot_at = 600000
		_capture_sequence.call_deferred()
	elif shot_events:
		# cenário determinístico: dois eventos ativos no letreiro do céu
		start_match(MODE_FIELD)
		Engine.time_scale = 0.35
		_shot_at = 2800
		_shot_prepare_events.call_deferred()
	elif shot_gk:
		# cenário determinístico: goleiro agarrando uma bola mansa
		start_match(MODE_FIELD)
		Engine.time_scale = 0.5
		# tempo de captura dentro da posse (a devolução leva a bola para longe)
		_shot_at = 2000
		_shot_prepare_catch.call_deferred()
	elif _shot:
		# telas de menu sao capturadas a partir do proprio menu (fluxo real)
		# e apenas pausa/resultado precisam de uma partida montada
		_shot_at = 1400
		if _shot_menu or _shot_screen in ["modes", "options", "controls", "credits"]:
			_open_menu()
			match _shot_screen:
				"modes":
					menu.show_modes()
				"options":
					menu.show_options("main")
				"controls":
					menu.show_controls("main")
				"credits":
					menu.show_credits()
		else:
			start_match(_shot_mode)
			Engine.time_scale = 0.35
			# tempo suficiente para a mensagem de kickoff sair do quadro
			_shot_at = 6200 if _shot_mode == MODE_FIELD else 5200
			if _shot_screen == "pause":
				_pause()
			elif _shot_screen == "result":
				score[0] = 3
				score[1] = 2
				stats["goals"] = 5
				stats["kicks"] = 41
				stats["tackles"] = 12
				stats["hits"] = 9
				_end_match()
	elif autostart_mode > 0:
		start_match(autostart_mode)
	else:
		_open_menu()


# ---------------------------------------------------------------- montagem

## Câmera por modo:
##   arcade — ortográfica quase de frente, com follow lateral suave (dead zone);
##   5x5    — ortográfica isométrica (yaw + inclinação) enquadrando o campo todo.
## A posição é recalculada todo frame por _update_camera(); aqui só acertamos
## projeção, tamanho e o enquadramento inicial.
func _setup_camera() -> void:
	cam.current = true
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.near = 0.05
	cam.far = 160.0
	cam.size = _camera_size()
	_cam_focus = _camera_focus_target()
	_place_camera()


## Tamanho ortográfico necessário para enquadrar o campo inteiro. No 5x5 a
## conta considera o retângulo girado pelo yaw da câmera e a inclinação.
func _camera_size() -> float:
	if mode != MODE_FIELD:
		return Cfg.ARCADE_CAM_SIZE
	var lx: float = Cfg.field_half * 2.0 + 2.5
	var lz: float = Cfg.field_half_z * 2.0 + 2.5
	var yaw := deg_to_rad(Cfg.ISO_YAW_DEG)
	var pitch := deg_to_rad(Cfg.ISO_PITCH_DEG)
	var screen_w := lx * absf(cos(yaw)) + lz * absf(sin(yaw))
	var screen_h := (lx * absf(sin(yaw)) + lz * absf(cos(yaw))) * sin(pitch)
	return maxf(screen_w / _viewport_aspect(), screen_h) * 1.10 * Cfg.ISO_ZOOM


func _viewport_aspect() -> float:
	# No headless o viewport vira um quadrado artificial: usar a proporção do
	# projeto evita enquadrar o 5x5 com um tamanho de câmera irreal nos testes.
	if DisplayServer.get_name() == "headless":
		return 16.0 / 9.0
	var vp := get_viewport()
	if vp == null:
		return 16.0 / 9.0
	var s := vp.get_visible_rect().size
	if s.x < 1.0 or s.y < 1.0:
		return 16.0 / 9.0
	return s.x / s.y


## Posição da câmera isométrica: alvo + eixo Z da base (que aponta para trás).
func _iso_camera_position(target: Vector3) -> Vector3:
	var b := Basis.from_euler(Vector3(deg_to_rad(-Cfg.ISO_PITCH_DEG), deg_to_rad(Cfg.ISO_YAW_DEG), 0.0))
	return target + b.z * Cfg.ISO_DISTANCE


## Onde a câmera deve olhar. Arcade: acompanha a bola em X com dead zone e
## limite (o gol nunca sai do enquadramento). 5x5: segue de leve, porque o
## campo todo precisa continuar visível.
func _camera_focus_target() -> Vector3:
	if _shot_focus != Vector3.INF:
		return _shot_focus
	if ball == null:
		return Vector3.ZERO
	var bp := ball.global_position
	if mode == MODE_FIELD:
		# follow discreto: acompanha a região da jogada sem tirar os gols do
		# quadro (o limite é menor que a folga que _camera_size deixa)
		return Vector3(
			clampf(bp.x * 0.30, -Cfg.ISO_FOLLOW_X, Cfg.ISO_FOLLOW_X),
			0.0,
			clampf(bp.z * 0.30, -Cfg.ISO_FOLLOW_Z, Cfg.ISO_FOLLOW_Z)
		)
	var x := bp.x
	if absf(x) < Cfg.ARCADE_CAM_DEAD_ZONE:
		x = 0.0
	else:
		x = signf(x) * minf(absf(x) - Cfg.ARCADE_CAM_DEAD_ZONE, Cfg.ARCADE_CAM_FOLLOW)
	return Vector3(x, 0.0, 0.0)


func _update_camera(delta: float) -> void:
	if _shot_camera != 0:
		_place_shot_camera()
		return
	var k := 1.0 - exp(-delta * 4.0)
	_cam_focus = _cam_focus.lerp(_camera_focus_target(), k)
	_place_camera()


func _place_camera() -> void:
	if mode == MODE_FIELD:
		_cam_pos = _iso_camera_position(_cam_focus)
		cam.global_position = _cam_pos
		cam.look_at(_cam_focus, Vector3.UP)
	else:
		var follow := Vector3(_cam_focus.x, 0.0, 0.0)
		_cam_pos = CAM_POS + follow
		cam.global_position = _cam_pos
		cam.look_at(CAM_TARGET + follow, Vector3.UP)
	if absf(_cam_roll) > 0.0005:
		cam.rotate_object_local(Vector3(0.0, 0.0, 1.0), _cam_roll)


## Câmera fixa das capturas de inspeção (não entra no jogo normal).
func _place_shot_camera() -> void:
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 3.2 if _shot_camera == 1 else (6.6 if _shot_camera == 3 else 9.5)
	if _shot_camera == 1:
		cam.global_position = Vector3(-1.4, 1.95, 3.2)
		cam.look_at(Vector3(-3.6, 1.15, 0.0), Vector3.UP)
	elif _shot_camera == 3:
		cam.global_position = Vector3(4.6, 2.7, 5.4)
		cam.look_at(Vector3(Cfg.field_half + 0.6, 1.4, 0.0), Vector3.UP)
	else:
		cam.global_position = Vector3(0.0, 7.4, 2.5)
		cam.look_at(Vector3(0.0, 4.3, -12.0), Vector3.UP)


func _build_debug_overlay() -> void:
	debug = DebugOverlay.new()
	debug.name = "Debug"
	debug.game = self
	debug.visible = debug_enabled
	add_child(debug)


## Troca o tamanho do campo, o plano de jogo (2.5D ou XZ), a câmera e os jogadores.
## É o único lugar que mexe em Cfg: o resto do jogo só lê.
func _apply_layout(m: int) -> void:
	var changed := m != _layout_mode
	_layout_mode = m
	mode = m
	if m == MODE_FIELD:
		Cfg.configure(Cfg.HALF_FIELD, Cfg.WIDTH_FIELD, Cfg.GOAL_HALF_W_FIELD)
	else:
		Cfg.configure(Cfg.HALF_ARCADE, Cfg.WIDTH_ARCADE, Cfg.GOAL_HALF_W_ARCADE)
	# o 5x5 tem seu próprio perfil de ritmo (ver scripts/balance.gd)
	Pace.set_mode(Cfg.is_two_dimensional())
	if changed or stadium.get_child_count() == 0:
		stadium.clear()
		stadium.build(self)
	ball.set_field_mode(Cfg.is_two_dimensional())
	_spawn_players(_team_size_for(m))
	_setup_camera()


func _team_size_for(m: int) -> int:
	return 5 if m == MODE_FIELD else 1


## Formação no plano XZ. Índice 0 é o goleiro quando o time tem 5.
## O 5x5 não é uma linha de jogadores: existe zagueiro de cada lado, um meia
## e um atacante, com profundidade. O time 1 é o espelho exato no X e no Z.
func _slots(team: int, n: int) -> Array:
	var h: float = Cfg.field_half
	var hz: float = Cfg.field_half_z
	var base: Array = []
	if n <= 1:
		base = [Vector3(-h + 5.6, 0.0, 0.0)]
	else:
		base = [
			Vector3(-h + 0.9, 0.0, 0.0),
			Vector3(-h + 4.6, 0.0, -hz * 0.55),
			Vector3(-h + 4.6, 0.0, hz * 0.55),
			Vector3(-h + 8.4, 0.0, -hz * 0.2),
			Vector3(-h + 10.8, 0.0, hz * 0.35),
		]
	var out: Array = []
	for v in base:
		var slot: Vector3 = v
		out.append(slot if team == 0 else Vector3(-slot.x, 0.0, -slot.z))
	return out


func _spawn_players(team_size: int) -> void:
	for p in players:
		p.freeze = true
		remove_child(p)
		p.queue_free()
	players.clear()
	controlled = null

	for team in 2:
		var slots := _slots(team, team_size)
		for i in slots.size():
			var role_name := "gk" if team_size > 1 and i == 0 else "field"
			var p := Player.new()
			p.name = "T%d_%s_%d" % [team, role_name, i]
			add_child(p)
			# a variante visual precisa existir antes de montar a malha
			p.variant = (i * 2 + team * 3) % 8
			p.setup(self, team, false, role_name)
			p.home_pos = slots[i] as Vector3
			p.action_prefix = "p2" if team == 1 else "p1"
			p.set_field_mode(Cfg.is_two_dimensional())
			p.brain = BotBrain.new(role_name, Vector2(p.home_pos.x, p.home_pos.z))
			# já nasce na vaga: sem isso todos ficam empilhados na origem durante
			# o menu, se empurram e empurram a bola antes da partida começar
			p.global_position = Vector3(p.home_pos.x, 1.35, p.home_pos.z)
			p.freeze = true
			players.append(p)

	controlled = _initial_controlled()


func _initial_controlled() -> Player:
	var best: Player = null
	for p in players:
		if p.team != 0 or p.is_gk():
			continue
		if best == null or p.home_pos.x > best.home_pos.x:
			best = p
	return best


func _human_count() -> int:
	var n := 0
	for p in players:
		if p.is_human:
			n += 1
	return n


# ---------------------------------------------------------------- partida

func start_match(new_mode := MODE_ARCADE) -> void:
	mode = new_mode
	_human_teams = [0, 1] if mode == MODE_LOCAL else [0]

	score[0] = 0
	score[1] = 0
	for k in stats:
		stats[k] = 0
	shake = 0.0
	_excite = 0.35
	trampoline = false
	brawl = false
	slope = 0.0
	wind = Vector3.ZERO
	_ball_z_peak = 0.0
	_feed_last_ms.clear()
	_stuck_t = 0.0
	clock = Settings.match_time()
	menu.hide_all()

	events.enabled = true
	events.reset()
	_apply_event_settings()
	_apply_layout(mode)
	controlled = _initial_controlled()
	_reassign_control()

	# no modo 2P o P2 usa as setas; no 1P as setas também ajudam o P1
	# (no 5x5 as setas movem no plano e a profundidade usa p1_up/p1_down)
	Settings.apply_input_map(mode == MODE_LOCAL, mode == MODE_FIELD)

	hud.set_ui_visible(true)
	hud.set_mode_label(_mode_label())
	hud.set_hint(_hint_for_mode())
	hud.clear_message()
	if hud.feed != null:
		hud.feed.clear()
	_reset_positions()
	_start_countdown()

	sfx.set_intensity(0.35)
	sfx.play("whistle", -9.0)
	print("[PARTIDA] modo: %s (%d jogadores)" % [_mode_label(), players.size()])


func _open_menu() -> void:
	match_state = "menu"
	prev_state = "play"
	menu.show_main()
	hud.set_ui_visible(false)
	hud.set_mode_label("")
	hud.set_hint("")
	hud.clear_message()
	if hud.feed != null:
		hud.feed.clear()
	sky.clear()
	ball.reset_hold()
	ball.freeze = true
	for p in players:
		p.freeze = true
	events.enabled = false
	events.reset()
	sfx.set_intensity(0.18)


func _apply_event_settings() -> void:
	if events_override:
		return
	var gap := Settings.event_gap_scale()
	# cadência-base vem de Balance (12–18 s no ritmo normal); a opção de ritmo
	# multiplica esse intervalo e a preparação é fixa
	events.min_gap = Pace.EVENT_MIN_GAP * gap
	events.max_gap = Pace.EVENT_MAX_GAP * gap
	events.warn_time = Pace.EVENT_WARN
	events.combo_chance = Settings.event_combo_chance()


func _mode_label() -> String:
	match mode:
		MODE_LOCAL:
			return "2 JOGADORES • ARCADE"
		MODE_FIELD:
			return "5x5 ISOMÉTRICO"
		_:
			return "1 x BOT • ARCADE"


func _hint_for_mode() -> String:
	if mode == MODE_LOCAL:
		return "%s        %s        ESC pausa" % [_keys_hint("p1"), _keys_hint("p2")]
	if mode == MODE_FIELD:
		return "VOCÊ CONTROLA O JOGADOR MAIS PERTO DA BOLA   •   %s   •   ESC pausa" % _keys_hint("p1")
	return "%s   •   ESC pausa   •   R reiniciar" % _keys_hint("p1")


## Dica de controles montada a partir das teclas configuradas de verdade.
func _keys_hint(prefix: String) -> String:
	var who := ""
	if mode == MODE_LOCAL:
		who = "AZUL  " if prefix == "p1" else "VERMELHO  "
	if mode == MODE_FIELD:
		# o 5x5 usa as quatro direções: o campo tem profundidade de verdade
		return "%s%s/%s/%s/%s mover • %s pular • %s chutar • %s carrinho" % [
			who,
			Settings.key_label(Settings.key_for(prefix + "_left")),
			Settings.key_label(Settings.key_for(prefix + "_right")),
			Settings.key_label(Settings.key_for(prefix + "_up")),
			Settings.key_label(Settings.key_for(prefix + "_down")),
			Settings.key_label(Settings.key_for(prefix + "_jump")),
			Settings.key_label(Settings.key_for(prefix + "_kick")),
			Settings.key_label(Settings.key_for(prefix + "_tackle")),
		]
	return "%s%s/%s mover • %s pular • %s chutar • %s carrinho" % [
		who,
		Settings.key_label(Settings.key_for(prefix + "_left")),
		Settings.key_label(Settings.key_for(prefix + "_right")),
		Settings.key_label(Settings.key_for(prefix + "_jump")),
		Settings.key_label(Settings.key_for(prefix + "_kick")),
		Settings.key_label(Settings.key_for(prefix + "_tackle")),
	]


func restore_hint() -> void:
	if hud != null:
		hud.set_hint(_hint_for_mode())


## Mantém o controle no jogador de linha do time azul mais perto da bola.
func _reassign_control() -> void:
	for p in players:
		var human := false
		if p.team in _human_teams:
			if mode == MODE_LOCAL:
				human = p.role == "field"
			else:
				human = p == controlled
		if human:
			p.is_human = true
			p.brain = null
		else:
			p.is_human = false
			p.brain = BotBrain.new(p.role, Vector2(p.home_pos.x, p.home_pos.z))
		p.set_marked(mode == MODE_FIELD and p == controlled)


## Troca automática do jogador controlado (5x5) com histerese de verdade:
##   - mínimo de 1,2 s no jogador atual (troca frenética desorienta o jogador);
##   - o candidato precisa estar 2,4 m mais perto da bola — 1,4 m fazia a
##     seleção pular entre dois companheiros vizinhos o tempo todo;
##   - o goleiro nunca entra na seleção.
func _update_control(delta: float) -> void:
	if mode != MODE_FIELD or controlled == null:
		return
	_switch_cd = maxf(0.0, _switch_cd - delta)
	if _switch_cd > 0.0:
		return

	var best: Player = null
	var best_d := INF
	for p in players:
		if p.team != 0 or p.is_gk() or p == controlled:
			continue
		var d := p.global_position.distance_to(ball.global_position)
		if d < best_d:
			best_d = d
			best = p
	if best == null:
		return

	var cur_d := controlled.global_position.distance_to(ball.global_position)
	# "claramente melhor posicionado": o atual não está na disputa e o outro está
	if best_d + Pace.SWITCH_MARGIN < cur_d and (cur_d > 2.0 or best_d < 1.5):
		controlled = best
		_rit_switches += 1
		_switch_cd = Pace.SWITCH_MIN_HOLD
		# na instrumentação de ritmo o time inteiro continua como bot: trocar de
		# "humano" deixaria um corpo parado no meio do teste e falsearia tudo
		if not smoke_ritmo:
			_reassign_control()
			sfx.play("ui", -18.0, 1.5)


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return

	_handle_keys()

	match match_state:
		"countdown":
			state_timer -= delta
			var n := int(ceil(maxf(state_timer, 0.0)))
			if n != _last_count:
				_last_count = n
				if n > 0:
					hud.flash(str(n), Color("#fde68a"), 0.85)
					sfx.play("toot", -6.0, 1.0 + float(3 - n) * 0.07)
				else:
					hud.flash("JÁ!", Color("#a7f3d0"), 0.8)
					sfx.play("whistle", -12.0, 1.06)
			if state_timer <= 0.0:
				match_state = "play"
				ball.freeze = false

		"play":
			clock = maxf(0.0, clock - delta)
			hud.set_clock(clock)
			_update_control(delta)
			_apply_field_forces()
			_check_goal()
			if match_state == "play":
				_check_ball_out()
				_check_ball_stuck(delta)
			if clock <= 0.0 and match_state == "play":
				_end_match()

		"goal":
			state_timer -= delta
			if state_timer <= 0.0:
				if clock <= 0.0:
					_end_match()
				else:
					_reset_positions()
					match_state = "play"
					ball.freeze = false
					hud.flash("JÁ!", Color("#a7f3d0"), 0.7)
					sfx.play("whistle", -12.0, 1.06)

		_:
			pass


# ---------------------------------------------------------------- entrada

func _just(key: int) -> bool:
	var down := Input.is_physical_key_pressed(key)
	var was: bool = _key_latch.get(key, false)
	_key_latch[key] = down
	return down and not was


func _handle_keys() -> void:
	if smoke or smoke_campo or smoke_ui:
		return

	if _just(KEY_F11):
		Settings.toggle_fullscreen()
	if _just(KEY_F3):
		_toggle_debug()

	if match_state == "menu":
		if _just(KEY_ESCAPE):
			menu.back()
		return

	if match_state == "paused":
		# ESC volta um nivel: fecha confirmacao, sai de opcoes/controles ou retoma
		if _just(KEY_ESCAPE) or _just(KEY_P):
			menu.back()
		return

	if match_state == "end":
		if _just(KEY_ESCAPE):
			_open_menu()
			return
	elif _just(KEY_ESCAPE):
		_pause()
		return

	if _just(KEY_R) and Time.get_ticks_msec() - _start_ms > 900:
		restart()


func _pause() -> void:
	if match_state != "play" and match_state != "countdown" and match_state != "goal":
		return
	prev_state = match_state
	match_state = "paused"
	_pause_ball_frozen = ball.freeze
	ball.freeze = true
	for p in players:
		p.freeze = true
	menu.show_pause(
		"%s   %d  x  %d   %s" % [Cfg.TEAM_A_NAME, score[0], score[1], Cfg.TEAM_B_NAME],
		"%02d:%02d  ·  %s" % [int(clock) / 60, int(clock) % 60, _mode_label()]
	)
	sfx.play("ui", -10.0, 0.8)


func _resume() -> void:
	if match_state != "paused":
		return
	match_state = prev_state
	ball.freeze = _pause_ball_frozen
	for p in players:
		p.freeze = false
	menu.hide_all()
	sfx.play("ui", -10.0, 1.2)


# ---------------------------------------------------------------- gols

## Forças de campo dos eventos: inclinação do gramado e vento.
## A inclinação é uma força lateral constante; o vento empurra a bola forte e os
## jogadores de leve. Nenhuma das duas escreve velocidade: tudo passa pela física.
func _apply_field_forces() -> void:
	_cam_roll = clampf(-slope * 0.004, -0.02, 0.02)
	if absf(slope) >= 0.01:
		for p in players:
			p.apply_central_force(Vector3(slope * p.mass, 0.0, 0.0))
		ball.apply_central_force(Vector3(slope * ball.mass * 2.4, 0.0, 0.0))
	if wind.length_squared() > 0.001:
		ball.apply_central_force(wind * ball.mass * 2.2)
		for p in players:
			p.apply_central_force(wind * p.mass * 0.12)


func _check_goal() -> void:
	# bola nas mãos do goleiro não é gol: ela está presa e não cruza a linha
	if ball.is_held():
		return
	var bp := ball.global_position
	if bp.y > Cfg.GOAL_H + 0.15 or bp.y < -0.5:
		return
	# fora da boca do gol não é gol: a bola passou ao lado e vira lateral
	if absf(bp.z) > Cfg.goal_half_w + Cfg.BALL_RADIUS * 0.5:
		return
	if bp.x > Cfg.field_half:
		_on_goal(0)
	elif bp.x < -Cfg.field_half:
		_on_goal(1)


func _check_ball_out() -> void:
	if ball.is_held():
		return
	var bp := ball.global_position
	var out := false
	if bp.y > 15.0 or bp.y < -3.0:
		out = true
	elif absf(bp.x) > Cfg.field_half + 2.8:
		out = true
	elif absf(bp.x) > Cfg.field_half + 0.45 and bp.y > Cfg.GOAL_H:
		out = true
	elif Cfg.is_two_dimensional() and absf(bp.z) > Cfg.field_half_z + 0.9:
		# lateral do 5x5: a bola saiu pela linha de fundo lateral do gramado
		out = true
	if out:
		_throw_in()


## Se a bola ficar parada e ninguém chegar nela, devolve ao centro (evita travar a partida).
func _check_ball_stuck(delta: float) -> void:
	if ball.freeze or ball.is_held() or ball.linear_velocity.length() > 0.8:
		_stuck_t = 0.0
		return
	for p in players:
		if p.global_position.distance_to(ball.global_position) < 2.2:
			_stuck_t = 0.0
			return
	_stuck_t += delta
	if _stuck_t < 4.0:
		return
	_stuck_t = 0.0
	ball.global_position = Vector3(0.0, 3.0, 0.0)
	ball.linear_velocity = Vector3.ZERO
	ball.angular_velocity = Vector3.ZERO
	hud.flash("BOLA NO CENTRO", Color("#e2e8f0"), 0.7)
	sfx.play("bounce", -12.0, 1.1)


## Lateral: a bola volta para dentro perto de onde saiu, em vez de teleportar ao centro.
func _throw_in() -> void:
	var h: float = Cfg.field_half
	var hz: float = Cfg.field_half_z
	var bp := ball.global_position
	var x := clampf(bp.x, -h + 1.2, h - 1.2)
	var z := clampf(bp.z, -hz + 0.8, hz - 0.8) if hz > 0.01 else 0.0
	ball.global_position = Vector3(x, 2.6, z)
	var inward := Vector3(-signf(x) * 1.6, 0.0, 0.0)
	if hz > 0.01 and absf(bp.z) > absf(bp.x) * 0.5 + hz:
		# saiu pela lateral do gramado: devolve no sentido do campo
		inward = Vector3(0.0, 0.0, -signf(bp.z) * 1.6)
	ball.linear_velocity = inward
	ball.angular_velocity = Vector3.ZERO
	ball.global_rotation = Vector3.ZERO
	hud.flash("LATERAL!", Color("#e2e8f0"), 0.6)
	sfx.play("bounce", -12.0, 1.3)
	feed_occurrence("out", "FOI PARA FORA!", "O gandula já está de férias.", Color("#e2e8f0"), 9.0)


func _on_goal(team_id: int) -> void:
	score[team_id] += 1
	stats["goals"] += 1
	hud.set_score(score[0], score[1])
	var shot_speed := ball.linear_velocity.length()
	var col: Color = Cfg.TEAM_A_COLOR.lightened(0.25) if team_id == 0 else Cfg.TEAM_B_COLOR.lightened(0.25)
	feed_occurrence("goal_feed", "QUE GOLAÇO!" if shot_speed > 13.0 else "GOL DE VÁRZEA!",
		"Placar: %d x %d. Ninguém sabe explicar o que aconteceu." % [score[0], score[1]], col, 10.0)
	hud.flash("GOL!", col, 1.7)
	hud.flash_screen(col, 0.42)
	shake = 1.5
	excite(1.0)
	sfx.play("goal", -2.0)
	stadium.cheer(1.0)
	spawn_dust(ball.global_position, col, 16.0, 1.5)
	hud.meme("É GOL!" if randf() < 0.5 else "GOLAÇO!")
	ball.freeze = true
	ball.linear_velocity = Vector3.ZERO
	# comemoração do time que marcou
	for p in players:
		if p.team == team_id and not p.is_gk():
			p.celebrate(1.7)
	# eventos NÃO são cancelados no gol: no modo campo todo eles sobrevivem ao kickoff
	match_state = "goal"
	# nos testes, pausa curta: senão os gols comem o tempo da sequência de eventos
	state_timer = 0.4 if (smoke or smoke_campo) else Cfg.GOAL_PAUSE
	print("[GOL] time %d | placar %d x %d" % [team_id, score[0], score[1]])


func _reset_positions() -> void:
	for p in players:
		# cada jogador volta para a sua vaga em XZ, de pé e sem stun
		p.reset_for_kickoff(Vector3(p.home_pos.x, 1.35, p.home_pos.z))

	# kickoff nunca começa com a bola na mão de ninguém
	ball.reset_hold()
	ball.freeze = false
	ball.global_position = Vector3(0.0, 1.6, 0.0)
	ball.linear_velocity = Vector3.ZERO
	ball.angular_velocity = Vector3.ZERO
	ball.global_rotation = Vector3.ZERO


func _start_countdown() -> void:
	match_state = "countdown"
	state_timer = 0.2 if _shot else (0.4 if (smoke or smoke_campo) else Cfg.START_COUNTDOWN)
	_last_count = -1
	clock = Settings.match_time()
	hud.set_score(score[0], score[1])
	hud.set_clock(clock)
	sky.clear()
	ball.reset_hold()
	ball.freeze = true


func _end_match() -> void:
	match_state = "end"
	state_timer = 0.0
	ball.freeze = true
	for p in players:
		p.input_move = 0.0
		p.want_kick = false
		p.want_tackle = false
	events.reset()
	sky.clear()
	ball.reset_hold()
	hud.clear_message()
	hud.set_ui_visible(false)
	sfx.set_intensity(0.5)
	sfx.play("whistle", -4.0, 0.92)

	var headline := "EMPATE!"
	if score[0] > score[1]:
		headline = "%s VENCE" % Cfg.TEAM_A_NAME
	elif score[1] > score[0]:
		headline = "%s VENCE" % Cfg.TEAM_B_NAME

	menu.show_results({
		"mode": _mode_label(),
		"headline": headline,
		"a": score[0],
		"b": score[1],
		"name_a": Cfg.TEAM_A_NAME,
		"name_b": Cfg.TEAM_B_NAME,
		"stats": stats.duplicate(),
	})
	sfx.play("event", -12.0, 0.8)
	print("[FIM] %d x %d" % [score[0], score[1]])


func restart() -> void:
	start_match(mode)
	hud.flash("DE NOVO!", Color("#fde68a"), 0.8)


# ---------------------------------------------------------------- reações

func excite(v: float) -> void:
	_excite = maxf(_excite, v)


## Chamado pelo EventManager quando um evento (ou combo) começa.
func on_event_started(e: GameEvent) -> void:
	hud.flash_screen(e.color, 0.16)
	excite(0.75)
	if hud.feed != null:
		var body := e.subtitle if e.subtitle != "" else "A organização não comenta o que aconteceu."
		hud.feed.announce("caos" if e.duration >= 10.0 else "evento", e.title, body, e.color)


func _toggle_debug() -> void:
	debug_enabled = not debug_enabled
	if debug != null:
		debug.visible = debug_enabled
	print("[DEBUG] overlay %s" % ("ligado" if debug_enabled else "desligado"))


## Notificação curta de um lance real, com cooldown por chave. O mesmo lance
## não vira spam: cada chave só reaparece depois de `cooldown` segundos.
func feed_occurrence(key: String, title: String, body: String, color := Color("#fde68a"), cooldown := 7.0) -> void:
	var now := Time.get_ticks_msec()
	var last := int(_feed_last_ms.get(key, -1000000))
	if now - last < int(cooldown * 1000.0):
		return
	_feed_last_ms[key] = now
	if hud != null and hud.feed != null:
		hud.feed.announce("lance", title, body, color)


func spawn_dust(pos: Vector3, color := Color("#d6c9a8"), amount := 10.0, power := 1.0) -> void:
	if not Settings.effects_enabled():
		return
	Fx.dust(self, pos, color, int(round(amount)), power)


func sfx_play(id: String, vol_db := 0.0, pitch := 1.0) -> void:
	if sfx != null:
		sfx.play(id, vol_db, pitch)


## Defesa com as mãos: a bola foi agarrada pelo goleiro.
func on_gk_catch(p: Player) -> void:
	shake = maxf(shake, 0.18)
	excite(0.9)
	stadium.cheer(0.55)
	sfx_play("hit", -11.0, 1.45)
	spawn_dust(p.global_position, Color("#e2e8f0"), 6.0, 0.8)
	feed_occurrence("gk_catch", "QUE DEFESA!", "O goleiro agarrou e ainda pediu a bola.", Color("#facc15"), 10.0)
	if hud != null:
		hud.flash("DEFESA!", Color("#facc15"), 0.85)


## Bola devolvida ao campo depois da posse.
func on_gk_throw(_p: Player) -> void:
	sfx_play("whoosh", -13.0, 0.92)
	excite(0.45)


## Bola rebatida (rápida demais para segurar).
func on_gk_parry(p: Player) -> void:
	shake = maxf(shake, 0.3)
	excite(0.7)
	sfx_play("hit", -7.0, 1.15)
	spawn_dust(p.global_position, Color("#e2e8f0"), 8.0, 1.0)
	feed_occurrence("gk_parry", "ESPALMOU!", "Defesa de mão aberta, do jeito que o goleiro gosta.", Color("#facc15"), 12.0)


## Hitstop/freeze-frame curto pra dar impacto (congela física ~1-2 frames reais).
func hitstop(sec: float) -> void:
	if sec <= 0.0:
		return
	if _hitstop_until_ms == 0:
		_hitstop_prev_scale = Engine.time_scale
	_hitstop_until_ms = Time.get_ticks_msec() + int(sec * 1000.0)
	Engine.time_scale = 0.0001


func on_kick(p: Player, power: float) -> void:
	stats["kicks"] += 1
	shake = maxf(shake, 0.1 + power * 0.008)
	excite(0.55)
	sfx_play("kick", lerpf(-8.0, 0.0, clampf(power / 16.0, 0.0, 1.0)), 0.85 + power * 0.03)
	spawn_dust(ball.global_position, Color("#dbe7cf"), 6.0, 0.85)
	if p != null and p.is_gk():
		feed_occurrence("gk", "O GOLEIRO ACORDOU!", "Defesa de quem já tinha desistido.", Color("#facc15"), 12.0)
	elif power >= 15.0:
		feed_occurrence("shot", "CHUTAÇO!", "A bola saiu com raiva.", Color("#a3e635"), 8.0)


func on_whiff(_p: Player) -> void:
	shake = maxf(shake, 0.05)
	sfx_play("whoosh", -14.0, 1.15)
	meme_flash("AI... ERROU!")


## Dispara um meme BR aleatório (efêmero, sempre-ligado, não anuncia). Amostrado pra não poluir.
func meme_flash(forced := "") -> void:
	if hud == null:
		return
	if forced != "":
		hud.meme(forced)
		return
	if randf() < 0.4:
		hud.meme(MEMES_BR.pick_random())


func on_tackle(p: Player) -> void:
	stats["tackles"] += 1
	sfx_play("whoosh", -7.0, 0.85)
	spawn_dust(p.global_position + Vector3(0.0, -0.3, 0.0), Color("#dbe7cf"), 8.0, 1.0)
	meme_flash()


func on_hit(attacker: Player, target: Player, power: float) -> void:
	stats["hits"] += 1
	shake = maxf(shake, 0.45)
	excite(0.8)
	sfx_play("hit", -3.0, 0.9 + randf() * 0.25)
	spawn_dust(target.global_position, Color("#f2e6c9"), 12.0, 1.2)
	if power >= 80.0:
		feed_occurrence("brawl_hit", "ISSO FOI UM CARRINHO?", "O árbitro preferiu não opinar.", Color("#ef4444"), 9.0)
	else:
		feed_occurrence("hit", "QUE PANCADA!", "Alguém vai sentir isso amanhã.", Color("#fbbf24"), 6.0)
	# pancada: feedback extra, machucado, cartão e ambulância
	if hud != null:
		hud.flash("PANCADA!", Color("#fde68a"), 0.5)
	meme_flash("PANCADA!" if randf() < 0.5 else "")
	apply_injury(target, power)
	# entrada dura / excesso de força -> cartão amarelo
	if power >= 55.0 or brawl:
		give_card(attacker)
	# KO longo -> ambulância (reanima ao acabar o stun)
	if target.stun_left >= 0.85:
		ambulance(target)


## Chamado pelo jogador quando uma pancada o derruba de verdade.
func on_big_fall(p: Player, power: float) -> void:
	stats["falls"] += 1
	shake = maxf(shake, 0.3)
	stadium.cheer(0.45)
	if power >= 70.0:
		var who := Cfg.TEAM_A_NAME if p.team == 0 else Cfg.TEAM_B_NAME
		feed_occurrence("fall", "QUE QUEDA!", "%s foi parar no outro estado." % who, Color("#e2e8f0"), 8.0)


## Bola na trave (o estádio nomeia as traves como "Post").
func on_post_hit(_pos: Vector3) -> void:
	shake = maxf(shake, 0.5)
	excite(0.85)
	stadium.cheer(0.7)
	sfx_play("bounce", -4.0, 1.35)
	feed_occurrence("post", "NA TRAVE!", "A bola ouviu o barulho antes de todo mundo.", Color("#fde68a"), 6.0)


## Cartão amarelo: suspensão curta. 2º amarelo = vermelho (suspensão longa). NÃO remove o jogador.
func give_card(p: Player) -> void:
	if p == null:
		return
	p.cards += 1
	stats["cards"] += 1
	p.stun(1.5 if p.cards >= 2 else 0.8)
	if hud == null:
		return
	if p.cards >= 2:
		hud.flash("CARTÃO VERMELHO!", Color("#ef4444"), 1.2)
		hud.meme("EXPULSO!")
	else:
		hud.flash("CARTÃO AMARELO!", Color("#facc15"), 1.0)
		hud.meme("FALTA!")


## Machucado leve. NÃO quebra física; reverte sozinho.
func apply_injury(p: Player, power: float) -> void:
	if p == null or power < 30.0:
		return
	p.injure(3.0)
	# dropa uma bandagem no local (pickup pra curar)
	spawn_bandage(p.global_position + Vector3(0.0, 0.6, 0.0))


## Pickup de bandagem (Area3D); tocar = curar. Sem quebrar física nem players.size().
func spawn_bandage(pos: Vector3) -> void:
	var a := Area3D.new()
	a.name = "Bandage"
	a.collision_layer = 0
	a.collision_mask = 2
	a.monitorable = false
	var mesh := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.35, 0.12, 0.35)
	mesh.mesh = bm
	var m := StandardMaterial3D.new()
	m.albedo_color = Color("#4ade80")
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mesh.material_override = m
	a.add_child(mesh)
	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(0.5, 0.5, 0.5)
	col.shape = bs
	a.add_child(col)
	add_child(a)
	a.global_position = pos
	a.body_entered.connect(func(b: Node3D) -> void:
		if b is Player and is_instance_valid(b):
			bandage(b)
			a.queue_free()
	)


## Bandagem/curativo (chamável por pickup/ambulância/evento).
func bandage(p: Player) -> void:
	if p == null:
		return
	p.bandage()
	stats["bandages"] += 1
	if hud != null:
		hud.meme("BANDAGEM!")


func apply_bandage_timer(p: Player, seconds: float) -> void:
	if seconds <= 0.0:
		return
	var t := get_tree().create_timer(seconds)
	t.timeout.connect(func() -> void:
		if is_instance_valid(p):
			if p.has_modifier("injury"):
				stats["bandages"] += 1
			p.bandage()
	)


## Ambulância-lite: KO longo. Sinaliza + conta; reanima ao acabar o stun.
func ambulance(p: Player) -> void:
	stats["ambulance"] += 1
	if hud == null:
		return
	hud.flash("AMBULÂNCIA!", Color("#f8fafc"), 0.8)
	hud.meme("AMBULÂNCIA!")


# ---------------------------------------------------------------- frame

func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		return

	_update_camera(delta)

	# hitstop: restaura time_scale depois do freeze-frame
	if _hitstop_until_ms != 0 and Time.get_ticks_msec() >= _hitstop_until_ms:
		Engine.time_scale = _hitstop_prev_scale
		_hitstop_until_ms = 0
	if shake > 0.01:
		shake = move_toward(shake, 0.0, delta * 2.6)
		var amp: float = shake * 0.32 * Settings.shake_scale()
		cam.global_position += Vector3(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0), 0.0) * amp
	else:
		shake = 0.0
	if debug != null:
		debug.visible = debug_enabled

	_excite = move_toward(_excite, 0.3, delta * 0.45)
	sfx.set_intensity(_excite)
	stadium.set_scoreboard_visible(match_state != "menu")

	if (smoke or smoke_campo) and not _finishing:
		_smoke_tick(delta)
	if smoke_ritmo and not _finishing:
		_ritmo_tick(delta)

	# captura de gol: força um gol para fotografar comemoração + torcida
	if _shot_camera == 3 and not _shot_goal_done and Time.get_ticks_msec() - _start_ms > 2400 and match_state == "play":
		_shot_goal_done = true
		stadium.cheer(1.0)
		_on_goal(0)

	if _shot and not _shot_done and Time.get_ticks_msec() - _start_ms > _shot_at:
		_shot_done = true
		_save_shot()


## Captura de desenvolvimento: força um combo de eventos e o letreiro no céu.
func _shot_prepare_events() -> void:
	await get_tree().process_frame
	events.combo_chance = 1.0
	events.warn_time = 0.2
	events.duration_override = 14.0
	events._queue_new()
	events._activate()


## Captura de desenvolvimento: bola mansa chegando no goleiro do time azul.
func _shot_prepare_catch() -> void:
	await get_tree().physics_frame
	_reset_positions()
	match_state = "play"
	ball.freeze = false
	var gk: Player = null
	for p in players:
		if p.is_gk() and p.team == 0:
			gk = p
			break
	if gk == null:
		return
	var own_x := -Cfg.field_half * gk.goal_dir
	ball.global_position = Vector3(own_x + gk.goal_dir * 1.6, 1.15, 0.0)
	ball.linear_velocity = Vector3(-gk.goal_dir * 3.0, 0.0, 0.0)
	ball.angular_velocity = Vector3.ZERO
	gk.face_dir = Vector3(gk.goal_dir, 0.0, 0.0)
	# aproxima a câmera para o close da defesa
	await get_tree().create_timer(0.7).timeout
	_shot_focus = Vector3(gk.global_position.x, 0.0, 0.0)
	cam.size = 11.0


## Cartões de exemplo para revisar o EventFeed sem esperar um evento real.
func _demo_feed() -> void:
	await get_tree().process_frame
	if hud.feed == null:
		return
	hud.feed.announce("evento", "GRAMADO ENSABOADO", "A organização encerou o campo. Boa sorte para ficar em pé.", Color("#a3e635"))
	await get_tree().create_timer(0.25).timeout
	hud.feed.announce("caos", "BRIGA GENERALIZADA", "Ninguém sabe mais quem está no próprio time!", Color("#ef4444"))
	await get_tree().create_timer(0.25).timeout
	hud.feed.announce("lance", "NA TRAVE!", "A bola ouviu o barulho antes de todo mundo.", Color("#fde68a"))


## Grava quadros soltos em .preview/frames para montar o GIF do README.
func _capture_sequence() -> void:
	var dir := ProjectSettings.globalize_path("res://.preview/frames")
	DirAccess.make_dir_recursive_absolute(dir)
	# espera o jogo começar: o GIF mostra jogada, não a contagem regressiva
	while match_state != "play":
		await get_tree().process_frame
	await get_tree().create_timer(0.8).timeout
	for i in 40:
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		img.save_png("%s/f%03d.png" % [dir, i])
		await get_tree().create_timer(0.08).timeout
	print("[SHOT] sequência salva em .preview/frames (40 quadros)")
	_finish_and_quit(0)


func _save_shot() -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var dir := ProjectSettings.globalize_path("res://.preview")
	DirAccess.make_dir_recursive_absolute(dir)
	img.save_png(dir + "/preview.png")
	print("[SHOT] ball=%s p0=%s rot0=%s p1=%s rot1=%s" % [
		ball.global_position, players[0].global_position, players[0].global_rotation,
		players[1].global_position, players[1].global_rotation
	])
	print("[SHOT] salvo em .preview/preview.png (%d jogadores, campo %.0fm)" % [players.size(), Cfg.field_half * 2.0])
	_finish_and_quit(0)


# ---------------------------------------------- instrumentação de ritmo

## `--smoke-ritmo`: 20 s de bola rolando em cada modo, bots dos dois lados e
## NENHUM evento, para medir o gameplay básico (é o que sobra quando o caos sai
## de cena). Não é teste de aprovação: imprime números para orientar ajustes.
func _rit_prepare() -> void:
	events.enabled = false
	for p in players:
		p.is_human = false
		p.brain = BotBrain.new("gk" if p.is_gk() else "field", Vector2(p.home_pos.x, p.home_pos.z))
	_rit_reset()


func _rit_reset() -> void:
	_rit_t = 0.0
	_rit_frames = 0
	_rit_ps_sum = 0.0
	_rit_ps_max = 0.0
	_rit_bs_sum = 0.0
	_rit_bs_max = 0.0
	_rit_crowd_sum = 0.0
	_rit_crowd_max = 0.0
	_rit_space_sum = 0.0
	_rit_sw_last = _rit_switches


func _ritmo_tick(delta: float) -> void:
	if match_state != "play":
		return
	_rit_t += delta

	var psum := 0.0
	var field_n := 0
	for p in players:
		var v := p.linear_velocity
		var sp := Vector2(v.x, v.z).length()
		_rit_ps_max = maxf(_rit_ps_max, sp)
		if not p.is_gk():
			psum += sp
			field_n += 1
	_rit_ps_sum += psum / maxf(float(field_n), 1.0)
	_rit_frames += 1

	var bsp := ball.linear_velocity.length()
	_rit_bs_sum += bsp
	_rit_bs_max = maxf(_rit_bs_max, bsp)

	# quantos jogadores de linha estão na mesma região da bola (amontoado)
	var near := 0
	for p in players:
		if not p.is_gk() and p.global_position.distance_to(ball.global_position) < 4.0:
			near += 1
	_rit_crowd_sum += float(near)
	_rit_crowd_max = maxf(_rit_crowd_max, float(near))
	_rit_space_sum += _mean_teammate_spacing()

	if _rit_t >= 20.0:
		_rit_report()


## Distância média até o companheiro mais próximo (espaçamento entre linhas).
func _mean_teammate_spacing() -> float:
	var total := 0.0
	var count := 0
	for p in players:
		if p.is_gk():
			continue
		var best := INF
		for q in players:
			if q == p or q.team != p.team or q.is_gk():
				continue
			best = minf(best, p.global_position.distance_to(q.global_position))
		if best < INF:
			total += best
			count += 1
	return total / maxf(float(count), 1.0)


func _rit_report() -> void:
	var frames := maxf(float(_rit_frames), 1.0)
	var label := "CAMPO TODO (5x5)" if _rit_pass == 1 else "1 x BOT (arcade 21 m)"
	print("[RITMO] %s — %.0f s de bola rolando, sem eventos" % [label, _rit_t])
	print("[RITMO] jogador de linha: média %.2f m/s | pico %.2f m/s" % [_rit_ps_sum / frames, _rit_ps_max])
	print("[RITMO] bola: média %.2f m/s | pico %.2f m/s (teto %.2f)" % [
		_rit_bs_sum / frames, _rit_bs_max, Pace.ball_ceiling()
	])
	print("[RITMO] disputa: %.1f jogadores a <4 m da bola (pico %d)" % [
		_rit_crowd_sum / frames, int(_rit_crowd_max)
	])
	if _rit_space_sum > 0.0:
		print("[RITMO] espaçamento médio entre companheiros: %.1f m" % (_rit_space_sum / frames))
	print("[RITMO] trocas de jogador: %d" % (_rit_switches - _rit_sw_last))
	print("[RITMO] chutes=%d carrinhos=%d pancadas=%d gols=%d" % [
		stats["kicks"], stats["tackles"], stats["hits"], stats["goals"]
	])

	_rit_pass += 1
	if _rit_pass >= 2:
		print("[RITMO] RESULTADO: medido")
		_finish_and_quit(0)
		return
	start_match(MODE_FIELD)
	_rit_prepare()


# ---------------------------------------------------------------- smoke test

func _smoke_tick(delta: float) -> void:
	_smoke_t += delta
	_ball_z_peak = maxf(_ball_z_peak, absf(ball.global_position.z))

	# o jogador precisa conseguir ficar de pé: mede a fração de tempo ereto
	_sample_t += delta
	if _sample_t > 0.25:
		_sample_t = 0.0
		var up: Vector3 = players[0].global_transform.basis.y
		var tilt := absf(atan2(up.x, up.y))
		_upright_samples += 1
		if tilt < 0.7:
			_upright_ok += 1

	if _smoke_stage == 0 and _smoke_t > _smoke_goal_at and match_state == "play":
		_smoke_stage = 1
		# bola nasce já dentro da boca do gol: teste determinístico, sem depender
		# de goleiro/defensor conseguindo interceptar o arremesso. A posse do
		# goleiro (comum com a bola mais lenta) também não sobrevive ao lance.
		ball.reset_hold()
		ball.freeze = false
		ball.global_position = Vector3(-Cfg.field_half - 0.12, 1.0, 0.0)
		ball.linear_velocity = Vector3.ZERO
		print("[SMOKE] arremesso de teste no gol esquerdo")
	elif _smoke_stage == 1 and _smoke_t > _smoke_check_at:
		_smoke_stage = 2
		if score[1] < 1:
			_smoke_ok = false
			printerr("[SMOKE] FALHA: gol nao detectado")
		else:
			print("[SMOKE] deteccao de gol OK (placar %d x %d)" % [score[0], score[1]])
	elif _smoke_t > _smoke_end and not _smoke_finalizing:
		_smoke_finalizing = true
		if smoke_campo:
			_smoke_finish_campo()
		else:
			_smoke_finish()


## As marcações do gramado são geometria: o círculo central precisa estar
## deitado no plano XZ (um TorusMesh torcido em X vira um arco em pé).
func _check_center_circle() -> void:
	var circle: MeshInstance3D = stadium.center_circle
	var ok := circle != null \
		and absf(circle.rotation.x) < 0.001 \
		and absf(circle.rotation.z) < 0.001 \
		and circle.global_position.y > 0.0 \
		and circle.global_position.y < 0.1
	if ok:
		print("[SMOKE] círculo central deitado no gramado")
	else:
		_smoke_ok = false
		printerr("[SMOKE] FALHA: círculo central fora do plano do campo")


## Cenário determinístico de defesa: bola mansa chegando no goleiro tem de ser
## agarrada, acompanhar as mãos e voltar ao campo sozinha depois da posse.
func _smoke_check_goalkeeper() -> void:
	var gk: Player = null
	var other_gk: Player = null
	for p in players:
		if p.is_gk():
			if p.team == 0:
				gk = p
			else:
				other_gk = p
	if gk == null:
		_smoke_ok = false
		printerr("[SMOKE] FALHA: goleiro do time 0 não encontrado")
		return

	# cenário limpo: todo mundo na vaga (o teste roda no meio de uma partida e o
	# goleiro pode ter sido empurrado para dentro da rede pelo lance anterior)
	_reset_positions()
	match_state = "play"
	for p in players:
		p.freeze = false
	ball.reset_hold()
	ball.freeze = false

	var own_x := -Cfg.field_half * gk.goal_dir
	var start_x := own_x + gk.goal_dir * 2.4
	ball.global_position = Vector3(start_x, 0.9, 0.0)
	ball.linear_velocity = Vector3(-gk.goal_dir * 6.5, 0.0, 0.0)
	ball.angular_velocity = Vector3.ZERO
	# o goleiro encara a bola: as mãos ficam no caminho da trajetória
	gk.face_dir = Vector3(ball.global_position.x - gk.global_position.x, 0.0, 0.0).normalized()

	var frames := 0
	while not ball.is_held() and frames < 120:
		frames += 1
		await get_tree().physics_frame
	if not ball.is_held():
		_smoke_ok = false
		printerr("[SMOKE] FALHA: goleiro não agarrou uma bola defensável (captures=%d)" % ball.captures)
		return
	print("[SMOKE] goleiro agarrou a bola em %d frames" % frames)

	# dois goleiros não podem segurar a mesma bola
	if other_gk != null and ball.try_capture(other_gk):
		_smoke_ok = false
		printerr("[SMOKE] FALHA: segunda captura aceita com a bola já presa")

	# a bola presa acompanha as mãos do goleiro
	await get_tree().physics_frame
	var hand_d := ball.global_position.distance_to(gk.hands_position())
	if hand_d > 1.0:
		_smoke_ok = false
		printerr("[SMOKE] FALHA: bola presa não acompanha as mãos do goleiro (d=%.2f)" % hand_d)

	# e é devolvida sozinha, para o campo, dentro do tempo de posse
	var waited := 0.0
	while ball.is_held() and waited < 4.0:
		waited += get_physics_process_delta_time()
		await get_tree().physics_frame
	if ball.is_held():
		_smoke_ok = false
		printerr("[SMOKE] FALHA: goleiro ficou com a bola indefinidamente")
	else:
		var v := ball.linear_velocity
		if v.x * gk.goal_dir <= 0.5:
			_smoke_ok = false
			printerr("[SMOKE] FALHA: goleiro devolveu a bola para o próprio gol")
		print("[SMOKE] goleiro devolveu a bola em %.2fs (v=%s)" % [waited, v])

	# goleiro organizado: com a bola no meio-campo ele não sai da área para
	# perseguir a jogada (o alvo dele fica a no máximo 1,3 m da linha)
	ball.reset_hold()
	ball.global_position = Vector3(0.0, 0.5, 0.0)
	ball.linear_velocity = Vector3.ZERO
	var gk_home := -Cfg.field_half * gk.goal_dir
	var gk_worst := 0.0
	# pausa os eventos para o letreiro do céu não ser reaberto no meio da
	# medição (o check do letreiro roda logo depois e exige a tela limpa)
	var ev_enabled: bool = events.enabled
	events.enabled = false
	for i in 90:
		await get_tree().physics_frame
		gk_worst = maxf(gk_worst, absf(gk.global_position.x - gk_home))
	events.enabled = ev_enabled
	if gk_worst > 4.0:
		_smoke_ok = false
		printerr("[SMOKE] FALHA: goleiro abandonou a área (%.1f m da linha)" % gk_worst)
	else:
		print("[SMOKE] goleiro fica na área com a bola no meio (máx %.1f m da linha)" % gk_worst)

	# kickoff/reinício limpam a posse
	ball.try_capture(gk)
	_reset_positions()
	if ball.is_held():
		_smoke_ok = false
		printerr("[SMOKE] FALHA: reinício deixou a bola presa nas mãos")


## O letreiro de eventos precisa existir, ficar acima do campo e sumir na limpeza.
func _smoke_check_sky() -> void:
	sky.show_active("TESTE DO CÉU", 5.0, 0.5, Color("#facc15"))
	# o letreiro é o nó "Board" (o SkyEvents é só o contêiner na origem)
	var board := sky.get_node_or_null("Board") as Node3D
	var ok := false
	var tries := 0
	while not ok and tries < 60:
		tries += 1
		await get_tree().process_frame
		ok = sky.visible and board != null and board.global_position.y > 2.0
	sky.clear()
	# o fade é por tempo de processo: espera até 60 frames para ele terminar
	var fade_frames := 0
	while sky.visible and fade_frames < 60:
		fade_frames += 1
		await get_tree().process_frame
	ok = ok and not sky.visible
	if ok:
		print("[SMOKE] letreiro de eventos no céu aparece e limpa")
	else:
		_smoke_ok = false
		printerr("[SMOKE] FALHA: letreiro do céu não aparece/limpa")


func _smoke_finish() -> void:
	print("[SMOKE] eventos disparados: ", events.fired_ids.keys())
	_check_center_circle()

	for id in events.all_ids():
		if not events.fired_ids.has(id):
			_smoke_ok = false
			printerr("[SMOKE] FALHA: evento nao disparado: ", id)

	for p in players:
		var pos := p.global_position
		if absf(pos.x) > 30.0 or pos.y < -2.0 or pos.y > 25.0:
			_smoke_ok = false
			printerr("[SMOKE] FALHA: jogador fora dos limites: ", pos)
	if absf(ball.global_position.x) > 40.0 or ball.global_position.y < -2.0 or ball.global_position.y > 30.0:
		_smoke_ok = false
		printerr("[SMOKE] FALHA: bola fora dos limites: ", ball.global_position)
	if stats["kicks"] <= 0:
		_smoke_ok = false
		printerr("[SMOKE] FALHA: nenhum chute registrado")

	var ratio := 1.0
	if _upright_samples > 0:
		ratio = float(_upright_ok) / float(_upright_samples)
	if ratio < 0.55:
		_smoke_ok = false
		printerr("[SMOKE] FALHA: jogador deitado demais (ereto %.0f%%) " % (ratio * 100.0))
	print("[SMOKE] tempo ereto do jogador: %.0f%%" % (ratio * 100.0))

	# o arcade tem de continuar 2.5D: nada de profundidade vazando para o modo curto
	if Cfg.is_two_dimensional():
		_smoke_ok = false
		printerr("[SMOKE] FALHA: arcade não deveria ter profundidade")
	for p in players:
		if p.field_mode:
			_smoke_ok = false
			printerr("[SMOKE] FALHA: jogador em modo 2D no arcade")

	# tempo sem controle: cambaleio conta, mas ninguém pode viver caído
	var uncontrolled := 0.0
	var worst_falls := 0
	for p in players:
		uncontrolled = maxf(uncontrolled, p.uncontrolled_time)
		worst_falls = maxi(worst_falls, p.falls)
	var lost := uncontrolled / maxf(_smoke_t, 0.001)
	if lost > 0.55:
		_smoke_ok = false
		printerr("[SMOKE] FALHA: tempo sem controle alto demais (%.0f%%)" % (lost * 100.0))
	print("[SMOKE] tempo sem controle: %.0f%% | quedas=%d (pior jogador: %d)" % [lost * 100.0, stats["falls"], worst_falls])

	print("[SMOKE] placar=%d x %d chutes=%d carrinhos=%d pancadas=%d gols=%d" % [
		score[0], score[1], stats["kicks"], stats["tackles"], stats["hits"], stats["goals"]
	])
	print("[SMOKE] RESULTADO: %s" % ("OK" if _smoke_ok else "FALHOU"))
	_finish_and_quit(0 if _smoke_ok else 1)


func _smoke_finish_campo() -> void:
	await _smoke_check_goalkeeper()
	await _smoke_check_sky()
	_check_center_circle()

	var gks := 0
	var field_team := 0
	for p in players:
		if p.is_gk():
			gks += 1
		else:
			field_team += 1
		var pos := p.global_position
		if absf(pos.x) > Cfg.field_half + 4.0 or pos.y < -2.0 or pos.y > 25.0 \
				or absf(pos.z) > Cfg.field_half_z + 4.0:
			_smoke_ok = false
			printerr("[SMOKE] FALHA: jogador fora dos limites: ", p.name, " ", pos)

	print("[SMOKE] jogadores: %d (goleiros: %d) | chutes=%d | gols=%d | eventos=%s" % [
		players.size(), gks, stats["kicks"], stats["goals"], events.fired_ids.keys()
	])
	if players.size() != 10 or gks != 2:
		_smoke_ok = false
		printerr("[SMOKE] FALHA: esperava 10 jogadores (2 goleiros)")
	if field_team != 8:
		_smoke_ok = false
		printerr("[SMOKE] FALHA: esperava 8 jogadores de linha")
	if stats["kicks"] <= 0:
		_smoke_ok = false
		printerr("[SMOKE] FALHA: nenhum chute registrado")
	if stats["goals"] <= 0:
		_smoke_ok = false
		printerr("[SMOKE] FALHA: nenhum gol no campo todo")
	if events.fired_ids.is_empty():
		_smoke_ok = false
		printerr("[SMOKE] FALHA: nenhum evento disparado com 10 jogadores")
	if absf(ball.global_position.x) > Cfg.field_half + 4.0:
		_smoke_ok = false
		printerr("[SMOKE] FALHA: bola fora dos limites: ", ball.global_position)

	# ------------------------- o 5x5 é um campo bidimensional de verdade
	if not Cfg.is_two_dimensional() or Cfg.field_half_z < 4.0:
		_smoke_ok = false
		printerr("[SMOKE] FALHA: 5x5 deveria ter largura jogável")
	if cam.projection != Camera3D.PROJECTION_ORTHOGONAL:
		_smoke_ok = false
		printerr("[SMOKE] FALHA: câmera do 5x5 não é ortográfica")
	if cam.size < 12.0 or cam.size > 30.0:
		_smoke_ok = false
		printerr("[SMOKE] FALHA: enquadramento isométrico fora do razoável (size %.1f)" % cam.size)
	if _ball_z_peak < 0.5:
		_smoke_ok = false
		printerr("[SMOKE] FALHA: bola não se moveu em profundidade (|z| máx %.2f)" % _ball_z_peak)
	var spread := {}
	for p in players:
		spread[snappedf(p.home_pos.z, 0.5)] = true
	if spread.size() < 3:
		_smoke_ok = false
		printerr("[SMOKE] FALHA: formação sem profundidade (%d faixas em Z)" % spread.size())
	print("[SMOKE] 5x5: largura=%.1fm | bola em Z máx=%.1f | faixas de formação=%d | câmera=iso %.1f" % [
		Cfg.field_half_z * 2.0, _ball_z_peak, spread.size(), cam.size
	])

	print("[SMOKE] tempo ereto (amostra): %.0f%%" % (float(_upright_ok) / maxf(float(_upright_samples), 1.0) * 100.0))
	print("[SMOKE] placar=%d x %d" % [score[0], score[1]])
	print("[SMOKE] RESULTADO: %s" % ("OK" if _smoke_ok else "FALHOU"))
	_finish_and_quit(0 if _smoke_ok else 1)


# ---------------------------------------------------------------- encerramento

func _quit_game() -> void:
	_shutdown_audio()
	get_tree().quit(0)


## Solta os streams antes de sair: sem isso o AudioServer mantem
## AudioStreamWAV/AudioStreamPlaybackWAV vivos e o Godot reporta vazamento.
func _shutdown_audio() -> void:
	if sfx != null:
		sfx.shutdown()


## Encerra o audio, deixa o AudioServer reciclar os playbacks e só então sai.
## Sem essa pequena espera o Godot reporta AudioStreamPlaybackWAV vivos ao fechar.
func _finish_and_quit(code: int) -> void:
	if _finishing:
		return
	_finishing = true
	_shutdown_audio()
	await get_tree().create_timer(0.25, true, false, true).timeout
	_shutdown_audio()
	get_tree().quit(code)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		_shutdown_audio()
		get_tree().quit(0)


# ---------------------------------------------------------------- smoke de física

func _fis_check(cond: bool, label: String) -> bool:
	if cond:
		print("[SMOKE-FISICA] ok: %s" % label)
	else:
		printerr("[SMOKE-FISICA] FALHA: %s" % label)
	return cond


## Valida os três níveis de impacto, o teto de stun e a levantada física usando
## um boneco isolado (fora de `players`), sem depender de sorte da partida.
func _run_physics_smoke() -> void:
	Engine.time_scale = 2.0
	var ok := true

	var p := Player.new()
	p.name = "TestDummy"
	add_child(p)
	p.setup(self, 0, false, "field")
	p.home_pos = Vector3(0.0, 0.0, 0.0)
	p.set_field_mode(false)
	p.brain = null
	p.global_position = Vector3(0.0, 2.0, 0.0)
	await get_tree().physics_frame
	await get_tree().physics_frame

	p.impact(10.0)
	ok = _fis_check(p.stance == Player.Stance.WOBBLE, "impacto leve vira cambaleio") and ok
	p.impact(30.0)
	ok = _fis_check(p.stance == Player.Stance.OFF_BALANCE, "impacto médio vira desequilíbrio") and ok
	p.impact(80.0)
	ok = _fis_check(p.stance == Player.Stance.DOWN, "impacto forte vira queda completa") and ok
	ok = _fis_check(p.stun_left <= Player.MAX_DOWN_TIME, "stun respeita o teto de %.2fs" % Player.MAX_DOWN_TIME) and ok

	# espera o teto de queda inteiro (o timer respeita Engine.time_scale)
	await get_tree().create_timer(Player.MAX_DOWN_TIME + 0.5).timeout
	ok = _fis_check(p.stance != Player.Stance.DOWN, "ninguém fica caído para sempre") and ok

	# recuperação de orientação: deitado de lado precisa voltar sozinho
	p.global_rotation = Vector3(0.0, 0.0, 1.45)
	p.angular_velocity = Vector3.ZERO
	await get_tree().create_timer(1.5).timeout
	ok = _fis_check(p.tilt() < 0.7, "corpo deitado volta a ficar de pé (tilt %.2f)" % p.tilt()) and ok
	print("[SMOKE-FISICA] recuperações de emergência: %d" % p.hard_recoveries)

	# stun pedido por evento também é limitado
	p.stun(9.0)
	ok = _fis_check(p.stun_left <= Player.MAX_DOWN_TIME, "evento não pode prender o jogador") and ok

	# travas de eixo: arcade 2.5D x 5x5 XZ
	p.set_field_mode(true)
	ok = _fis_check(not p.axis_lock_linear_z and not p.axis_lock_angular_x and p.axis_lock_angular_y, "5x5 libera o plano XZ") and ok
	p.set_field_mode(false)
	ok = _fis_check(p.axis_lock_linear_z and p.axis_lock_angular_x, "arcade continua travando a profundidade") and ok

	p.queue_free()
	print("[SMOKE-FISICA] RESULTADO: %s" % ("OK" if ok else "FALHOU"))
	_finish_and_quit(0 if ok else 1)


# ---------------------------------------------------------------- smoke de UI

func _ui_check(cond: bool, label: String) -> bool:
	if cond:
		print("[SMOKE-UI] ok: %s" % label)
	else:
		printerr("[SMOKE-UI] FALHA: %s" % label)
	return cond


## Percorre os fluxos reais de interface e estado da partida, sem depender de teclado
## ou de resultados aleatórios da física.
func _run_ui_smoke() -> void:
	var ok := true

	_open_menu()
	await get_tree().process_frame
	await get_tree().process_frame
	ok = _ui_check(menu.is_open() and menu.current_screen() == "main", "menu principal abre") and ok
	ok = _ui_check(menu.get_viewport().gui_get_focus_owner() != null, "menu principal dá foco ao primeiro botão") and ok

	menu.show_modes()
	await get_tree().process_frame
	ok = _ui_check(menu.current_screen() == "modes", "tela de modos abre") and ok
	menu.back()
	await get_tree().process_frame
	ok = _ui_check(menu.current_screen() == "main", "voltar de modos para o menu") and ok

	for m in [MODE_ARCADE, MODE_LOCAL, MODE_FIELD]:
		start_match(m)
		await get_tree().physics_frame
		await get_tree().physics_frame
		var expected := 10 if m == MODE_FIELD else 2
		ok = _ui_check(players.size() == expected, "modo %d monta %d jogadores" % [m, expected]) and ok
		ok = _ui_check(not menu.is_open(), "modo %d esconde o menu" % m) and ok
		ok = _ui_check(match_state == "countdown" or match_state == "play", "modo %d entra em contagem" % m) and ok
		ok = _ui_check(hud.root.visible, "modo %d mostra o HUD" % m) and ok

	# 5x5 x arcade: profundidade, câmera isométrica e feed de notificações
	start_match(MODE_FIELD)
	await get_tree().physics_frame
	ok = _ui_check(Cfg.is_two_dimensional() and Cfg.field_half_z > 4.0, "5x5 liga a profundidade do campo") and ok
	ok = _ui_check(cam.projection == Camera3D.PROJECTION_ORTHOGONAL and cam.size > 12.0, "5x5 usa câmera isométrica ortográfica") and ok
	ok = _ui_check(players[0].field_mode and not ball.axis_lock_linear_z, "jogador e bola andam no plano XZ") and ok
	ok = _ui_check(hud.feed != null, "feed de notificações existe") and ok
	if hud.feed != null:
		hud.feed.announce("lance", "TESTE DE TRANSMISSÃO", "Se este cartão apareceu, o feed funciona.", Color("#facc15"))
		await get_tree().process_frame
		await get_tree().process_frame
		ok = _ui_check(hud.feed.get_child_count() > 0, "feed cria cartão de notificação") and ok
		hud.feed.clear()
		await get_tree().process_frame
		await get_tree().process_frame
		ok = _ui_check(hud.feed.get_child_count() == 0, "feed é limpo no reinício") and ok

	start_match(MODE_ARCADE)
	await get_tree().physics_frame
	ok = _ui_check(not Cfg.is_two_dimensional() and absf(Cfg.field_half - Cfg.HALF_ARCADE) < 0.01, "arcade volta ao 2.5D") and ok
	ok = _ui_check(not players[0].field_mode and ball.axis_lock_linear_z, "arcade trava a profundidade") and ok
	# cadência vem de Balance e a opção de ritmo multiplica o intervalo
	var gap_scale := Settings.event_gap_scale()
	ok = _ui_check(
		is_equal_approx(events.min_gap, Pace.EVENT_MIN_GAP * gap_scale)
		and is_equal_approx(events.max_gap, Pace.EVENT_MAX_GAP * gap_scale)
		and is_equal_approx(events.warn_time, Pace.EVENT_WARN),
		"cadência de eventos 12-18 s com 2,4 s de aviso"
	) and ok
	# ritmo: os números de balanceamento não podem voltar a disparar sem alguém notar
	ok = _ui_check(
		Player.BASE_SPEED <= 5.0 and Ball.MAX_SPEED <= 16.0
		and Player.TACKLE_SPEED <= 8.5 and Pace.SWITCH_MARGIN >= 2.0
		and Pace.TURBO_SPEED_MULT <= 1.5,
		"ritmo contido (jogador <= 5 m/s, bola <= 16 m/s, troca com histerese)"
	) and ok
	ok = _ui_check(debug != null, "ferramenta de debug disponível") and ok

	start_match(MODE_LOCAL)
	await get_tree().physics_frame
	var prefixes := {}
	for p in players:
		prefixes[p.action_prefix] = true
	ok = _ui_check(prefixes.size() == 2, "modo 2P tem dois esquemas de tecla") and ok

	start_match(MODE_ARCADE)
	await get_tree().physics_frame
	_pause()
	ok = _ui_check(match_state == "paused", "pausa congela o estado") and ok
	ok = _ui_check(menu.current_screen() == "pause", "menu de pausa abre") and ok
	var clock_paused := clock
	await get_tree().physics_frame
	await get_tree().physics_frame
	ok = _ui_check(absf(clock - clock_paused) < 0.001, "relogio para durante a pausa") and ok
	_resume()
	ok = _ui_check(match_state != "paused", "retomada sai da pausa") and ok
	ok = _ui_check(not menu.is_open(), "retomada fecha o menu") and ok

	score[0] = 2
	score[1] = 1
	stats["goals"] = 3
	_end_match()
	await get_tree().process_frame
	ok = _ui_check(match_state == "end", "fim de partida") and ok
	ok = _ui_check(menu.current_screen() == "results", "tela de resultado abre") and ok
	ok = _ui_check(not hud.root.visible, "HUD some no resultado") and ok

	restart()
	await get_tree().physics_frame
	ok = _ui_check(score[0] == 0 and score[1] == 0, "revanche zera o placar") and ok
	ok = _ui_check(hud.root.visible, "revanche devolve o HUD") and ok

	_open_menu()
	await get_tree().process_frame
	ok = _ui_check(menu.current_screen() == "main", "volta ao menu principal") and ok

	menu.show_options("main")
	await get_tree().process_frame
	ok = _ui_check(menu.current_screen() == "options", "tela de opcoes abre") and ok
	menu.back()
	await get_tree().process_frame
	ok = _ui_check(menu.current_screen() == "main", "voltar de opcoes") and ok
	menu.show_controls("main")
	await get_tree().process_frame
	ok = _ui_check(menu.current_screen() == "controls", "tela de controles abre") and ok
	menu.back()
	await get_tree().process_frame

	# persistencia real em disco, devolvendo os valores originais no fim
	var snapshot := {}
	for key in GameSettings.DEFAULTS.keys():
		snapshot[key] = Settings.get_value(key)
	Settings.set_value("audio/master", 0.42)
	Settings.save_settings()
	Settings.load_settings()
	ok = _ui_check(absf(Settings.master_volume() - 0.42) < 0.001, "configuracao persiste no disco") and ok
	for key in snapshot.keys():
		Settings.set_value(key, snapshot[key])
	Settings.save_settings()

	var old_key := Settings.key_for("p1_kick")
	Settings.set_binding("p1_kick", KEY_K)
	ok = _ui_check(Settings.key_for("p1_kick") == KEY_K, "remapear grava a tecla") and ok
	ok = _ui_check(Settings.conflict_for("p1_jump", KEY_K) == "p1_kick", "conflito de tecla e detectado") and ok
	ok = _ui_check(Settings.conflict_for("p1_jump", KEY_ESCAPE) == "PAUSA", "tecla reservada e recusada") and ok
	Settings.set_binding("p1_kick", old_key)

	# controles padrão: WASD para o corpo, ESPAÇO para chutar
	ok = _ui_check(InputMap.has_action("p1_up") and InputMap.has_action("p1_down"), "ações de profundidade existem no InputMap") and ok
	ok = _ui_check(Settings.key_for("p1_left") == KEY_A and Settings.key_for("p1_right") == KEY_D, "A/D movem o jogador 1") and ok
	ok = _ui_check(Settings.key_for("p1_jump") == KEY_W, "PULAR é W") and ok
	ok = _ui_check(Settings.key_for("p1_kick") == KEY_SPACE, "CHUTAR é ESPAÇO") and ok
	ok = _ui_check(Settings.key_for("p1_tackle") == KEY_S, "CARRINHO é S (não SHIFT)") and ok
	ok = _ui_check(Settings.key_for("p1_up") == KEY_UP and Settings.key_for("p1_down") == KEY_DOWN, "profundidade do 5x5 fica nas setas") and ok
	ok = _ui_check(Settings.key_for("p2_left") == KEY_LEFT and Settings.key_for("p2_jump") == KEY_UP and Settings.key_for("p2_tackle") == KEY_CTRL, "controles do jogador 2 preservados") and ok
	ok = _ui_check(Settings.conflict_for("p2_jump", KEY_UP) == "", "profundidade do P1 não conflita com o P2") and ok

	# as opções precisam mudar o jogo, não só ficar salvas
	Settings.set_value("video/ui_scale", 1.15)
	ok = _ui_check(absf(get_window().content_scale_factor - 1.15) < 0.01, "escala da interface é aplicada") and ok
	Settings.set_value("video/ui_scale", 1.0)

	Settings.set_value("audio/sfx", 0.0)
	var sfx_bus := AudioServer.get_bus_index(GameSettings.BUS_SFX)
	ok = _ui_check(AudioServer.is_bus_mute(sfx_bus), "volume zero silencia o bus de efeitos") and ok
	Settings.set_value("audio/sfx", 0.9)

	Settings.set_value("a11y/shake", 0.0)
	ok = _ui_check(absf(Settings.shake_scale()) < 0.001, "tremor pode ser desligado") and ok
	Settings.set_value("a11y/shake", 1.0)

	Settings.set_value("game/match_time", 60.0)
	start_match(MODE_ARCADE)
	await get_tree().physics_frame
	ok = _ui_check(absf(clock - 60.0) < 0.5, "duração da partida vem das opções") and ok
	Settings.set_value("game/match_time", 120.0)

	start_match(MODE_ARCADE)
	await get_tree().physics_frame
	var residual := 0
	for script in events.POOL:
		var ev: GameEvent = script.new(self)
		ev.apply()
		ev.clear()
		for p in players:
			if p.has_modifier(ev.id):
				residual += 1
	ok = _ui_check(residual == 0, "eventos limpam seus modificadores") and ok
	ok = _ui_check(_world_is_clean(), "eventos nao deixam estado global residual") and ok

	# combo: dois eventos ao mesmo tempo, limpos juntos (issue #5)
	events.combo_chance = 1.0
	events.warn_time = 0.05
	events._queue_new()
	ok = _ui_check(events.pending.size() == 2, "combo coloca dois eventos na fila") and ok
	events._activate()
	await get_tree().physics_frame
	ok = _ui_check(events.active.size() == 2, "combo ativa dois eventos ao mesmo tempo") and ok
	events.reset()
	await get_tree().physics_frame
	ok = _ui_check(events.active.is_empty() and _world_is_clean(), "combo é limpo por inteiro") and ok

	# combos não podem juntar eventos que se anulam (bola de borracha + bola de
	# chumbo) nem empilhar o mesmo efeito; sorteia vários e confere todos
	var pairs_ok := true
	events.combo_chance = 1.0
	for i in 12:
		events.reset()
		events._queue_new()
		for a in events.pending:
			for b in events.pending:
				if a != b and b.id in EventManager.INCOMPATIBLE.get(a.id, []):
					pairs_ok = false
					printerr("[SMOKE-UI] combo incompatível: ", a.id, " + ", b.id)
	events.pending.clear()
	events.combo_chance = Settings.event_combo_chance()
	ok = _ui_check(pairs_ok, "combo não junta eventos incompatíveis") and ok

	# migração de configuração antiga (v3): SHIFT vira S, PULAR volta a W e a
	# profundidade vai para as setas, sem apagar remapeamentos nem preferências.
	var backup_data := {}
	for key in GameSettings.DEFAULTS.keys():
		backup_data[key] = Settings.get_value(key)
	var backup_bindings := Settings.bindings.duplicate(true)

	var legacy := ConfigFile.new()
	legacy.set_value("meta", "version", 3)
	legacy.set_value("settings", "audio/master", 0.42)
	legacy.set_value("keys", "p1_jump", KEY_E)
	legacy.set_value("keys", "p1_tackle", KEY_SHIFT)
	legacy.set_value("keys", "p1_up", KEY_W)
	legacy.set_value("keys", "p1_down", KEY_S)
	legacy.set_value("keys", "p1_kick", KEY_K)
	legacy.save(GameSettings.CONFIG_PATH)
	Settings.load_settings()
	ok = _ui_check(Settings.key_for("p1_jump") == KEY_W, "migração devolve PULAR para W") and ok
	ok = _ui_check(Settings.key_for("p1_tackle") == KEY_S, "migração troca SHIFT por S no carrinho") and ok
	ok = _ui_check(Settings.key_for("p1_up") == KEY_UP and Settings.key_for("p1_down") == KEY_DOWN, "migração leva a profundidade para as setas") and ok
	ok = _ui_check(Settings.key_for("p1_kick") == KEY_K, "migração preserva remapeamento intencional") and ok
	ok = _ui_check(absf(Settings.master_volume() - 0.42) < 0.001, "migração não mexe nas outras preferências") and ok

	# devolve as preferências reais de quem está rodando o teste
	for key in backup_data.keys():
		Settings.set_value(key, backup_data[key])
	Settings.bindings = backup_bindings
	Settings.apply_input_map(false, true)
	Settings.save_settings()
	ok = _ui_check(Settings.key_for("p1_jump") == KEY_W, "configuração restaurada depois do teste") and ok

	_shutdown_audio()
	ok = _ui_check(sfx.streams.is_empty(), "audio e liberado no encerramento") and ok

	print("[SMOKE-UI] RESULTADO: %s" % ("OK" if ok else "FALHOU"))
	_finish_and_quit(0 if ok else 1)


func _world_is_clean() -> bool:
	return absf(slope) < 0.001 and not trampoline and not brawl and wind.length() < 0.001
