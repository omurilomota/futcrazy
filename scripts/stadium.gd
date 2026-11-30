@tool
class_name Stadium
extends Node3D

## Estádio "Várzea Broadcast": arquibancadas de três lados, torcida low-poly
## instanciada (MultiMesh + shader de balanço), placas de patrocinadores
## fictícios, banco de reservas, refletores e gramado com textura e listras.
##
## Toda a geometria é procedural porque as medidas mudam entre o arcade (21 m) e
## o 5x5 (26 x 16 m). Texturas e céu são CC0 do Polyhaven (THIRD_PARTY_ASSETS.md).
##
## Câmera do 5x5 olha de cima: ali o telhado da arquibancada esconderia a
## torcida, então ele só existe no arcade.

const ROW_RISE := 0.60
const ROW_DEPTH := 1.14
const SEAT_SPACING := 0.55
const AISLE_EVERY := 6.8
const AISLE_W := 0.95

const AD_TEXTS := [
	"GALO ENERGY", "BOLA & CIA", "TÁTICA ZERO", "QUIQUE.COM", "VÁRZEA FC",
]
const AD_COLORS := [
	Color("#1e3a8a"), Color("#92400e"), Color("#115e59"), Color("#5b21b6"), Color("#9f1239"),
]

var ground_mat: PhysicsMaterial
var brand_label: Label3D
## Círculo central, guardado para o overlay de debug e para os testes conferirem
## que ele está deitado no gramado.
var center_circle: MeshInstance3D

var _flags: Array[Node3D] = []
var _scoreboard_parts: Array[Node3D] = []
var _scoreboard_visible := true
var _cheer := 0.0
var _cheer_nodes: Array[Node3D] = []
var _seat_mat: StandardMaterial3D


func build(_game: Node) -> void:
	var h: float = Cfg.field_half
	var hz: float = Cfg.view_half_z()
	_build_ground(h, hz)
	_build_stands(h, hz)
	_build_goal(-1.0)
	_build_goal(1.0)
	_build_ads(h, hz)
	_build_benches(h, hz)
	_build_props(h, hz)
	_build_corner_flags(h, hz)
	_build_floodlights(h, hz)
	_build_lights()
	_cheer = 0.0


# ------------------------------------------------------------------- helpers

