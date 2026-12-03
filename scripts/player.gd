class_name Player
extends RigidBody3D

## Jogador de física livre (estilo Gang Beasts simplificado):
## o corpo é um RigidBody3D controlado por velocidade + torque, então
## empurrões, tombos e cambaleios saem de graça da simulação.
##
## Movimento: no arcade o Z é travado (2.5D); no 5x5 o corpo anda no plano XZ
## (set_field_mode). O mesmo código atende os dois modos — só as travas mudam.
##
## Reação a pancadas: três níveis em vez de um stun binário.
##   Stance.WOBBLE      cambaleia, mantém o controle (impacto comum)
##   Stance.OFF_BALANCE perde o controle e pode cair de lado (impacto médio)
##   Stance.DOWN        queda completa, curta e com levantada física
## O tempo máximo caído é MAX_DOWN_TIME e existe uma válvula de escape
## (_emergency_recover) para nenhum jogador ficar preso no chão.
##
## Visual modular procedural (uniforme, meias, chuteiras, cabelo, rosto, luvas de
## goleiro) com animação de personalidade: respira, olha em volta e comemora.
## Modificadores de evento são multiplicativos por id, então eventos simultâneos
## não brigam entre si.

const BASE_RADIUS := 0.42
const BASE_TORSO_H := 1.0
const BASE_LEG_LEN := 0.5
const BASE_MASS := 10.0

# ritmo vem de Balance (fonte única); os nomes ficam aqui para o resto do
# arquivo e para os testes continuarem lendo Player.BASE_SPEED etc.
const Pace := preload("res://scripts/balance.gd")
const BASE_SPEED := Pace.PLAYER_SPEED
const JUMP_SPEED := Pace.JUMP_SPEED
const KICK_CD := Pace.KICK_CD
const KICK_RANGE := Pace.KICK_RANGE
const KICK_POWER := Pace.KICK_POWER
const KICK_LIFT := Pace.KICK_LIFT
const TACKLE_CD := Pace.TACKLE_CD
const TACKLE_SPEED := Pace.TACKLE_SPEED
const TACKLE_WINDOW := Pace.TACKLE_WINDOW
const SHOVE_IMPULSE := Pace.SHOVE_IMPULSE

const UPRIGHT_K := 200.0
const UPRIGHT_C := 18.0

## Limiares (em impulso) que decidem o estado depois de uma pancada.
const IMPACT_WOBBLE := Pace.IMPACT_WOBBLE
const IMPACT_OFF_BALANCE := Pace.IMPACT_OFF_BALANCE
## Ninguém fica caído mais que isso: o jogo é comédia, não punição.
const MAX_DOWN_TIME := Pace.MAX_DOWN_TIME

## Tetos de segurança. Eventos mudam o tamanho do colisor no meio de uma disputa;
## sem esses limites, uma sobreposição profunda pode lançar o corpo a quilômetros
## de distância (já aconteceu em teste).
const MAX_SPEED_LIMIT := Pace.MAX_SPEED_LIMIT
const MAX_SPIN_LIMIT := Pace.MAX_SPIN_LIMIT


var game: Node
var team := 0
var is_human := false
var brain: BotBrain

var color_body := Color("#3b82f6")
var goal_dir := 1.0
var facing := 1.0
var variant := 0

## Papel no time: "field" (linha) ou "gk" (goleiro, só no campo todo).
var role := "field"
## Posição de formação no plano XZ. home_pos.z fica 0 no arcade.
var home_pos := Vector3.ZERO
## Direção para onde o corpo está virado no plano XZ (visual e chute).
var face_dir := Vector3(1.0, 0.0, 0.0)
var marker: MeshInstance3D
## Anel no chão sob o jogador controlado: no 5x5 isométrico o anel se lê de
## longe e não cobre a bola nem os efeitos dos eventos, que ficam no ar.
var marker_ring: MeshInstance3D
var cap: MeshInstance3D
var _marker_y := 1.0

## Prefixo das ações no InputMap: "p1" ou "p2". As teclas em si ficam no
## gerenciador central (Settings), então remapear na tela de controles vale aqui.
var action_prefix := "p1"

var modifiers: Dictionary = {}

## Movimento bidimensional ligado? (5x5) — muda as travas de eixo do corpo.
var field_mode := false

# comandos (escritos pelo teclado ou pelo BotBrain)
var input_move := 0.0
var input_move_z := 0.0
var want_jump := false
var want_kick := false
var want_tackle := false
## Goleiro quer agarrar a bola com as mãos neste frame (decidido pelo BotBrain).
var want_catch := false
## Multiplicador do próximo chute. 1,0 para humanos; o cérebro do bot usa menos
## fora da zona de ataque para conduzir a bola em vez de espancá-la.
var kick_power_scale := 1.0
## Bola presa nas mãos (defesa do goleiro). Mantido pela Ball.
var holding_ball := false

# estado de ação
enum Stance { STEADY, WOBBLE, OFF_BALANCE, DOWN }

var grounded := false
var stance := Stance.STEADY
var stance_left := 0.0
## Tempo restante até conseguir se levantar (ver MAX_DOWN_TIME).
var stun_left := 0.0
# métricas de diagnóstico (lidas pelos smoke tests e pela ferramenta de debug)
var falls := 0
var down_time := 0.0
var uncontrolled_time := 0.0
var hard_recoveries := 0
## Cartões recebidos (amarelo/vermelho); métrica de eventos, não altera a física.
var cards := 0
var kick_cd_left := 0.0
var tackle_cd_left := 0.0
var catch_cd_left := 0.0
## Animação curta de defesa (esticada do goleiro).
var _save_t := 0.0
var tackle_window := 0.0
var kick_anim := 0.0

var _built := false
var _cur_h := 0.0
var _cur_r := BASE_RADIUS
var _prev_vy := 0.0
var _jump_latch := false
var _jump_hold := false
## Um chute por toque: precisa soltar o botão pra chutar de novo.
var _kick_latch := false
var _squash := 0.0
var _run_phase := 0.0
var _flail_t := 0.0
var _idle_t := 0.0
var _idle_phase := 0.0
var _celebrate_t := 0.0
## Janela curta após o kickoff sem cambaleio nem "levantada" automática.
var _kickoff_grace := 0.0

var rig: Node3D
var torso_mesh: MeshInstance3D
var shorts_mesh: MeshInstance3D
var shorts_stripe: MeshInstance3D
var collar: MeshInstance3D
var head_root: Node3D
var hair_group: Node3D
var leg_l: Node3D
var leg_r: Node3D
var arm_l: Node3D
var arm_r: Node3D
var leg_mesh_l: MeshInstance3D
var leg_mesh_r: MeshInstance3D
var foot_l: MeshInstance3D
var foot_r: MeshInstance3D
var sole_l: MeshInstance3D
var sole_r: MeshInstance3D
var sock_l: MeshInstance3D
var sock_r: MeshInstance3D
var arm_mesh_l: MeshInstance3D
var arm_mesh_r: MeshInstance3D
var sleeve_l: MeshInstance3D
var sleeve_r: MeshInstance3D
var hand_l: MeshInstance3D
var hand_r: MeshInstance3D
var mouth: MeshInstance3D
var crest: MeshInstance3D
var crest_accent: MeshInstance3D
var sock_band_l: MeshInstance3D
var sock_band_r: MeshInstance3D
var toe_l: MeshInstance3D
var toe_r: MeshInstance3D
var brow_l: MeshInstance3D
var brow_r: MeshInstance3D
var ear_l: MeshInstance3D
var ear_r: MeshInstance3D

