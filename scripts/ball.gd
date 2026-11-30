@tool
class_name Ball
extends RigidBody3D

## Bola de futebol com física 2.5D por padrão (Z travado, rolagem só no plano da tela).
## No 5x5 o Z é destravado em set_field_mode() e ela rola pelo campo todo.
## Eventos alteram a bola via add_modifier()/remove_modifier().
##
## Posse do goleiro: `try_capture()` congela a bola presa às mãos por HOLD_TIME e
## depois devolve ao campo com `throw_out()`. Enquanto há posse, gol, lateral e
## "bola parada" ficam desligados (quem decide isso é o game, via `is_held()`).

const MIN_RADIUS := 0.32
## Ritmo da bola em um lugar só: ver scripts/balance.gd para o motivo de cada
## número (teto de velocidade, massa, quique e atrito).
const Pace := preload("res://scripts/balance.gd")
const MAX_SPEED := Pace.BALL_MAX_SPEED
## Quanto tempo o goleiro segura a bola antes de devolvê-la ao jogo.
const HOLD_TIME := Pace.BALL_HOLD_TIME
## Velocidade em que a bola deixa as mãos no arremesso.
const THROW_SPEED := Pace.BALL_THROW_SPEED
const THROW_LIFT := Pace.BALL_THROW_LIFT
## Camadas originais da bola. Ficam desligadas durante a posse: a bola presa não
## pode empurrar ninguém nem "explodir" ao sair da mão por sobreposição.
const LAYER := 4
const MASK := 1 | 2 | 4

var game: Node
var modifiers: Dictionary = {}

## Goleiro com a bola nas mãos (null = bola em jogo).

var holder: Player
var hold_left := 0.0
## Janela curta (s) em que a bola recém-arremessada ainda ignora colisões, para
## sair de dentro do corpo do goleiro sem ser empurrada pela física.
var _contact_off := 0.0
## Quantas defesas com as mãos já aconteceram (diagnóstico e testes).
var captures := 0

var mesh_root: Node3D
var sphere: MeshInstance3D
var trail: CPUParticles3D

var _squash := 0.0
var _sfx_cd := 0.0
var _base_material: StandardMaterial3D


func setup(g: Node) -> void:
	game = g
	mass = Pace.BALL_MASS
	gravity_scale = 1.0
	continuous_cd = true
	contact_monitor = true
	max_contacts_reported = 6
	axis_lock_linear_z = true
	axis_lock_angular_x = true
	axis_lock_angular_y = true
	linear_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	linear_damp = Pace.ball_damp()
	angular_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	angular_damp = Pace.BALL_ANGULAR_DAMP
	collision_layer = LAYER
	collision_mask = MASK

	physics_material_override = PhysicsMaterial.new()
	physics_material_override.bounce = Pace.BALL_BOUNCE
	physics_material_override.friction = Pace.BALL_FRICTION

	var shape := SphereShape3D.new()
	shape.radius = MIN_RADIUS
	var collider := CollisionShape3D.new()
	collider.shape = shape
	add_child(collider)

	_build_visuals()
	_refresh()
	body_entered.connect(_on_body_entered)


## Arcade: a bola só rola na horizontal (eixo X) e nunca sai do plano da tela.
## 5x5: rola em qualquer direção do gramado (XZ) — trava só o giro em Y.
func set_field_mode(enabled: bool) -> void:
	# o ritmo do modo já foi escolhido por Game._apply_layout() antes desta chamada
	linear_damp = Pace.ball_damp()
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