func _box(size: Vector3, pos: Vector3, mat: Material, parent: Node3D = null, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = Art.box_mesh(size.x, size.y, size.z)
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	(parent if parent != null else self).add_child(mi)
	return mi


func _solid_box(size: Vector3, pos: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 7
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	cs.shape = shape
	body.add_child(cs)
	body.position = pos
	add_child(body)
	return body


func _line(pos: Vector3, size: Vector3, color := Color("#eef4e9")) -> void:
	var mi := _box(size, Vector3(pos.x, 0.014, pos.z), Art.flat(color, 0.85))
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _label3d(text: String, size: int, pos: Vector3, color: Color, parent: Node3D = null) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font_size = size
	l.pixel_size = 0.006
	l.modulate = color
	l.outline_size = 12
	l.outline_modulate = Color(0.02, 0.03, 0.06, 1.0)
	l.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.position = pos
	(parent if parent != null else self).add_child(l)
	return l


func _seat_material() -> StandardMaterial3D:
	if _seat_mat == null:
		_seat_mat = StandardMaterial3D.new()
		_seat_mat.vertex_color_use_as_albedo = true
		_seat_mat.roughness = 0.9
	return _seat_mat


# ------------------------------------------------------------------- gramado

func _build_ground(h: float, hz: float) -> void:
	# colisão: um plano generoso, para ninguém cair do mundo
	var body := _solid_box(Vector3(h * 2.0 + 90.0, 1.0, hz * 2.0 + 90.0), Vector3(0.0, -0.5, 0.0))
	ground_mat = PhysicsMaterial.new()
	ground_mat.bounce = 0.3
	ground_mat.friction = 1.0
	body.physics_material_override = ground_mat

	# entorno: asfalto quente + concreto do anel
	_box(
		Vector3(h * 2.0 + 42.0, 0.3, hz * 2.0 + 42.0),
		Vector3(0.0, -0.16, 0.0),
		Art.textured(Art.TEX_CONCRETE, Color(0.22, 0.23, 0.22), 0.95, Vector3(10, 10, 10))
	)

	var pitch_l := h * 2.0 + 4.4
	var pitch_d := hz * 2.0 + 4.4
	# grama: shader com listras de corte + textura CC0
	var plane := PlaneMesh.new()
	plane.size = Vector2(pitch_l, pitch_d)
	var grass := MeshInstance3D.new()
	grass.mesh = plane
	grass.material_override = Art.pitch_material()
	grass.position = Vector3(0.0, 0.012, 0.0)
	grass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(grass)

	# espessura do gramado (evita a sensação de decalque no chão)
	_box(Vector3(pitch_l, 0.22, pitch_d), Vector3(0.0, -0.10, 0.0), Art.flat(Art.GRASS_DARK.darkened(0.25)))

	# anel de concreto entre grama e arquibancada
	var ring := Art.textured(Art.TEX_CONCRETE, Color(0.47, 0.47, 0.43), 0.95, Vector3(8, 1, 8))
	var rw := 4.2
	_box(Vector3(pitch_l + rw * 2.0, 0.12, rw), Vector3(0.0, -0.05, hz + 2.2 + rw * 0.5), ring)
	_box(Vector3(pitch_l + rw * 2.0, 0.12, rw), Vector3(0.0, -0.05, -hz - 2.2 - rw * 0.5), ring)
	_box(Vector3(rw, 0.12, pitch_d), Vector3(h + 2.2 + rw * 0.5, -0.05, 0.0), ring)
	_box(Vector3(rw, 0.12, pitch_d), Vector3(-h - 2.2 - rw * 0.5, -0.05, 0.0), ring)

	# marcação: retângulo, meio-campo, círculo, áreas e marcas
	for x in [-h, 0.0, h]:
		_line(Vector3(x, 0.0, 0.0), Vector3(0.14, 0.012, hz * 2.0))
	for z in [-hz, hz]:
		_line(Vector3(0.0, 0.0, z), Vector3(h * 2.0, 0.012, 0.14))

	var ring_mesh := MeshInstance3D.new()
	var torus := TorusMesh.new()
	var circle := minf(2.4, hz - 1.4)
	# TorusMesh já nasce deitado no plano XZ (o tubo gira em torno de Y). Girar
	# em X aqui deixava o círculo em pé, cortando o gramado. A espessura (0,14 m)
	# é a mesma das linhas para a marcação ler como um desenho só.
	torus.inner_radius = circle - 0.14
	torus.outer_radius = circle
	torus.rings = 48
	torus.ring_segments = 4
	ring_mesh.mesh = torus
	ring_mesh.material_override = Art.flat(Color("#eef4e9"), 0.85)
	ring_mesh.position = Vector3(0.0, 0.016, 0.0)
	ring_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ring_mesh)
	center_circle = ring_mesh

	# áreas proporcionais à boca do gol
	var box_depth := minf(4.6, hz * 0.95)
	var box_half := minf(Cfg.goal_half_w + 1.9, hz - 0.7)
	var small_depth := minf(1.9, box_depth * 0.55)
	var small_half := minf(Cfg.goal_half_w + 0.8, box_half - 0.2)
	for side in [-1.0, 1.0]:
		var s: float = side
		var gx: float = h * s
		var bx: float = gx - s * box_depth
		var sx: float = gx - s * small_depth
		_line(Vector3(bx, 0.0, 0.0), Vector3(0.14, 0.012, box_half * 2.0))
		_line(Vector3(bx + s * box_depth * 0.5, 0.0, -box_half), Vector3(box_depth, 0.012, 0.14))
		_line(Vector3(bx + s * box_depth * 0.5, 0.0, box_half), Vector3(box_depth, 0.012, 0.14))
		_line(Vector3(sx, 0.0, 0.0), Vector3(0.14, 0.012, small_half * 2.0))
		_line(Vector3(sx + s * small_depth * 0.5, 0.0, -small_half), Vector3(small_depth, 0.012, 0.14))
		_line(Vector3(sx + s * small_depth * 0.5, 0.0, small_half), Vector3(small_depth, 0.012, 0.14))
		# marca do pênalti
		var spot := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.09
		cyl.bottom_radius = 0.09
		cyl.height = 0.02
		spot.mesh = cyl
		spot.material_override = Art.flat(Color("#eef4e9"), 0.85)
		spot.position = Vector3(gx - s * (box_depth + 2.2), 0.014, 0.0)
		spot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(spot)


# --------------------------------------------------------------------- gols

func _build_goal(side: float) -> void:
	var gx: float = Cfg.field_half * side
	var mouth: float = Cfg.goal_half_w * 2.0
	var h: float = Cfg.GOAL_H
	var white := Color("#f6f4ec")
	var post := 0.16

	for z in [-Cfg.goal_half_w, Cfg.goal_half_w]:
		var body := _solid_box(Vector3(post, h, post), Vector3(gx, h * 0.5, z))
		body.name = "Post%s" % ("L" if z < 0.0 else "R")
		_box(Vector3(post, h, post), Vector3(gx, h * 0.5, z), Art.flat(white, 0.55))
		# base do poste
		_box(Vector3(0.3, 0.06, 0.3), Vector3(gx, 0.03, z), Art.flat(white.darkened(0.1), 0.6))
	var bar := _solid_box(Vector3(post, post, mouth + post), Vector3(gx, h, 0.0))
	bar.name = "PostBar"
	_box(Vector3(post, post, mouth + post), Vector3(gx, h, 0.0), Art.flat(white, 0.55))

	# rede: grade de barras finas em MultiMesh (uma chamada de desenho por gol).
	# Planos com textura ficavam invisíveis a distância e não davam volume ao gol.
	_build_net(gx, side, mouth)

	# moldura de fundo da rede, para a estrutura não flutuar
	_box(Vector3(0.08, 0.08, mouth), Vector3(gx + side * Cfg.GOAL_DEPTH, 0.04, 0.0), Art.flat(white, 0.6))


func _build_net(gx: float, side: float, mouth: float) -> void:
	var h: float = Cfg.GOAL_H
	var t := 0.012
	var back_x: float = gx + side * Cfg.GOAL_DEPTH
	var bars: Array[Transform3D] = []
	var cols := 10

	# fundo
	for i in cols + 1:
		var z := -mouth * 0.5 + mouth * float(i) / float(cols)
		bars.append(Transform3D(Basis.IDENTITY.scaled(Vector3(t, h, t)), Vector3(back_x, h * 0.5, z)))
	for i in 6:
		var y := h * float(i + 1) / 7.0
		bars.append(Transform3D(Basis.IDENTITY.scaled(Vector3(t, t, mouth)), Vector3(back_x, y, 0.0)))

	# laterais
	for s in [-1.0, 1.0]:
		var z: float = s * Cfg.goal_half_w
		for i in 4:
			var x := gx + side * Cfg.GOAL_DEPTH * (float(i) + 0.5) / 4.0
			bars.append(Transform3D(Basis.IDENTITY.scaled(Vector3(t, h, t)), Vector3(x, h * 0.5, z)))
		for i in 6:
			var y := h * float(i + 1) / 7.0
			bars.append(Transform3D(Basis.IDENTITY.scaled(Vector3(Cfg.GOAL_DEPTH, t, t)), Vector3(gx + side * Cfg.GOAL_DEPTH * 0.5, y, z)))

	# teto
	for i in 4:
		var x := gx + side * Cfg.GOAL_DEPTH * (float(i) + 0.5) / 4.0
		bars.append(Transform3D(Basis.IDENTITY.scaled(Vector3(t, t, mouth)), Vector3(x, h, 0.0)))
	for i in cols + 1:
		var z := -mouth * 0.5 + mouth * float(i) / float(cols)
		bars.append(Transform3D(Basis.IDENTITY.scaled(Vector3(Cfg.GOAL_DEPTH, t, t)), Vector3(gx + side * Cfg.GOAL_DEPTH * 0.5, h, z)))

	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = Art.box_mesh(1.0, 1.0, 1.0)
	mm.instance_count = bars.size()
	for i in bars.size():
		mm.set_instance_transform(i, bars[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = Art.flat(Color("#cfd6c9"), 0.75)
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)


# -------------------------------------------------------------- arquibancada

func _build_stands(h: float, hz: float) -> void:
	# No arcade a câmera fica baixa e de frente: arquibancadas laterais viram
	# paredes enormes no primeiro plano. Ali só a arquibancada de fundo aparece.
	var wide := Cfg.is_two_dimensional()
	var rows := 7 if wide else 6
	_build_stand(Vector3(0.0, 0.0, -(hz + 4.2)), 0.0, h * 2.0 + 9.0, rows)
	if wide:
		var side_len := hz * 2.0 + 9.0
		_build_stand(Vector3(-(h + 2.8), 0.0, 0.0), PI * 0.5, side_len, 6)
		_build_stand(Vector3(h + 2.8, 0.0, 0.0), -PI * 0.5, side_len, 6)
	else:
		# arcade: muro de fundo atrás de cada gol fecha o enquadramento
		_build_end_wall(-1.0, h, hz)
		_build_end_wall(1.0, h, hz)


func _build_end_wall(side: float, h: float, hz: float) -> void:
	var root := Node3D.new()
	root.position = Vector3(side * (h + 2.7), 0.0, 0.0)
	root.rotation.y = -PI * 0.5 * side
	add_child(root)
	var length := hz * 2.0 + 4.0
	_box(Vector3(length, 2.3, 0.4), Vector3(0.0, 1.15, 0.0), Art.textured(Art.TEX_METAL, Color(0.24, 0.28, 0.30), 0.85, Vector3(8, 1, 1)), root)
	for i in 3:
		_box(
			Vector3(2.3, 0.75, 0.06),
			Vector3(-length * 0.27 + float(i) * length * 0.27, 1.45, 0.23),
			Art.flat(AD_COLORS[i % AD_COLORS.size()].darkened(0.32), 0.8), root
		)
	_box(Vector3(length, 0.10, 0.44), Vector3(0.0, 2.31, 0.0), Art.emissive(Art.YELLOW, 0.35), root)
	var lab := _label3d("VÁRZEA FC", 52, Vector3(0.0, 0.52, 0.23), Art.CREAM, root)
	lab.pixel_size = 0.0040
	lab.outline_size = 6


func _build_stand(origin: Vector3, yaw: float, length: float, rows: int) -> void:
	var root := Node3D.new()
	root.name = "Stand"
	root.position = origin
	root.rotation.y = yaw
	add_child(root)

	var wall_h := 1.15
	var concrete := Art.textured(Art.TEX_CONCRETE, Color(0.40, 0.45, 0.44), 0.92, Vector3(12, 1, 1))
	# muro de frente, com faixa pintada
	_box(Vector3(length, wall_h, 0.5), Vector3(0.0, wall_h * 0.5, 0.55), concrete, root)
	_box(Vector3(length, 0.16, 0.08), Vector3(0.0, wall_h - 0.12, 0.82), Art.flat(Art.YELLOW, 0.7), root)

	var seat_xf: Array[Transform3D] = []
	var seat_col: Array[Color] = []
	var team_a: Color = Cfg.TEAM_A_COLOR
	var team_b: Color = Cfg.TEAM_B_COLOR
	# uniformes assados na malha: sem depender de dado por instância no shader
	# (o renderer de compatibilidade não entregou INSTANCE_CUSTOM como esperado)
	var outfits := [
		team_a.lightened(0.10), team_a.darkened(0.30),
		team_b.lightened(0.08), team_b.darkened(0.32),
		Color("#e8dfc8"), Color("#8f9a72"),
	]
	var buckets: Array = []
	for i in 18:
		buckets.append([])

	for r in rows:
		var y: float = wall_h + float(r) * ROW_RISE
		var z: float = -0.55 - float(r) * ROW_DEPTH
		# degrau
		_box(
			Vector3(length, ROW_RISE, ROW_DEPTH + 0.02),
			Vector3(0.0, y - ROW_RISE * 0.5, z - ROW_DEPTH * 0.5 + 0.05),
			Art.flat(Art.STAND_STEP, 0.95), root
		)
		_box(Vector3(length, 0.08, 0.07), Vector3(0.0, y + 0.01, z + 0.1), Art.flat(Art.APRON_DARK, 0.9), root)

		var n := int(length / SEAT_SPACING)
		for i in n:
			var x := -length * 0.5 + SEAT_SPACING * (float(i) + 0.5)
			if _is_aisle(x):
				continue
			# assento
			seat_xf.append(Transform3D(Basis.IDENTITY, Vector3(x, y + 0.30, z + 0.11)))
			var sect := int((x + length * 0.5) / 7.4)
			seat_col.append([
				Art.SEAT_NEUTRAL, team_a.darkened(0.25), Art.SEAT_NEUTRAL, team_b.darkened(0.28),
			][sect % 4])

			# torcida: maioria sentada, parte em pé, alguns de braços para cima
			var pose := 0
			var roll := randf()
			if roll > 0.88:
				pose = 2
			elif roll > 0.60:
				pose = 1
			var ci := 4
			var pick := randf()
			if pick < 0.22:
				ci = 0 if randf() < 0.62 else 1
			elif pick < 0.42:
				ci = 2 if randf() < 0.62 else 3
			elif pick < 0.52:
				ci = 5
			var sc := randf_range(0.90, 1.10)
			var basis := Basis(Vector3.UP, randf_range(-0.18, 0.18)).scaled(Vector3(sc, sc * randf_range(0.90, 1.04), sc))
			var jitter := Vector3(randf_range(-0.11, 0.11), 0.0, randf_range(-0.12, 0.12))
			var bucket: Array = buckets[pose * outfits.size() + ci]
			bucket.append(Transform3D(basis, Vector3(x, y + 0.30, z + 0.05) + jitter))

	# assentos num único MultiMesh
	if seat_xf.size() > 0:
		var seats := MultiMesh.new()
		seats.transform_format = MultiMesh.TRANSFORM_3D
		seats.use_colors = true
		seats.mesh = Art.box_mesh(0.44, 0.08, 0.38)
		seats.instance_count = seat_xf.size()
		for i in seat_xf.size():
			seats.set_instance_transform(i, seat_xf[i])
			seats.set_instance_color(i, seat_col[i])
		var smi := MultiMeshInstance3D.new()
		smi.multimesh = seats
		smi.material_override = _seat_material()
		smi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(smi)

	# torcida: uma MultiMesh por combinação (pose x uniforme)
	for idx in buckets.size():
		var list: Array = buckets[idx]
		if list.is_empty():
			continue
		var pose := idx / outfits.size()
		var ci := idx % outfits.size()
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = Art.spectator_baked(pose, outfits[ci])
		mm.instance_count = list.size()
		for i in list.size():
			mm.set_instance_transform(i, list[i])
			# tom por pessoa: a cor da instância multiplica o vértice, então o
			# conjunto ganha variação de pele/tecido sem virar arco-íris
			var v := randf_range(0.80, 1.0)
			mm.set_instance_color(i, Color(v * randf_range(0.96, 1.04), v, v * randf_range(0.94, 1.0)))
		var mmi := MultiMeshInstance3D.new()
		_mmmi_setup(mmi, mm, root)

	# torcedores de pé na grade: poucos e animados de verdade na comemoração
	var cheer_a := Art.spectator_baked(2, team_a.lightened(0.08))
	var cheer_b := Art.spectator_baked(2, team_b.lightened(0.05))
	var step := 5.2
	var cx := -length * 0.46
	var k := 0
	while cx < length * 0.46:
		var fan := MeshInstance3D.new()
		fan.mesh = cheer_a if k % 2 == 0 else cheer_b
		fan.material_override = _seat_material()
		fan.position = Vector3(cx, wall_h + 0.02, 0.28)
		fan.set_meta("base_y", wall_h + 0.02)
		fan.set_meta("phase", randf() * TAU)
		fan.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(fan)
		_cheer_nodes.append(fan)
		cx += step
		k += 1

	# corrimão no topo + divisórias de setor
	var top_y: float = wall_h + float(rows) * ROW_RISE
	var back_z: float = -0.55 - float(rows) * ROW_DEPTH
	_box(Vector3(length, 0.09, 0.09), Vector3(0.0, top_y + 0.95, back_z + 0.2), Art.flat(Art.STEEL, 0.5, 0.6), root)
	var posts := int(length / 2.4)
	for i in posts + 1:
		var px := -length * 0.5 + float(i) * (length / float(maxi(posts, 1)))
		_box(Vector3(0.05, 0.95, 0.05), Vector3(px, top_y + 0.48, back_z + 0.2), Art.flat(Art.STEEL, 0.5, 0.6), root)

	for a in _aisle_centers(length):
		_box(Vector3(AISLE_W, 0.04, 0.9), Vector3(a, top_y - 0.02, back_z + 0.55), Art.flat(Art.APRON_DARK, 0.9), root)
		_box(Vector3(0.06, 1.0, 0.06), Vector3(a - AISLE_W * 0.5, top_y + 0.5, back_z + 0.2), Art.flat(Art.STEEL, 0.5, 0.6), root)
		_box(Vector3(0.06, 1.0, 0.06), Vector3(a + AISLE_W * 0.5, top_y + 0.5, back_z + 0.2), Art.flat(Art.STEEL, 0.5, 0.6), root)




func _mmmi_setup(mmi: MultiMeshInstance3D, mm: MultiMesh, parent: Node3D) -> void:
	mmi.multimesh = mm
	mmi.material_override = _seat_material()
	# a torcida não projeta sombra: mil instâncias no shadow map custariam caro
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mmi)


func _aisle_centers(length: float) -> Array:
	var out: Array = []
	var k := int(length / AISLE_EVERY)
	for i in range(-k, k + 1):
		out.append(float(i) * AISLE_EVERY)
	return out


func _is_aisle(x: float) -> bool:
	var nearest := roundf(x / AISLE_EVERY) * AISLE_EVERY
	return absf(x - nearest) < AISLE_W * 0.6


# -------------------------------------------------------------------- placas

func _build_ads(h: float, hz: float) -> void:
	var board_w := 3.6
	var board_h := 0.88

	# fundo (-Z) e lateral direita/esquerda: viradas para o campo
	var brand_w := minf(9.5, h * 0.95)
	for z in [-hz - 1.5, hz + 1.5]:
		var facing := 0.0 if z < 0.0 else PI
		var x := -h - 1.0
		var k := 0
		while x < h + 1.0:
			# abre o meio da placa de fundo para o painel da marca
			if z < 0.0 and absf(x + board_w * 0.5) < brand_w * 0.5 + 0.4:
				x += board_w
				continue
			_ad_board(Vector3(x + board_w * 0.5, board_h * 0.5 + 0.02, z), facing, board_w, board_h, k)
			x += board_w
			k += 1

	# painel da marca no meio da placa de fundo (o placar ao vivo é o HUD)
	var panel := _box(Vector3(brand_w, board_h, 0.14), Vector3(0.0, board_h * 0.5 + 0.02, -hz - 1.44), Art.flat(Color("#0b1220"), 0.85))
	panel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_scoreboard_parts.append(panel)
	_scoreboard_parts.append(_box(Vector3(brand_w + 0.16, 0.07, 0.18), Vector3(0.0, board_h + 0.02, -hz - 1.42), Art.emissive(Art.YELLOW, 0.55)))
	_scoreboard_parts.append(_box(Vector3(brand_w + 0.16, 0.05, 0.18), Vector3(0.0, 0.03, -hz - 1.42), Art.emissive(Art.YELLOW, 0.55)))
	brand_label = _label3d("FUTCRAZY", 78, Vector3(0.0, board_h * 0.52, -hz - 1.36), Art.CREAM)
	brand_label.pixel_size = 0.0050
	brand_label.outline_size = 0
	_scoreboard_parts.append(brand_label)
	var sub := _label3d("ESTÁDIO DA VÁRZEA · 26", 26, Vector3(0.0, board_h * 0.22, -hz - 1.36), Art.YELLOW)
	sub.outline_size = 0
	_scoreboard_parts.append(sub)

	for side in [-1.0, 1.0]:
		var s: float = side
		var yaw := -PI * 0.5 * s
		var z := -hz + 1.2
		var k := 2
		while z < hz - 1.2:
			_ad_board(Vector3(s * (h + 1.5), board_h * 0.5 + 0.02, z + board_w * 0.5), yaw, board_w, board_h, k)
			z += board_w
			k += 1


func _ad_board(pos: Vector3, yaw: float, w: float, h: float, k: int) -> void:
	var root := Node3D.new()
	root.position = pos
	root.rotation.y = yaw
	add_child(root)
	var base: Color = AD_COLORS[k % AD_COLORS.size()]
	_box(Vector3(w - 0.08, h, 0.10), Vector3.ZERO, Art.flat(base.darkened(0.32), 0.75), root)
	_box(Vector3(w - 0.2, 0.12, 0.02), Vector3(0.0, h * 0.28, 0.06), Art.emissive(base.lightened(0.45), 0.45), root)
	_box(Vector3(w - 0.2, 0.06, 0.02), Vector3(0.0, -h * 0.30, 0.06), Art.flat(Art.CREAM, 0.7), root)
	var label := _label3d(AD_TEXTS[k % AD_TEXTS.size()], 44, Vector3(0.0, -0.01, 0.07), Art.CREAM, root)
	label.pixel_size = 0.0052
	label.outline_size = 6


# --------------------------------------------------------------------- banco

func _build_benches(h: float, _hz: float) -> void:
	for side in [-1.0, 1.0]:
		var s: float = side
		var root := Node3D.new()
		# banco do lado de FUNDO: no arcade a câmera olha de frente, então o banco
		# no primeiro plano virava uma barraca de lona tapando o campo
		root.position = Vector3(s * h * 0.45, 0.0, -(Cfg.view_half_z() + 2.6))
		add_child(root)

		var shell := Art.flat(Color("#22303a"), 0.85)
		# banco: assento baixo, encosto e cobertura de lona
		_box(Vector3(3.9, 0.42, 0.60), Vector3(0.0, 0.34, 0.05), Art.flat(Color("#2c3d49"), 0.9), root)
		_box(Vector3(3.9, 0.16, 0.12), Vector3(0.0, 0.63, 0.36), Art.flat(Color("#1a2731"), 0.85), root)
		_box(Vector3(4.6, 0.12, 2.0), Vector3(0.0, 2.10, -0.30), Art.textured(Art.TEX_METAL, Color(0.4, 0.44, 0.47), 0.7, Vector3(6, 1, 1)), root)
		for px in [-2.0, 2.0]:
			_box(Vector3(0.10, 2.0, 0.10), Vector3(px, 1.05, -1.15), Art.flat(Art.STEEL, 0.5, 0.6), root)
		_box(Vector3(4.6, 0.35, 0.06), Vector3(0.0, 1.95, 0.68), Art.flat(Color("#c93a2e"), 0.9), root)

		var shirt: Color = Cfg.TEAM_A_COLOR if s < 0.0 else Cfg.TEAM_B_COLOR
		var sub_mesh := Art.spectator_baked(0, shirt)
		for i in 3:
			var mi := MeshInstance3D.new()
			mi.mesh = sub_mesh
			mi.material_override = _seat_material()
			mi.position = Vector3(-1.2 + float(i) * 1.2, 0.02, -0.05)
			root.add_child(mi)


# --------------------------------------------------------------------- props

func _build_props(h: float, hz: float) -> void:
	# mascote e troféu continuam, mas agora com pedestal e composição
	# mascote e troféu vão para os cantos de fundo: no primeiro plano eles
	# brigavam com o banco e com a leitura do campo
	var mx: float = -h * 0.86
	var mz: float = -(hz + 3.1)
	var mascot := _add_glb("res://assets/models/mascot.glb", Vector3(mx, 0.0, mz), 1.1)
	if mascot != null:
		mascot.name = "Mascot"
		mascot.rotation.y = PI * 0.5
	_box(Vector3(1.5, 0.3, 1.5), Vector3(mx, 0.15, mz), Art.flat(Color("#24323b"), 0.85))

	var tx: float = h * 0.86
	var trophy := _add_glb("res://assets/models/trophy.glb", Vector3(tx, 0.92, mz), 1.3)
	if trophy != null:
		trophy.name = "Trophy"
	_box(Vector3(0.9, 0.9, 0.9), Vector3(tx, 0.45, mz), Art.flat(Color("#2b3a45"), 0.8))

	# suportes de bola e cones na lateral
	var rack_x: float = h + 2.0
	_box(Vector3(0.08, 0.55, 1.2), Vector3(rack_x, 0.28, hz - 3.4), Art.flat(Art.STEEL, 0.5, 0.6))
	_box(Vector3(0.08, 0.55, 1.2), Vector3(rack_x, 0.28, hz - 1.8), Art.flat(Art.STEEL, 0.5, 0.6))
	_box(Vector3(0.08, 0.08, 2.4), Vector3(rack_x, 0.55, hz - 2.6), Art.flat(Art.STEEL, 0.5, 0.6))
	for i in 3:
		var ball := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.16
		sm.height = 0.32
		sm.radial_segments = 12
		sm.rings = 6
		ball.mesh = sm
		ball.material_override = Art.flat(Color("#f2f0e8"), 0.7)
		ball.position = Vector3(rack_x, 0.72, hz - 3.4 + float(i) * 0.8)
		add_child(ball)

	var cone_mat := Art.flat(Color("#f97316"), 0.8)
	for i in 4:
		var cone := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.02
		cm.bottom_radius = 0.17
		cm.height = 0.34
		cm.radial_segments = 10
		cone.mesh = cm
		cone.material_override = cone_mat
		cone.position = Vector3(-h + 1.2 + float(i % 2) * 0.8, 0.17, -hz + 1.0 + float(i / 2) * 0.8)
		add_child(cone)

	# cinegrafista no canto, longe do centro do quadro
	var cam_root := Node3D.new()
	cam_root.position = Vector3(h + 2.6, 0.0, -(hz + 2.2))
	cam_root.rotation.y = -PI * 0.35
	add_child(cam_root)
	_box(Vector3(0.7, 0.08, 0.7), Vector3(0.0, 0.04, 0.0), Art.flat(Color("#1f2933"), 0.9), cam_root)
	for lx in [-0.26, 0.26]:
		for lz in [-0.26, 0.26]:
			_box(Vector3(0.05, 1.35, 0.05), Vector3(lx, 0.68, lz), Art.flat(Color("#38454f"), 0.7, 0.4), cam_root)
	_box(Vector3(0.6, 0.42, 0.3), Vector3(0.0, 1.4, 0.08), Art.flat(Color("#151b21"), 0.6), cam_root)
	_box(Vector3(0.28, 0.28, 0.44), Vector3(0.0, 1.4, -0.18), Art.flat(Color("#2d3741"), 0.45), cam_root)


func _build_corner_flags(h: float, hz: float) -> void:
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var x: float = (h + 0.35) * float(sx)
			var z: float = (hz + 0.35) * float(sz)
			_box(Vector3(0.05, 1.45, 0.05), Vector3(x, 0.72, z), Art.flat(Color("#e8e4d8"), 0.6))
			var pivot := Node3D.new()
			pivot.position = Vector3(x, 1.38, z)
			add_child(pivot)
			var flag := _box(Vector3(0.52, 0.34, 0.02), Vector3(0.26, 0.0, 0.0), Art.flat(Art.YELLOW, 0.75), pivot)
			flag.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_flags.append(pivot)


# --------------------------------------------------------------- refletores

func _build_floodlights(h: float, hz: float) -> void:
	var spots := [
		Vector3(-(h + 10.0), 0.0, -(hz + 12.0)),
		Vector3(h + 10.0, 0.0, -(hz + 12.0)),
		Vector3(-(h + 12.0), 0.0, hz + 6.0),
		Vector3(h + 12.0, 0.0, hz + 6.0),
	]
	for i in spots.size():
		var root := Node3D.new()
		root.position = spots[i]
		add_child(root)
		_box(Vector3(0.34, 11.0, 0.34), Vector3(0.0, 5.5, 0.0), Art.flat(Color("#2f3a44"), 0.6, 0.5), root)
		_box(Vector3(3.0, 0.16, 0.16), Vector3(0.0, 10.4, 0.0), Art.flat(Color("#3a4650"), 0.6, 0.5), root)
		# painel de lâmpadas inclinado para o campo
		var bank := Node3D.new()
		bank.position = Vector3(0.0, 11.15, 0.0)
		bank.rotation.x = deg_to_rad(24.0)
		root.add_child(bank)
		_box(Vector3(3.2, 0.14, 1.3), Vector3(0.0, 0.0, 0.0), Art.flat(Color("#1c242b"), 0.7), bank)
		for c in 5:
			_box(
				Vector3(0.44, 0.10, 0.34),
				Vector3(-1.2 + float(c) * 0.6, 0.12, 0.0),
				Art.emissive(Color("#fff6d8"), 2.2), bank
			)


# --------------------------------------------------------------------- placar

func set_scoreboard_visible(v: bool) -> void:
	if v == _scoreboard_visible:
		return
	_scoreboard_visible = v
	for n in _scoreboard_parts:
		if is_instance_valid(n):
			n.visible = v


# --------------------------------------------------------------------- luzes

func _build_lights() -> void:
	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	# sol baixo de fim de tarde: sombras longas e leitura de volume nas arquibancadas
	sun.rotation_degrees = Vector3(-38.0, -32.0, 0.0)
	sun.light_color = Color("#ffe3b8")
	sun.light_energy = 1.45
	sun.shadow_enabled = true
	sun.shadow_blur = 1.8
	sun.shadow_bias = 0.04
	sun.shadow_normal_bias = 1.4
	sun.directional_shadow_max_distance = 72.0
	sun.light_angular_distance = 0.9
	sun.light_specular = 0.6
	add_child(sun)

	# preenchimento frio do lado oposto: separa o time vermelho do fundo
	var fill := DirectionalLight3D.new()
	fill.name = "Fill"
	fill.rotation_degrees = Vector3(-24.0, 148.0, 0.0)
	fill.light_color = Color("#bcd6ff")
	fill.light_energy = 0.38
	fill.shadow_enabled = false
	fill.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	add_child(fill)


# ------------------------------------------------------------------ animação

func cheer(amount: float) -> void:
	_cheer = maxf(_cheer, clampf(amount, 0.0, 1.0))


func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	if _cheer > 0.0:
		_cheer = maxf(0.0, _cheer - delta * 0.45)
	var t := Time.get_ticks_msec() * 0.001
	for i in _flags.size():
		_flags[i].rotation.y = sin(t * 2.4 + float(i) * 1.7) * 0.5
	if _cheer > 0.001:
		for fan in _cheer_nodes:
			if not is_instance_valid(fan):
				continue
			var phase: float = fan.get_meta("phase")
			var base: float = fan.get_meta("base_y")
			var pump := absf(sin(t * 9.0 + phase))
			fan.position.y = base + _cheer * pump * 0.30
			fan.rotation.z = sin(t * 9.0 + phase) * 0.10 * _cheer
	elif _cheer_nodes.size() > 0:
		for fan in _cheer_nodes:
			if is_instance_valid(fan):
				fan.position.y = fan.get_meta("base_y")
				fan.rotation.z = 0.0


# ------------------------------------------------------------------- limpeza

func _add_glb(path: String, pos: Vector3, scale_mult: float) -> Node3D:
	if not ResourceLoader.exists(path):
		return null
	var packed := load(path) as PackedScene
	if packed == null:
		return null
	var inst := packed.instantiate() as Node3D
	if inst == null:
		return null
	inst.position = pos
	inst.scale = Vector3.ONE * scale_mult
	add_child(inst)
	return inst


## Remove a geometria montada (troca de modo / reconstrução do estádio).
func clear() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	center_circle = null
	_flags.clear()
	_cheer_nodes.clear()
	_scoreboard_parts.clear()
	_scoreboard_visible = true
	_cheer = 0.0