var body_shape: CollisionShape3D
var body_box: BoxShape3D
var head_shape: CollisionShape3D
var head_sphere: SphereShape3D


func setup(g: Node, team_id: int, human: bool, role_name := "field") -> void:
	game = g
	team = team_id
	is_human = human
	role = role_name
	color_body = Cfg.TEAM_A_COLOR if team_id == 0 else Cfg.TEAM_B_COLOR
	goal_dir = 1.0 if team_id == 0 else -1.0
	facing = goal_dir
	face_dir = Vector3(goal_dir, 0.0, 0.0)
	_idle_phase = randf() * TAU

	mass = BASE_MASS
	gravity_scale = 1.0
	# nunca dormir: um corpo adormecido ignora torque de equilíbrio e pode
	# congelar no ar depois de um teleporte de kickoff (bug real de física)
	can_sleep = false
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	continuous_cd = true
	contact_monitor = true
	max_contacts_reported = 4
	axis_lock_linear_z = true
	axis_lock_angular_x = true
	axis_lock_angular_y = true
	linear_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	linear_damp = 0.05
	angular_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	angular_damp = 1.2
	collision_layer = 2
	collision_mask = 1 | 2 | 4

	_build_nodes()
	_build_visuals()
	_build_marker()
	_rebuild()
	_built = true

	if not is_human:
		brain = BotBrain.new(role, Vector2(home_pos.x, home_pos.z))


## Liga/desliga o movimento no plano XZ. O arcade continua um jogo 2.5D:
## sem profundidade, o corpo só pode andar e tombar no plano da tela.
func set_field_mode(enabled: bool) -> void:
	field_mode = enabled
	axis_lock_linear_z = not enabled
	axis_lock_angular_x = not enabled
	axis_lock_angular_y = true
	if not enabled:
		var v := linear_velocity
		v.z = 0.0
		linear_velocity = v
		var w := angular_velocity
		w.x = 0.0
		angular_velocity = w
		global_position.z = 0.0


# ---------------------------------------------------------------- construção

func _build_nodes() -> void:
	# caixa em vez de cápsula: base plana = o boneco fica de pé,
	# mas ainda tomba e quica de forma convincente nas pancadas
	body_box = BoxShape3D.new()
	body_box.size = Vector3(BASE_RADIUS * 1.8, BASE_TORSO_H + BASE_LEG_LEN, BASE_RADIUS * 1.25)
	body_shape = CollisionShape3D.new()
	body_shape.shape = body_box
	add_child(body_shape)

	head_sphere = SphereShape3D.new()
	head_sphere.radius = 0.28
	head_shape = CollisionShape3D.new()
	head_shape.shape = head_sphere
	add_child(head_shape)

	rig = Node3D.new()
	add_child(rig)


func _mat(color: Color, rough := 0.9) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	return m


func _build_visuals() -> void:
	# pele e cabelo variam por jogador: o elenco deixa de ser um clone azul
	var skin: Color = Art.SKIN_TONES[variant % Art.SKIN_TONES.size()]
	var hair_col: Color = Art.HAIR_COLORS[(variant * 3) % Art.HAIR_COLORS.size()]
	var team_light := color_body.lightened(0.22)
	var team_dark := color_body.darkened(0.45)

	# ---------------------------------------------------------------- tronco
	torso_mesh = MeshInstance3D.new()
	torso_mesh.material_override = _mat(color_body)
	rig.add_child(torso_mesh)

	shorts_mesh = MeshInstance3D.new()
	shorts_mesh.material_override = _mat(team_dark)
	rig.add_child(shorts_mesh)

	shorts_stripe = MeshInstance3D.new()
	shorts_stripe.material_override = _mat(team_light, 0.7)
	rig.add_child(shorts_stripe)

	collar = MeshInstance3D.new()
	collar.material_override = _mat(team_light, 0.6)
	rig.add_child(collar)

	# ---------------------------------------------------------------- cabeça
	head_root = Node3D.new()
	rig.add_child(head_root)

	var head_mesh := MeshInstance3D.new()
	var hs := SphereMesh.new()
	hs.radius = 0.30
	hs.height = 0.60
	hs.radial_segments = 16
	hs.rings = 9
	head_mesh.mesh = hs
	head_mesh.material_override = _mat(skin)
	head_root.add_child(head_mesh)

	var ear_mat := _mat(skin.darkened(0.08))
	ear_l = MeshInstance3D.new()
	ear_r = MeshInstance3D.new()
	for ear in [ear_l, ear_r]:
		var es := SphereMesh.new()
		es.radius = 0.07
		es.height = 0.14
		es.radial_segments = 8
		es.rings = 5
		ear.mesh = es
		ear.material_override = ear_mat
		head_root.add_child(ear)

	var eye_mat := _mat(Color("#1b1b22"), 0.3)
	var sclera_mat := _mat(Color("#fbf8f1"), 0.45)
	for sx in [-1.0, 1.0]:
		# esclera + pupila: o olhar fica legível de longe
		var sclera := MeshInstance3D.new()
		var ss := SphereMesh.new()
		ss.radius = 0.075
		ss.height = 0.15
		ss.radial_segments = 10
		ss.rings = 5
		sclera.mesh = ss
		sclera.position = Vector3(0.105 * sx, 0.05, 0.232)
		sclera.scale = Vector3(1.0, 1.05, 0.7)
		sclera.material_override = sclera_mat
		head_root.add_child(sclera)

		var eye := MeshInstance3D.new()
		var es := SphereMesh.new()
		es.radius = 0.045
		es.height = 0.09
		es.radial_segments = 8
		es.rings = 4
		eye.mesh = es
		eye.position = Vector3(0.105 * sx, 0.05, 0.268)
		eye.material_override = eye_mat
		head_root.add_child(eye)

		# sobrancelha: dá personalidade sem custo
		var brow := MeshInstance3D.new()
		var bs := BoxMesh.new()
		bs.size = Vector3(0.11, 0.022, 0.03)
		brow.mesh = bs
		brow.position = Vector3(0.105 * sx, 0.135, 0.262)
		brow.rotation.z = -0.16 * sx
		brow.material_override = _mat(hair_col.darkened(0.15), 0.8)
		head_root.add_child(brow)
		if sx < 0.0:
			brow_l = brow
		else:
			brow_r = brow

	# escudo do time no peito (identidade fictícia, nada de marca real)
	crest = MeshInstance3D.new()
	var crest_box := BoxMesh.new()
	crest_box.size = Vector3(0.19, 0.23, 0.03)
	crest.mesh = crest_box
	crest.material_override = _mat(Color("#f7f3e6"), 0.55)
	rig.add_child(crest)

	crest_accent = MeshInstance3D.new()
	var acc_box := BoxMesh.new()
	acc_box.size = Vector3(0.075, 0.15, 0.02)
	crest_accent.mesh = acc_box
	crest_accent.material_override = _mat(color_body.darkened(0.12), 0.55)
	rig.add_child(crest_accent)

	var nose := MeshInstance3D.new()
	var ns := SphereMesh.new()
	ns.radius = 0.06
	ns.height = 0.12
	ns.radial_segments = 8
	ns.rings = 4
	nose.mesh = ns
	nose.position = Vector3(0.0, -0.015, 0.285)
	nose.material_override = _mat(Color("#e0a87e"))
	head_root.add_child(nose)

	mouth = MeshInstance3D.new()
	var mos := BoxMesh.new()
	mos.size = Vector3(0.11, 0.028, 0.02)
	mouth.mesh = mos
	mouth.position = Vector3(0.0, -0.10, 0.278)
	mouth.material_override = _mat(Color("#7f1d1d"), 0.6)
	head_root.add_child(mouth)

	# cabelo por variante: todos os bonecos não parecem clones
	hair_group = Node3D.new()
	head_root.add_child(hair_group)
	_build_hair()

	# boné do goleiro
	cap = MeshInstance3D.new()
	var capm := BoxMesh.new()
	capm.size = Vector3(0.44, 0.10, 0.44)
	cap.mesh = capm
	cap.position = Vector3(0.0, 0.27, 0.03)
	cap.material_override = _mat(Color("#facc15"), 0.6)
	cap.visible = false
	head_root.add_child(cap)

	# ---------------------------------------------------------------- pernas
	leg_l = Node3D.new()
	leg_r = Node3D.new()
	rig.add_child(leg_l)
	rig.add_child(leg_r)

	leg_mesh_l = MeshInstance3D.new()
	leg_mesh_r = MeshInstance3D.new()
	for mi in [leg_mesh_l, leg_mesh_r]:
		mi.material_override = _mat(skin)
		(leg_l if mi == leg_mesh_l else leg_r).add_child(mi)

	sock_l = MeshInstance3D.new()
	sock_r = MeshInstance3D.new()
	for sock in [sock_l, sock_r]:
		sock.material_override = _mat(color_body, 0.85)
		(leg_l if sock == sock_l else leg_r).add_child(sock)

	foot_l = MeshInstance3D.new()
	foot_r = MeshInstance3D.new()
	sole_l = MeshInstance3D.new()
	sole_r = MeshInstance3D.new()
	for foot in [foot_l, foot_r]:
		foot.material_override = _mat(Color("#101827"), 0.5)
		(leg_l if foot == foot_l else leg_r).add_child(foot)
	for sole in [sole_l, sole_r]:
		sole.material_override = _mat(Color("#f8fafc"), 0.4)
		(leg_l if sole == sole_l else leg_r).add_child(sole)

	# biqueira clara e faixa da meia: detalhes que dão acabamento ao uniforme
	toe_l = MeshInstance3D.new()
	toe_r = MeshInstance3D.new()
	for toe in [toe_l, toe_r]:
		toe.material_override = _mat(Color("#f1ede1"), 0.55)
		(leg_l if toe == toe_l else leg_r).add_child(toe)

	sock_band_l = MeshInstance3D.new()
	sock_band_r = MeshInstance3D.new()
	for band in [sock_band_l, sock_band_r]:
		band.material_override = _mat(color_body.lightened(0.55), 0.7)
		(leg_l if band == sock_band_l else leg_r).add_child(band)

	# ---------------------------------------------------------------- braços
	arm_l = Node3D.new()
	arm_r = Node3D.new()
	rig.add_child(arm_l)
	rig.add_child(arm_r)

	arm_mesh_l = MeshInstance3D.new()
	arm_mesh_r = MeshInstance3D.new()
	for mi in [arm_mesh_l, arm_mesh_r]:
		mi.material_override = _mat(skin)
		(arm_l if mi == arm_mesh_l else arm_r).add_child(mi)

	sleeve_l = MeshInstance3D.new()
	sleeve_r = MeshInstance3D.new()
	for sl in [sleeve_l, sleeve_r]:
		sl.material_override = _mat(color_body)
		(arm_l if sl == sleeve_l else arm_r).add_child(sl)

	hand_l = MeshInstance3D.new()
	hand_r = MeshInstance3D.new()
	for hand in [hand_l, hand_r]:
		var hsm := SphereMesh.new()
		hsm.radius = 0.105
		hsm.height = 0.21
		hsm.radial_segments = 8
		hsm.rings = 5
		hand.mesh = hsm
		hand.material_override = _mat(skin)
		(arm_l if hand == hand_l else arm_r).add_child(hand)