func _build_visuals() -> void:
	mesh_root = Node3D.new()
	add_child(mesh_root)

	sphere = MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = MIN_RADIUS
	sm.height = MIN_RADIUS * 2.0
	sm.radial_segments = 18
	sm.rings = 10
	sphere.mesh = sm
	_base_material = StandardMaterial3D.new()
	_base_material.albedo_color = Color("#f8fafc")
	_base_material.roughness = 0.55
	sphere.material_override = _base_material
	mesh_root.add_child(sphere)

	# manchas escuras nas laterais: dá leitura de rotação quando a bola rola
	var spot_mat := StandardMaterial3D.new()
	spot_mat.albedo_color = Color("#111827")
	spot_mat.roughness = 0.7
	var dirs := [
		Vector3(0.0, 0.0, 1.0),
		Vector3(0.62, 0.35, 0.7),
		Vector3(-0.62, 0.35, 0.7),
		Vector3(0.55, -0.5, 0.66),
		Vector3(-0.55, -0.5, 0.66),
		Vector3(0.0, 0.95, 0.3),
		Vector3(0.0, -0.95, 0.3),
		Vector3(0.9, 0.1, 0.42),
		Vector3(-0.9, 0.1, 0.42),
	]
	for i in dirs.size():
		var d: Vector3 = (dirs[i] as Vector3).normalized()
		var patch := MeshInstance3D.new()
		var pm := SphereMesh.new()
		pm.radius = 0.085
		pm.height = 0.17
		pm.radial_segments = 8
		pm.rings = 4
		patch.mesh = pm
		patch.material_override = spot_mat
		patch.position = d * (MIN_RADIUS * 0.9)
		mesh_root.add_child(patch)

	# rastro: só aparece quando a bola voa rápido
	trail = Fx.trail(self, Color("#f8fafc"), 26)


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return

	if _held_physics(delta):
		return

	_restore_contacts(delta)

	# campo de trampolim: a bola ganha energia a cada toque no chão
	if game != null and game.trampoline and linear_velocity.y <= 0.1:
		if global_position.y < MIN_RADIUS + 0.35:
			var v := linear_velocity
			v.y = clampf(absf(v.y) * 1.15 + 6.0, 9.0, 22.0)
			linear_velocity = v
			squash(0.22)

	# limita a velocidade para nenhuma física explodir (o teto depende do modo)
	var lv := linear_velocity
	var sp := lv.length()
	var ceiling := Pace.ball_ceiling()
	if sp > ceiling:
		linear_velocity = lv / sp * ceiling

	_squash = move_toward(_squash, 0.0, delta * 1.8)
	var s := clampf(_squash, -0.4, 0.4)
	mesh_root.scale = Vector3(1.0 + s, 1.0 - s, 1.0 + s)

	_sfx_cd = maxf(0.0, _sfx_cd - delta)
	if trail != null:
		# com o teto em 15 m/s o rastro marca só o chutão (nunca o toque comum)
		trail.emitting = linear_velocity.length() > 11.0


func _on_body_entered(body: Node) -> void:
	var sp := linear_velocity.length()
	if sp > 5.0:
		squash(clampf(sp / 20.0, 0.05, 0.25))
	# trave: o estádio nomeia as traves para a transmissão poder gritar "NA TRAVE!"
	if sp > 7.0 and body is StaticBody3D and body.name.begins_with("Post") and game != null and game.has_method("on_post_hit"):
		game.on_post_hit(global_position)
	if sp > 7.0 and _sfx_cd <= 0.0 and game != null and game.has_method("sfx_play"):
		_sfx_cd = 0.09
		var vol := lerpf(-18.0, -4.0, clampf(sp / 16.0, 0.0, 1.0))
		game.sfx_play("bounce", vol, clampf(1.6 - sp * 0.02, 0.7, 1.45))
		if global_position.y < 1.2 and body is StaticBody3D:
			game.spawn_dust(global_position - Vector3(0.0, MIN_RADIUS * 0.7, 0.0), Color("#dbe7cf"), 5.0, 0.7)


func squash(amount: float) -> void:
	_squash = maxf(_squash, amount)


# ------------------------------------------------------------ posse do goleiro

func is_held() -> bool:
	return holder != null