func _build_hair() -> void:
	var hair_col: Color = Art.HAIR_COLORS[(variant * 3) % Art.HAIR_COLORS.size()]
	var hair_mat := _mat(hair_col, 0.85)
	var style := variant % 6

	match style:
		0:
			# tampa clássica
			var cap_mesh := MeshInstance3D.new()
			var hm := SphereMesh.new()
			hm.radius = 0.305
			hm.height = 0.61
			hm.radial_segments = 14
			hm.rings = 6
			cap_mesh.mesh = hm
			# topo da cabeça, sem descer até os olhos (a tampa antiga virava viseira)
			cap_mesh.position = Vector3(0.0, 0.19, -0.02)
			cap_mesh.scale = Vector3(1.02, 0.52, 1.02)
			cap_mesh.material_override = hair_mat
			hair_group.add_child(cap_mesh)
		1:
			# espetado
			for i in 5:
				var spike := MeshInstance3D.new()
				var cm := CylinderMesh.new()
				cm.top_radius = 0.0
				cm.bottom_radius = 0.075
				cm.height = 0.24
				cm.radial_segments = 6
				spike.mesh = cm
				var a := TAU * float(i) / 5.0
				spike.position = Vector3(cos(a) * 0.15, 0.29, sin(a) * 0.14 - 0.02)
				spike.rotation.z = cos(a) * 0.35
				spike.rotation.x = -sin(a) * 0.35
				spike.material_override = hair_mat
				hair_group.add_child(spike)
		2:
			# black power
			for i in 6:
				var curl := MeshInstance3D.new()
				var cs := SphereMesh.new()
				cs.radius = 0.145
				cs.height = 0.29
				cs.radial_segments = 10
				cs.rings = 6
				curl.mesh = cs
				var a := TAU * float(i) / 6.0
				curl.position = Vector3(cos(a) * 0.15, 0.23, sin(a) * 0.13 - 0.02)
				curl.material_override = hair_mat
				hair_group.add_child(curl)
		3:
			# moicano
			for i in 5:
				var mohawk := MeshInstance3D.new()
				var mc := CylinderMesh.new()
				mc.top_radius = 0.0
				mc.bottom_radius = 0.06
				mc.height = 0.30
				mc.radial_segments = 6
				mohawk.mesh = mc
				mohawk.position = Vector3(0.0, 0.30, -0.16 + float(i) * 0.08)
				mohawk.scale = Vector3(0.55, 1.0, 1.0)
				mohawk.rotation.x = (float(i) - 2.0) * 0.08
				mohawk.material_override = hair_mat
				hair_group.add_child(mohawk)
		4:
			# coque
			var bun_cap := MeshInstance3D.new()
			var hm2 := SphereMesh.new()
			hm2.radius = 0.302
			hm2.height = 0.60
			hm2.radial_segments = 14
			hm2.rings = 6
			bun_cap.mesh = hm2
			bun_cap.position = Vector3(0.0, 0.20, -0.03)
			bun_cap.scale = Vector3(1.0, 0.50, 1.0)
			bun_cap.material_override = hair_mat
			hair_group.add_child(bun_cap)
			var bun := MeshInstance3D.new()
			var bs := SphereMesh.new()
			bs.radius = 0.115
			bs.height = 0.23
			bs.radial_segments = 10
			bs.rings = 6
			bun.mesh = bs
			bun.position = Vector3(0.0, 0.24, -0.25)
			bun.material_override = hair_mat
			hair_group.add_child(bun)
			# faixa de capitão
			var hb := MeshInstance3D.new()
			var bm := CylinderMesh.new()
			bm.top_radius = 0.305
			bm.bottom_radius = 0.305
			bm.height = 0.05
			bm.radial_segments = 16
			hb.mesh = bm
			hb.position = Vector3(0.0, 0.12, 0.0)
			hb.material_override = _mat(Color("#f8fafc"), 0.5)
			hair_group.add_child(hb)
		5:
			# careca de barba: contraponto aos cabelos
			var beard := MeshInstance3D.new()
			var bb := BoxMesh.new()
			bb.size = Vector3(0.34, 0.18, 0.22)
			beard.mesh = bb
			beard.position = Vector3(0.0, -0.19, 0.16)
			beard.material_override = hair_mat
			hair_group.add_child(beard)
			var stache := MeshInstance3D.new()
			var sb := BoxMesh.new()
			sb.size = Vector3(0.16, 0.04, 0.03)
			stache.mesh = sb
			stache.position = Vector3(0.0, -0.07, 0.29)
			stache.material_override = hair_mat
			hair_group.add_child(stache)


# ------------------------------------------------------------------ medidas

func get_stat(key: String, default_value := 1.0) -> float:
	var v := default_value
	for id in modifiers:
		var m: Dictionary = modifiers[id]
		if m.has(key):
			v *= float(m[key])
	return v


func add_modifier(id: String, mod: Dictionary) -> void:
	modifiers[id] = mod
	_rebuild()


func remove_modifier(id: String) -> void:
	modifiers.erase(id)
	_rebuild()


func has_modifier(id: String) -> bool:
	return modifiers.has(id)


func body_radius() -> float:
	return _cur_r


func height() -> float:
	return _cur_h


func is_grounded() -> bool:
	return grounded


func _rebuild() -> void:
	if torso_mesh == null:
		return

	var size := get_stat("size")
	var head_s := get_stat("head")
	var leg_mult := get_stat("leg_len")

	var r: float = BASE_RADIUS * size
	var torso_h: float = BASE_TORSO_H * size
	var leg_len: float = BASE_LEG_LEN * size * leg_mult
	var h: float = maxf(torso_h + leg_len, r * 2.0 + 0.1)

	# crescer mantendo os pés no chão (o corpo é centrado na origem)
	if _built and absf(h - _cur_h) > 0.001:
		global_position.y += (h - _cur_h) * 0.5

	_cur_h = h
	_cur_r = r
	body_box.size = Vector3(r * 1.8, h, r * 1.25)
	# centro de massa baixo: fica de pé como um joão-bobo, mas ainda tomba
	center_of_mass = Vector3(0.0, -h * 0.25, 0.0)
	mass = BASE_MASS * size * size
	gravity_scale = clampf(get_stat("gravity"), 0.05, 3.0)
	body_shape.position = Vector3.ZERO

	var half := h * 0.5
	var hip_y := -half + leg_len
	var team_light := color_body.lightened(0.3)

	# torso
	var tm := CapsuleMesh.new()
	tm.radius = r * 0.99
	tm.height = maxf(torso_h + r * 0.3, r * 2.0 + 0.02)
	tm.radial_segments = 14
	tm.rings = 5
	torso_mesh.mesh = tm
	torso_mesh.position = Vector3(0.0, hip_y + torso_h * 0.5, 0.0)

	# short
	var sm := CylinderMesh.new()
	sm.top_radius = r * 0.97
	sm.bottom_radius = r * 0.82
	sm.height = 0.28 * size
	sm.radial_segments = 14
	shorts_mesh.mesh = sm
	shorts_mesh.position = Vector3(0.0, hip_y + 0.14 * size, 0.0)
	var stripe := BoxMesh.new()
	stripe.size = Vector3(r * 1.5, 0.2 * size, 0.03)
	shorts_stripe.mesh = stripe
	shorts_stripe.position = Vector3(0.0, hip_y + 0.14 * size, r * 0.92)
	shorts_stripe.material_override = _mat(team_light, 0.7)

	# gola
	var cmesh := TorusMesh.new()
	cmesh.inner_radius = r * 0.5
	cmesh.outer_radius = r * 0.76
	cmesh.rings = 18
	cmesh.ring_segments = 6
	collar.mesh = cmesh
	collar.rotation.x = PI * 0.5
	collar.position = Vector3(0.0, hip_y + torso_h - 0.02 * size, 0.0)

	# cabeça
	var head_r: float = 0.30 * head_s * size
	head_root.scale = Vector3.ONE * (head_s * size)
	head_root.position = Vector3(0.0, half + head_r * 0.5, 0.0)
	head_sphere.radius = maxf(head_r * 0.9, 0.05)
	head_shape.position = head_root.position

	ear_l.position = Vector3(-0.29, 0.0, 0.01)
	ear_r.position = Vector3(0.29, 0.0, 0.01)
	brow_l.position = Vector3(-0.105, 0.135, 0.262)
	brow_r.position = Vector3(0.105, 0.135, 0.262)
	mouth.position = Vector3(0.0, -0.10, 0.278)

	# pernas
	var leg_radius: float = clampf(r * 0.33, 0.05, 0.6)
	var lm := CapsuleMesh.new()
	lm.radius = leg_radius
	lm.height = maxf(leg_len, leg_radius * 2.0 + 0.01)
	lm.radial_segments = 10
	lm.rings = 3
	for mi in [leg_mesh_l, leg_mesh_r]:
		mi.mesh = lm
		mi.position = Vector3(0.0, -leg_len * 0.5, 0.0)
	leg_l.position = Vector3(-r * 0.5, hip_y, 0.0)
	leg_r.position = Vector3(r * 0.5, hip_y, 0.0)

	# meia + chuteira + solado
	var sock_h: float = maxf(leg_len * 0.44, 0.1)
	var sock_mesh := CylinderMesh.new()
	sock_mesh.top_radius = leg_radius * 1.04
	sock_mesh.bottom_radius = leg_radius * 1.0
	sock_mesh.height = sock_h
	sock_mesh.radial_segments = 10
	for sock in [sock_l, sock_r]:
		sock.mesh = sock_mesh
		sock.position = Vector3(0.0, -leg_len + sock_h * 0.5, 0.0)
		sock.material_override = _mat(color_body, 0.85)

	var foot_size := Vector3(leg_radius * 2.5, 0.12 * size, leg_radius * 4.0)
	var fm := BoxMesh.new()
	fm.size = foot_size
	var sole := BoxMesh.new()
	sole.size = Vector3(foot_size.x * 1.04, 0.035 * size, foot_size.z * 1.02)
	for foot in [foot_l, foot_r]:
		foot.mesh = fm
		foot.position = Vector3(0.0, -leg_len + foot_size.y * 0.5, leg_radius * 1.0)
	for s in [sole_l, sole_r]:
		s.mesh = sole
		s.position = Vector3(0.0, -leg_len + 0.018 * size, leg_radius * 1.0)

	# biqueira e faixa da meia
	var toe_mesh := BoxMesh.new()
	toe_mesh.size = Vector3(foot_size.x * 0.98, foot_size.y * 0.85, foot_size.z * 0.30)
	for toe in [toe_l, toe_r]:
		toe.mesh = toe_mesh
		toe.position = Vector3(0.0, -leg_len + foot_size.y * 0.5, leg_radius * 1.0 + foot_size.z * 0.36)

	var band_mesh := CylinderMesh.new()
	band_mesh.top_radius = leg_radius * 1.08
	band_mesh.bottom_radius = leg_radius * 1.08
	band_mesh.height = 0.075 * size
	band_mesh.radial_segments = 10
	for band in [sock_band_l, sock_band_r]:
		band.mesh = band_mesh
		band.position = Vector3(0.0, -leg_len + sock_h - 0.03 * size, 0.0)

	# escudo no peito
	crest.scale = Vector3.ONE * size
	crest.position = Vector3(0.0, hip_y + torso_h * 0.63, r * 0.86)
	crest_accent.scale = Vector3.ONE * size
	crest_accent.position = crest.position + Vector3(0.0, 0.0, r * 0.03)

	# braços
	var arm_len: float = 0.6 * size
	var arm_radius: float = clampf(r * 0.21, 0.04, 0.4)
	var am := CapsuleMesh.new()
	am.radius = arm_radius
	am.height = maxf(arm_len, arm_radius * 2.0 + 0.01)
	am.radial_segments = 10
	am.rings = 3
	for mi in [arm_mesh_l, arm_mesh_r]:
		mi.mesh = am
		mi.position = Vector3(0.0, -arm_len * 0.5, 0.0)
	arm_l.position = Vector3(-(r * 0.95 + 0.02), half - 0.22 * size, 0.0)
	arm_r.position = Vector3(r * 0.95 + 0.02, half - 0.22 * size, 0.0)

	# manga
	var sleeve_mesh := CylinderMesh.new()
	sleeve_mesh.top_radius = arm_radius * 1.35
	sleeve_mesh.bottom_radius = arm_radius * 1.5
	sleeve_mesh.height = maxf(0.2 * size, 0.06)
	sleeve_mesh.radial_segments = 10
	for sl in [sleeve_l, sleeve_r]:
		sl.mesh = sleeve_mesh
		sl.position = Vector3(0.0, -0.12 * size, 0.0)
		sl.material_override = _mat(color_body)

	var glove_mat := _mat(Color("#facc15") if role == "gk" else Color("#f0bd93"))
	for hand in [hand_l, hand_r]:
		hand.position = Vector3(0.0, -arm_len, 0.0)
		hand.scale = Vector3.ONE * size * (1.5 if role == "gk" else 1.15)
		hand.material_override = glove_mat

	if cap != null:
		cap.visible = role == "gk"
	_marker_y = half + head_r * 2.0 + 0.65
	if marker != null:
		marker.position = Vector3(0.0, _marker_y, 0.0)
	_place_marker_ring()