## O goleiro agarra a bola. Devolve false quando a jogada não permite
## (bola já presa, jogador inválido, partida fora do "play").
func try_capture(p: Player) -> bool:
	if holder != null or p == null or not is_instance_valid(p):
		return false
	if game == null or game.match_state != "play":
		return false
	holder = p
	hold_left = HOLD_TIME
	captures += 1
	freeze = true
	collision_layer = 0
	collision_mask = 0
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	_squash = 0.14
	p.begin_hold(self)
	# cola a bola entre as mãos já neste frame: sem isso ela aparece um quadro
	# atrás quando o goleiro vira para o campo
	global_position = p.hands_position()
	if game.has_method("on_gk_catch"):
		game.on_gk_catch(p)
	return true


## Solta a bola sem impulso (reinício, pausa, fim de partida, goleiro inválido).
func reset_hold() -> void:
	_release()
	_enable_contacts_now()
	freeze = false


func _release() -> void:
	if holder != null and is_instance_valid(holder):
		holder.end_hold()
	holder = null
	hold_left = 0.0


func _restore_contacts(delta: float) -> void:
	if _contact_off <= 0.0:
		return
	_contact_off -= delta
	if _contact_off <= 0.0:
		_contact_off = 0.0
		collision_layer = LAYER
		collision_mask = MASK


## Restaura as camadas na hora (usado nos reinícios, onde a física já parou).
func _enable_contacts_now() -> void:
	_contact_off = 0.0
	collision_layer = LAYER
	collision_mask = MASK


## Arremesso para o campo: sempre para a frente do goleiro (nunca para o próprio
## gol), com um pouco de altura para a bola não sair rolando pelo chão.
func throw_out() -> void:
	var p := holder
	if p == null or not is_instance_valid(p):
		reset_hold()
		return
	var dir := Vector3(p.goal_dir, 0.0, randf_range(-0.45, 0.45)).normalized()
	var spot := p.hands_position()
	_release()
	freeze = false
	# a bola nasce na altura do peito do goleiro: por alguns centésimos ela ainda
	# atravessa o corpo sem colidir e só então volta à física normal
	_contact_off = 0.14
	global_position = spot
	linear_velocity = dir * THROW_SPEED + Vector3.UP * THROW_LIFT
	angular_velocity = Vector3(0.0, 0.0, -dir.z * 6.0)
	_squash = 0.24
	if game != null and game.has_method("on_gk_throw"):
		game.on_gk_throw(p)


## Mantém a bola colada às mãos e conta o tempo de posse. Devolve true quando a
## bola está sob controle (e a física normal deve ficar desligada neste frame).
func _held_physics(delta: float) -> bool:
	if holder == null:
		return false
	if not is_instance_valid(holder):
		reset_hold()
		return false
	# pausa: a posse (e o relógio dela) fica congelada junto com a partida
	if game != null and game.match_state == "paused":
		return true
	# gol/fim/kickoff: a posse não sobrevive ao apito
	if game != null and game.match_state != "play":
		reset_hold()
		return false
	global_position = holder.hands_position()
	hold_left -= delta
	if hold_left <= 0.0:
		throw_out()
		return false
	return true


func add_modifier(id: String, mod: Dictionary) -> void:
	modifiers[id] = mod
	_refresh()


func remove_modifier(id: String) -> void:
	modifiers.erase(id)
	_refresh()


func has_modifier(id: String) -> bool:
	return modifiers.has(id)


func _refresh() -> void:
	var bounce := Pace.BALL_BOUNCE
	var friction := Pace.BALL_FRICTION
	var mass_mult := 1.0
	var gravity := 1.0
	var tint := Color("#f8fafc")
	for id in modifiers:
		var m: Dictionary = modifiers[id]
		bounce = maxf(bounce, float(m.get("bounce", 0.0)))
		friction = minf(friction, float(m.get("friction", 1.0)))
		mass_mult *= float(m.get("mass", 1.0))
		gravity *= float(m.get("gravity", 1.0))
		if m.has("tint"):
			tint = m["tint"]
	mass = clampf(Pace.BALL_MASS * mass_mult, 0.12, 2.0)
	gravity_scale = clampf(gravity, 0.0, 3.0)
	physics_material_override.bounce = bounce
	physics_material_override.friction = friction
	if _base_material != null:
		_base_material.albedo_color = tint