# ---------------------------------------------------------------- loop físico

func _physics_process(delta: float) -> void:
	if not _built or freeze:
		return

	kick_cd_left = maxf(0.0, kick_cd_left - delta)
	tackle_cd_left = maxf(0.0, tackle_cd_left - delta)
	catch_cd_left = maxf(0.0, catch_cd_left - delta)
	_save_t = maxf(0.0, _save_t - delta)
	tackle_window = maxf(0.0, tackle_window - delta)
	kick_anim = maxf(0.0, kick_anim - delta * 4.5)
	_celebrate_t = maxf(0.0, _celebrate_t - delta)
	_kickoff_grace = maxf(0.0, _kickoff_grace - delta)

	var vy := linear_velocity.y
	var was_grounded := grounded
	_update_grounded()
	_prev_vy = vy

	_limit_motion()
	_landing_feedback(was_grounded)
	_read_input(delta)
	_guard_invalid_state()

	if stance == Stance.DOWN:
		down_time += delta
		uncontrolled_time += delta
		stun_left = maxf(0.0, stun_left - delta)
		_flail(delta)
		_balance(delta)
		_animate(delta)
		if stun_left <= 0.0 or down_time > MAX_DOWN_TIME:
			_stand_up()
		return

	if stance != Stance.STEADY:
		# cambaleio ainda é controlável: só desequilíbrio e queda contam como
		# tempo sem controle (é a métrica que importa para a diversão)
		if not is_controllable():
			uncontrolled_time += delta
		stance_left = maxf(0.0, stance_left - delta)
		if stance_left <= 0.0:
			_set_stance(Stance.STEADY)

	if game != null and game.match_state == "play":
		_move(delta)
		# cambaleando ainda dá para chutar; desequilibrado, não
		if stance != Stance.OFF_BALANCE:
			_act()
		_check_hits()
	_balance(delta)
	_bounce_if_trampoline()
	_animate(delta)


## Aterrissagem: poeira, squash e, se a queda foi feia, um cambaleio.
## Antes isso chamava stun() e derrubava o jogador por qualquer tombo.
func _landing_feedback(was_grounded: bool) -> void:
	if not grounded or was_grounded or _prev_vy >= -6.0:
		return
	_squash = 0.2
	# no kickoff não tropeça nem cambaleia por um tombo de entrada
	if _kickoff_grace > 0.0:
		return
	if _prev_vy < -13.0:
		impact(IMPACT_WOBBLE * 0.7)
	if game != null and game.has_method("spawn_dust"):
		game.spawn_dust(global_position + Vector3(0.0, -_cur_h * 0.5 + 0.06, 0.0), Color("#dbe7cf"), clampf(-_prev_vy * 0.9, 5.0, 16.0), clampf(-_prev_vy * 0.06, 0.7, 1.4))
	if _prev_vy < -10.0 and game != null and game.has_method("sfx_play"):
		game.sfx_play("bounce", -14.0, 0.7)


func _update_grounded() -> void:
	var space := get_world_3d().direct_space_state
	var from := global_position
	var to := from + Vector3(0.0, -(_cur_h * 0.5 + 0.14), 0.0)
	var q := PhysicsRayQueryParameters3D.create(from, to, 1)
	q.exclude = [get_rid()]
	var hit := space.intersect_ray(q)
	grounded = not hit.is_empty()


func _read_input(delta: float) -> void:
	input_move = 0.0
	input_move_z = 0.0
	want_jump = false
	want_kick = false
	want_tackle = false
	want_catch = false
	# humano chuta sempre com força total; quem conduz com toque curto é o bot
	# (e o cérebro reaplica o valor dele logo abaixo, inclusive entre decisões)
	kick_power_scale = 1.0

	if brain != null:
		brain.think(self, game.ball if game != null else null, delta)
		return
	if not is_human:
		return

	if _action_down("left"):
		input_move -= 1.0
	if _action_down("right"):
		input_move += 1.0
	if field_mode:
		# afastar da câmera é -Z: a câmera isométrica olha o gramado de frente
		if _action_down("up"):
			input_move_z -= 1.0
		if _action_down("down"):
			input_move_z += 1.0
	want_jump = _action_down("jump")
	want_kick = _action_down("kick")
	want_tackle = _action_down("tackle")


func _action_down(action: String) -> bool:
	var full := "%s_%s" % [action_prefix, action]
	if not InputMap.has_action(full):
		return false
	return Input.is_action_pressed(full)


func _move(delta: float) -> void:
	# o perfil do modo (arcade / 5x5) multiplica a base
	var speed: float = BASE_SPEED * Pace.speed_scale * get_stat("speed")
	var steer := get_stat("steer")
	# cambaleando ainda anda, só que pior; desequilibrado quase não responde
	var control := 1.0
	if stance == Stance.WOBBLE:
		control = 0.8
	elif stance == Stance.OFF_BALANCE:
		control = 0.4

	var move := Vector2(input_move, input_move_z)
	if move.length() > 1.0:
		# diagonal não pode ser mais rápida que o eixo puro
		move = move.normalized()
	var target := move * speed * control
	var accel := (Pace.PLAYER_ACCEL_GROUND if grounded else Pace.PLAYER_ACCEL_AIR) * steer * control
	# soltou a direção no chão: freia mais forte do que acelera, senão o corpo
	# desliza meia quadra e a mira fica imprecisa
	if grounded and move.length() < 0.15:
		accel *= Pace.PLAYER_BRAKE

	var v := linear_velocity
	v.x = move_toward(v.x, target.x, accel * delta)
	if field_mode:
		v.z = move_toward(v.z, target.y, accel * delta)
	else:
		v.z = 0.0
	linear_velocity = v

	if move.length() > 0.15:
		# o goleiro encara a bola (quem manda no face_dir dele é o cérebro): se
		# andar de costas virasse o corpo, as mãos apontariam para o próprio gol
		# e a defesa agarraria o nada
		if role != "gk":
			face_dir = Vector3(move.x, 0.0, move.y).normalized()
			if absf(face_dir.x) > 0.12:
				facing = signf(face_dir.x)
		elif absf(move.x) > 0.12:
			facing = signf(move.x)
		if grounded and _kickoff_grace <= 0.0:
			# inclina o corpo na direção da corrida: cambaleio de graça
			var lean_axis := Vector3(-move.y, 0.0, move.x).normalized()
			apply_torque(lean_axis * -2.6 * move.length() * get_stat("wobble"))

	if want_jump and grounded and not _jump_latch:
		v = linear_velocity
		v.y = JUMP_SPEED * get_stat("jump")
		linear_velocity = v
		_jump_latch = true
		_jump_hold = true
		_squash = -0.2
	elif not want_jump:
		# solta o botão no meio do pulo = pulo mais baixo (peso e controle)
		if _jump_hold and linear_velocity.y > 2.0:
			var vv := linear_velocity
			vv.y *= 0.55
			linear_velocity = vv
		_jump_hold = false
		_jump_latch = false


func _act() -> void:
	if want_catch:
		_try_catch()
	# um chute por toque: precisa soltar pra chutar de novo (sem machine-gun de passes)
	if want_kick and not _kick_latch:
		if _kick():
			_kick_latch = true
	if not want_kick or brain != null:
		_kick_latch = false
	if want_tackle:
		_tackle()


# ----------------------------------------------------------- defesa do goleiro

## Ponto entre as mãos (onde a bola fica presa na defesa). Fica na altura do
## peito e à frente do corpo, na direção para onde o goleiro está virado.
func hands_position() -> Vector3:
	var dir := face_dir
	# durante a posse as mãos ficam sempre à frente do corpo, na direção do
	# campo: é de lá que a bola volta, mesmo que o goleiro tenha sido empurrado
	if holding_ball:
		dir = Vector3(goal_dir, 0.0, 0.0)
	dir.y = 0.0
	if dir.length() < 0.1:
		dir = Vector3(goal_dir, 0.0, 0.0)
	dir = dir.normalized()
	# longe o bastante para a bola não nascer dentro do colisor do corpo (que a
	# física resolveria com um empurrão explosivo na hora do arremesso)
	return global_position + Vector3(0.0, _cur_h * 0.10, 0.0) + dir * (_cur_r * 1.25 + Cfg.BALL_RADIUS * 1.2)


## Só o goleiro, só com a bola realmente ao alcance das mãos.
func _try_catch() -> void:
	if catch_cd_left > 0.0 or not is_gk() or game == null or game.ball == null:
		return
	var ball: Ball = game.ball
	if ball.is_held():
		return
	# alcance generoso em volta das mãos e do corpo (as luvas cobrem a bola)
	var body_d := (ball.global_position - global_position).length()
	var hand_d := (ball.global_position - hands_position()).length()
	if body_d > 1.75 and hand_d > 1.35:
		return
	# bola muito acima da cabeça não é defensável com as mãos
	if ball.global_position.y > global_position.y + _cur_h * 0.62:
		return
	if ball.try_capture(self):
		catch_cd_left = 1.4


## Chamado pela bola quando a defesa acontece: congela o "esticão" do goleiro.
func begin_hold(_ball: Ball) -> void:
	holding_ball = true
	_save_t = 0.45
	_squash = 0.16
	want_kick = false
	want_tackle = false
	# de frente para o campo: é para lá que a bola vai voltar, e a posição das
	# mãos fica estável enquanto a posse durar
	face_dir = Vector3(goal_dir, 0.0, 0.0)
	facing = goal_dir


func end_hold() -> void:
	holding_ball = false


func _kick() -> bool:
	if holding_ball or kick_cd_left > 0.0 or game == null or game.ball == null:
		return false
	kick_cd_left = KICK_CD * get_stat("kick_cd")
	kick_anim = 1.0
	_squash = 0.1

	var ball: Ball = game.ball
	var to := ball.global_position - global_position
	var reach: float = KICK_RANGE * get_stat("kick_range") + Cfg.BALL_RADIUS + _cur_r * 0.5
	if to.length() > reach:
		if game.has_method("on_whiff"):
			game.on_whiff(self)
		return false

	var direction := face_dir
	var flat := Vector3(to.x, 0.0, to.z)
	if role == "gk":
		direction = Vector3(goal_dir, 0.0, 0.0)
	elif flat.length() > 0.12:
		direction = flat.normalized()
	direction.y = 0.0
	var power: float = KICK_POWER * Pace.kick_scale * kick_power_scale * get_stat("kick_power")
	ball.apply_central_impulse(direction * power + Vector3.UP * power * KICK_LIFT)
	ball.squash(0.35)
	# recuo: chutar forte desequilibra quem chutou
	apply_central_impulse(-direction * power * 0.06)
	# impacto: hitstop curto (congela 1-2 frames) pra "pancada", não "passe"
	if game.has_method("hitstop"):
		game.hitstop(0.05)
	if game.has_method("on_kick"):
		game.on_kick(self, power)
	return true


func _tackle() -> void:
	if holding_ball or tackle_cd_left > 0.0:
		return
	tackle_cd_left = TACKLE_CD
	tackle_window = TACKLE_WINDOW

	if game != null and game.has_method("spawn_dust"):
		game.spawn_dust(global_position - face_dir * 0.45 + Vector3(0.0, -_cur_h * 0.5 + 0.08, 0.0), Color("#dbe7cf"), 7.0, 1.1)
	if game != null and game.has_method("sfx_play"):
		game.sfx_play("slide", -9.0, 0.95)

	var slide := TACKLE_SPEED * get_stat("speed")
	var v := linear_velocity
	v.x = face_dir.x * slide
	if field_mode:
		v.z = face_dir.z * slide
	linear_velocity = v
	apply_torque(Vector3(-face_dir.z, 0.0, face_dir.x) * -35.0)
	_squash = 0.14
	if game.has_method("on_tackle"):
		game.on_tackle(self)


func _check_hits() -> void:
	if tackle_window <= 0.0 or game == null:
		return
	var in_brawl: bool = game.brawl
	for other in game.players:
		if other == null or other == self:
			continue
		var other_player: Player = other
		if other_player.team == team and not in_brawl:
			continue
		var d := global_position.distance_to(other_player.global_position)
		var reach: float = 1.35 * get_stat("size") + other_player.body_radius()
		if d > reach:
			continue

		var dir := other_player.global_position - global_position
		dir.y = 0.0
		if dir.length() < 0.05:
			dir = face_dir
		dir = dir.normalized()
		dir.y = 0.2

		var power: float = SHOVE_IMPULSE * get_stat("kick_power") * (2.0 if in_brawl else 1.0)
		other_player.apply_central_impulse(dir * power)
		other_player.impact(power, dir)
		other_player.knock_reaction()
		tackle_window = 0.0
		_squash = 0.18
		if game.has_method("hitstop"):
			game.hitstop(0.04)
		if game.has_method("on_hit"):
			game.on_hit(self, other_player, power)
		return


## Assistência de equilíbrio. A força depende do estado: parado é firme,
## cambaleando recebe ajuda extra (volta a ficar em pé), desequilibrado quase
## não recebe nada (a queda é a piada) e caído só é amortecido.
func _balance(delta: float) -> void:
	var authority := 0.0
	match stance:
		Stance.STEADY:
			authority = 1.0
		Stance.WOBBLE:
			authority = 1.35
		Stance.OFF_BALANCE:
			authority = 0.35
		_:
			authority = 0.0

	if stance == Stance.DOWN:
		# caído: só evita girar como um pião
		var w := angular_velocity
		apply_torque(-Vector3(w.x, 0.0, w.z) * 2.0)
		return

	if grounded:
		_apply_upright_torque(UPRIGHT_K * authority, UPRIGHT_C * (0.7 + authority))
		if stance == Stance.OFF_BALANCE and _tilt_angle() > 1.35 and _kickoff_grace <= 0.0:
			# tombou de vez: vira uma queda curta em vez de ficar deitado sem controle
			_enter_down(0.55)
	else:
		# no ar: só um leve amortecimento, para o giro não explodir
		_apply_upright_torque(UPRIGHT_K * 0.08, 3.0)


func _apply_upright_torque(k: float, c: float) -> void:
	var up := global_transform.basis.y
	var axis := up.cross(Vector3.UP)
	var strength := axis.length()
	if strength > 0.0001:
		apply_torque(axis / strength * (strength * k))
	# o giro em Y (yaw) não é tombamento: fica de fora do amortecimento
	apply_torque(-Vector3(angular_velocity.x, 0.0, angular_velocity.z) * c)


## Ângulo entre o topo do corpo e o mundo (0 = em pé, PI = de cabeça para baixo).
func _tilt_angle() -> float:
	return global_transform.basis.y.angle_to(Vector3.UP)


## Versão pública do ângulo de inclinação (usada pelo debug e pelos testes).
func tilt() -> float:
	return _tilt_angle()


func _flail(delta: float) -> void:
	_flail_t += delta
	if _flail_t > 0.16:
		_flail_t = 0.0
		# giro de quem está no chão: engraçado, mas sem virar um ventilador
		apply_torque(Vector3(randf_range(-9.0, 9.0), 0.0, randf_range(-9.0, 9.0)))


## Levantada física: impulso de quadril + torque na direção do mundo de pé.
## Não reescreve a rotação (isso parecia teleporte); quem termina o serviço é
## o torque de equilíbrio do estado WOBBLE.
func _stand_up() -> void:
	var up := global_transform.basis.y
	var axis := up.cross(Vector3.UP)
	if axis.length() > 0.02:
		apply_torque(axis.normalized() * 52.0)
	angular_velocity *= 0.45
	var v := linear_velocity
	v.y = maxf(v.y, 1.5)
	linear_velocity = v
	_squash = -0.15
	down_time = 0.0
	stun_left = 0.0
	_set_stance(Stance.WOBBLE)
	stance_left = 0.55
	if game != null and game.has_method("sfx_play"):
		game.sfx_play("whoosh", -18.0, 0.9)


## Último recurso: corpo preso, atravessado no chão ou com posição inválida.
## Só roda quando a recuperação normal falhou — e a contagem aparece no debug.
func _emergency_recover() -> void:
	hard_recoveries += 1
	global_rotation = Vector3(0.0, global_rotation.y, 0.0)
	angular_velocity = Vector3.ZERO
	var v := linear_velocity
	v.y = maxf(v.y, 3.0)
	linear_velocity = v
	_squash = -0.16
	down_time = 0.0
	stun_left = 0.0
	_set_stance(Stance.WOBBLE)
	if game != null and game.has_method("sfx_play"):
		game.sfx_play("whoosh", -18.0, 1.1)


func _limit_motion() -> void:
	var v := linear_velocity
	if v.length() > MAX_SPEED_LIMIT:
		linear_velocity = v.normalized() * MAX_SPEED_LIMIT
	var w := angular_velocity
	if w.length() > MAX_SPIN_LIMIT:
		angular_velocity = w.normalized() * MAX_SPIN_LIMIT


func _guard_invalid_state() -> void:
	var pos := global_position
	var escaped := absf(pos.x) > Cfg.field_half + 20.0 or absf(pos.z) > Cfg.field_half_z + 20.0 or pos.y > 30.0
	if not pos.is_finite() or pos.y < -6.0 or escaped:
		hard_recoveries += 1
		global_position = Vector3(home_pos.x, 3.0, home_pos.z)
		global_rotation = Vector3.ZERO
		linear_velocity = Vector3.ZERO
		angular_velocity = Vector3.ZERO
		down_time = 0.0
		stun_left = 0.0
		_set_stance(Stance.STEADY)
		return
	if stance != Stance.DOWN and grounded and _tilt_angle() > 2.2:
		_emergency_recover()


func _set_stance(s: Stance) -> void:
	stance = s
	match s:
		Stance.WOBBLE:
			stance_left = maxf(stance_left, 0.45)
		Stance.OFF_BALANCE:
			stance_left = maxf(stance_left, 0.6)
		Stance.DOWN:
			stance_left = stun_left
		_:
			stance_left = 0.0
			down_time = 0.0


func _bounce_if_trampoline() -> void:
	if game == null or not game.trampoline:
		return
	if grounded and linear_velocity.y <= 0.5:
		var v := linear_velocity
		v.y = 12.5
		linear_velocity = v
		_squash = -0.25
		if game.has_method("sfx_play"):
			game.sfx_play("bounce", -12.0, 1.6)


## Reação a uma pancada, em três níveis. `power` é o impulso aplicado; a
## direção serve só para empurrar a queda no sentido do impacto.
func impact(power: float, dir := Vector3.ZERO) -> void:
	if stance == Stance.DOWN:
		# já está no chão: no máximo estende um pouco a levantada
		stun_left = maxf(stun_left, 0.45)
		return
	_squash = maxf(_squash, 0.18)
	_idle_t = 0.0
	if power >= IMPACT_OFF_BALANCE:
		_enter_down(clampf(0.5 + power * 0.01, 0.6, MAX_DOWN_TIME), dir)
		if game != null and game.has_method("on_big_fall"):
			game.on_big_fall(self, power)
	elif power >= IMPACT_WOBBLE:
		_set_stance(Stance.OFF_BALANCE)
		stance_left = 0.6
	else:
		_set_stance(Stance.WOBBLE)
		stance_left = 0.4


func _enter_down(seconds: float, dir := Vector3.ZERO) -> void:
	stance = Stance.DOWN
	stun_left = clampf(seconds, 0.3, MAX_DOWN_TIME)
	stance_left = stun_left
	down_time = 0.0
	falls += 1
	_flail_t = 0.0
	if dir.length() > 0.01:
		apply_central_impulse(Vector3(dir.x, 0.0, dir.z).normalized() * 1.6)


## Força uma queda completa ( usado por eventos e testes ). O tempo é limitado.
func stun(seconds: float) -> void:
	_enter_down(seconds)


## Reação curta ao levar uma pancada: cambaleia antes de cair de vez.
func knock_reaction() -> void:
	_squash = 0.22
	_idle_t = 0.0


func is_controllable() -> bool:
	return stance != Stance.DOWN and stance != Stance.OFF_BALANCE


func stance_name() -> String:
	return ["EM PÉ", "CAMBALEANDO", "DESEQUILIBRADO", "CAÍDO"][int(stance)]


## Volta para a posição de formação e zera o estado físico (kickoff).
func reset_for_kickoff(pos: Vector3) -> void:
	freeze = false
	global_position = pos
	global_rotation = Vector3.ZERO
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	stance = Stance.STEADY
	stance_left = 0.0
	stun_left = 0.0
	down_time = 0.0
	input_move = 0.0
	input_move_z = 0.0
	want_kick = false
	want_tackle = false
	want_jump = false
	want_catch = false
	holding_ball = false
	_save_t = 0.0
	kick_cd_left = 0.0
	tackle_cd_left = 0.0
	catch_cd_left = 0.0
	_kick_latch = false
	_kickoff_grace = 0.4
	var toward_center := -signf(pos.x) if absf(pos.x) > 0.05 else goal_dir
	face_dir = Vector3(toward_center, 0.0, 0.0)
	facing = toward_center
	rig.rotation.y = 0.0


func celebrate(seconds := 1.6) -> void:
	_celebrate_t = maxf(_celebrate_t, seconds)
	_squash = -0.22


func is_celebrating() -> bool:
	return _celebrate_t > 0.0


## Machucado temporário (não muda física permanente; `clear()`/`bandage()` reverte).
func injure(seconds := 3.0) -> void:
	add_modifier("injury", {"speed": 0.6, "steer": 0.7, "wobble": 1.4})
	if game != null and game.has_method("apply_bandage_timer"):
		game.apply_bandage_timer(self, seconds)
	elif seconds > 0.0:
		stun(minf(seconds, 0.25))


## Bandagem/curativo: remove o machucado.
func bandage() -> void:
	remove_modifier("injury")
	stun_left = minf(stun_left, 0.1)


func is_gk() -> bool:
	return role == "gk"


## Liga a marcação do jogador controlado (seta flutuante + anel no chão).
func set_marked(v: bool) -> void:
	if marker != null:
		marker.visible = v
	if marker_ring != null:
		marker_ring.visible = v
		if v:
			_place_marker_ring()


## O anel é `top_level` (não herda a rotação do corpo): deitado, ele continua
## deitado no gramado, em vez de girar junto com o tombo.
func _place_marker_ring() -> void:
	if marker_ring == null:
		return
	# fica no gramado mesmo durante o pulo: um anel flutuando no ar confunde
	var y: float = maxf(0.05, global_position.y - _cur_h * 0.5 + 0.05)
	marker_ring.global_position = Vector3(global_position.x, y, global_position.z)


func _build_marker() -> void:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color("#fbbf24")
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	# seta flutuante: aponta para o jogador controlado por cima da cabeça
	marker = MeshInstance3D.new()
	marker.name = "Marker"
	var cm := CylinderMesh.new()
	cm.top_radius = 0.0
	cm.bottom_radius = 0.22
	cm.height = 0.38
	cm.radial_segments = 4
	marker.mesh = cm
	marker.rotation.z = PI
	marker.material_override = m
	marker.visible = false
	add_child(marker)

	# anel no chão: de cima (câmera isométrica) é o sinal mais direto de "é você"
	marker_ring = MeshInstance3D.new()
	marker_ring.name = "MarkerRing"
	var tm := TorusMesh.new()
	tm.inner_radius = 0.46
	tm.outer_radius = 0.56
	tm.rings = 28
	tm.ring_segments = 6
	marker_ring.mesh = tm
	marker_ring.material_override = m
	marker_ring.visible = false
	add_child(marker_ring)
	marker_ring.top_level = true


func _animate(delta: float) -> void:
	if marker_ring != null and marker_ring.visible:
		_place_marker_ring()
	if rig == null:
		return

	_idle_t += delta
	var planar := Vector2(linear_velocity.x, linear_velocity.z).length()
	var spd: float = clampf(planar / BASE_SPEED, 0.0, 1.8)
	if grounded and spd > 0.05:
		_run_phase += delta * (4.0 + 9.0 * spd)
	if field_mode:
		# no 5x5 o corpo visivelmente encara a direção da corrida
		rig.rotation.y = lerp_angle(rig.rotation.y, atan2(face_dir.x, face_dir.z), clampf(delta * 9.0, 0.0, 1.0))
	else:
		rig.rotation.y = 0.0
	var amp := (0.75 * spd) if grounded else 0.22
	var s := sin(_run_phase)

	var idle_blend: float = clampf(1.0 - spd * 3.0, 0.0, 1.0)
	var breathe := sin(_idle_t * 2.1 + _idle_phase) * 0.5 + 0.5

	arm_l.rotation.x = 0.0
	arm_r.rotation.x = 0.0
	if holding_ball or _save_t > 0.0:
		# defesa: braços esticados à frente, luvas em volta da bola
		var reach := 1.45 if holding_ball else 1.45 * clampf(_save_t / 0.45, 0.3, 1.0)
		arm_l.rotation.x = -reach
		arm_r.rotation.x = -reach
		arm_l.rotation.z = 0.32
		arm_r.rotation.z = -0.32
		head_root.rotation.x = -0.18
		head_root.rotation.z = 0.0
		leg_l.rotation.z = 0.0
		leg_r.rotation.z = 0.0
		var s2 := clampf(_squash, -0.35, 0.35)
		rig.scale = Vector3(1.0 + s2, 1.0 - s2 * 1.2, 1.0 + s2)
		if absf(_squash) > 0.01:
			_squash = move_toward(_squash, 0.0, delta * 2.6)
		if marker != null and marker.visible:
			marker.rotation.y += delta * 2.2
			marker.position.y = _marker_y + sin(Time.get_ticks_msec() * 0.004) * 0.07
		return
	if stance == Stance.DOWN:
		s = sin(_run_phase * 4.0)
		amp = 0.95
		arm_l.rotation.z = 2.2 + s * 0.4
		arm_r.rotation.z = -2.2 - s * 0.4
		head_root.rotation.z = sin(_idle_t * 12.0) * 0.08
	elif _celebrate_t > 0.0:
		var pump := sin(_idle_t * 16.0)
		arm_l.rotation.z = 2.7 + pump * 0.35
		arm_r.rotation.z = -2.7 - pump * 0.35
		leg_l.rotation.z = pump * 0.25
		leg_r.rotation.z = -pump * 0.25
		head_root.rotation.z = pump * 0.12
		if _celebrate_t > 0.2 and fmod(_celebrate_t, 0.4) < delta:
			_squash = -0.16
	else:
		arm_l.rotation.z = 0.3 - s * amp * 0.9 - idle_blend * (0.05 + breathe * 0.05)
		arm_r.rotation.z = -0.3 + s * amp * 0.9 + idle_blend * (0.05 + breathe * 0.05)
		# personalidade parado: olha para os lados e inclina a cabeça
		head_root.rotation.z = idle_blend * sin(_idle_t * 0.7 + _idle_phase) * 0.06
		head_root.rotation.x = idle_blend * sin(_idle_t * 0.9 + _idle_phase * 1.7) * 0.05

	var kick := kick_anim * kick_anim
	leg_l.rotation.z = s * amp
	leg_r.rotation.z = -s * amp + facing * kick * 1.4

	var sq := clampf(_squash, -0.35, 0.35)
	var breath_scale := idle_blend * breathe * 0.012
	rig.scale = Vector3(1.0 + sq, 1.0 - sq * 1.2 + breath_scale, 1.0 + sq)
	if absf(_squash) > 0.01:
		_squash = move_toward(_squash, 0.0, delta * 2.6)

	if marker != null and marker.visible:
		marker.rotation.y += delta * 2.2
		marker.position.y = _marker_y + sin(Time.get_ticks_msec() * 0.004) * 0.07
