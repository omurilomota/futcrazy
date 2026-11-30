class_name SkyEvents
extends Node3D

## Painel de eventos no céu do estádio.
##
## Em vez de um banner no meio da tela, o evento vira um letreiro 3D preso ao
## alto do cenário: um "telão de várzea" acima do gramado, na faixa do topo do
## quadro. A posição é recalculada a partir da câmera ortográfica todo frame, o
## que mantém o letreiro no mesmo lugar de leitura no arcade (câmera lateral) e
## no 5x5 (câmera isométrica), em qualquer proporção de tela — e sempre acima
## dos jogadores, da bola e da jogada.
##
## Estados:
##   aviso   PREPARE-SE + contagem (o letreiro pisca de leve);
##   ativo   nome do evento (ou combo "A + B") + tempo restante discreto e uma
##           barra de tempo embaixo;
##   oculto  some com fade curto.
##
## Sem `no_depth_test` o telhado da arquibancada comeria o texto; com ele o
## letreiro desenha por cima do cenário, mas nunca no meio do campo.

## O letreiro é uma faixa fina no alto do quadro: topo em 3,5% da tela, altura
## de 8,5%, começando à direita do placar (que fica no canto superior esquerdo).
## Nessa faixa só existe arquibancada/céu nos dois modos, então nenhum jogador,
## bola ou jogada fica atrás do letreiro.
const TOP_EDGE := 0.035
## Começa à direita do placar (que ocupa a esquerda do topo).
const LEFT_FRACTION := 0.605
const RIGHT_FRACTION := 0.975
const HEIGHT_FRACTION := 0.085
const DISTANCE := 24.0
const FADE_SPEED := 6.5
const ACCENT_W := 0.016

var camera: Camera3D

var _root: Node3D
var _content: Node3D
var _board: MeshInstance3D
var _accent: MeshInstance3D
var _top_line: MeshInstance3D
var _bottom_line: MeshInstance3D
var _bar: MeshInstance3D
var _title: Label3D
var _status: Label3D

var _board_w := 10.0
var _board_h := 1.6
var _alpha := 0.0
var _target_alpha := 0.0
var _pop := 1.0
var _progress := 0.0
var _accent_color := Color("#f5c542")
var _warning := false
var _title_text := ""
var _status_text := ""
var _clock := 0.0


func _ready() -> void:
	_build()
	visible = false
	set_process(false)


func setup(cam: Camera3D) -> void:
	camera = cam
	visible = _alpha > 0.01


# ------------------------------------------------------------------ construção

func _mat(color: Color, unshaded := true) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED if unshaded else BaseMaterial3D.SHADING_MODE_PER_PIXEL
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.no_depth_test = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.disable_receive_shadows = true
	return m


func _quad(name: String, color: Color, z: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = name
	mi.mesh = QuadMesh.new()
	mi.material_override = _mat(color)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position.z = z
	return mi


func _label(size: int, z: float, tracking: float) -> Label3D:
	var l := Label3D.new()
	l.font_size = size
	l.pixel_size = 0.01
	l.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	l.no_depth_test = true
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.outline_size = 14
	l.outline_modulate = Color(0.04, 0.05, 0.04, 0.95)
	l.font = UiTheme.display_font(tracking, 1.05)
	l.position.z = z
	l.render_priority = 2
	return l


func _build() -> void:
	_root = Node3D.new()
	_root.name = "Board"
	add_child(_root)

	_content = Node3D.new()
	_root.add_child(_content)

	# ordem de desenho: fundo, faixas, barra, texto
	_board = _quad("Backing", Color(0.035, 0.06, 0.045, 0.92), 0.0)
	_content.add_child(_board)

	_accent = _quad("Accent", _accent_color, 0.004)
	_content.add_child(_accent)

	_top_line = _quad("TopLine", Color(0.96, 0.77, 0.26, 0.95), 0.004)
	_content.add_child(_top_line)

	_bottom_line = _quad("BottomLine", Color(0.96, 0.90, 0.78, 0.16), 0.004)
	_content.add_child(_bottom_line)

	_bar = _quad("Bar", _accent_color, 0.006)
	_content.add_child(_bar)

	_title = _label(96, 0.010, 3.0)
	_content.add_child(_title)

	_status = _label(44, 0.012, 2.0)
	_content.add_child(_status)


# ---------------------------------------------------------------------- API

## Evento anunciado, ainda não valendo. `seconds_left` é a contagem regressiva.
func show_warning(title: String, seconds_left: float, color: Color) -> void:
	_apply(title, "PREPARE-SE  %.1fs" % maxf(seconds_left, 0.0), color, 0.0, true)


## Evento valendo: nome, tempo restante e progresso (0..1) na barra.
func show_active(title: String, seconds_left: float, progress: float, color: Color) -> void:
	_apply(title, "ATIVO  %.1fs" % maxf(seconds_left, 0.0), color, clampf(progress, 0.0, 1.0), false)


func clear() -> void:
	_target_alpha = 0.0
	_title_text = ""
	_status_text = ""
	if _alpha <= 0.01:
		visible = false


func _apply(title: String, status: String, color: Color, progress: float, warning: bool) -> void:
	var changed := title != _title_text
	_title_text = title
	_status_text = status
	_accent_color = color
	_progress = progress
	_warning = warning
	_title.text = title
	_status.text = status
	_set_material_color(_accent, color)
	_set_material_color(_bar, color)
	_set_material_color(_top_line, color.lightened(0.25))
	_target_alpha = 1.0
	if changed:
		_pop = 1.13
		_clock = 0.0
	set_process(true)


func _set_material_color(mi: MeshInstance3D, color: Color) -> void:
	var m := mi.material_override as StandardMaterial3D
	if m != null:
		m.albedo_color = Color(color.r, color.g, color.b, color.a)


# ------------------------------------------------------------------ layout

func _aspect() -> float:
	var vp := get_viewport()
	if vp == null:
		return 16.0 / 9.0
	var s := vp.get_visible_rect().size
	if s.x < 1.0 or s.y < 1.0:
		return 16.0 / 9.0
	return s.x / s.y


## Coloca o letreiro na faixa do topo do quadro, sempre de frente para a câmera.
## A câmera é ortográfica, então a distância não muda o tamanho — ela só define
## que o letreiro fica na frente do cenário (e nunca entre a bola e a câmera).
func _layout() -> void:
	if camera == null:
		return
	var basis := camera.global_transform.basis.orthonormalized()
	var half_h := camera.size * 0.5
	var half_w := half_h * _aspect()
	var full_w := half_w * 2.0
	_board_w = full_w * (RIGHT_FRACTION - LEFT_FRACTION)
	_board_h = clampf(camera.size * HEIGHT_FRACTION, 0.7, 2.2)

	var center_x := ((LEFT_FRACTION + RIGHT_FRACTION) * 0.5 - 0.5) * full_w
	var center_y := half_h - TOP_EDGE * 2.0 * half_h - _board_h * 0.5
	var origin := camera.global_position + basis.x * center_x + basis.y * center_y - basis.z * DISTANCE
	_root.global_transform = Transform3D(basis, origin)
	_content.scale = Vector3(1.0, _pop, 1.0)

	_set_quad(_board, _board_w, _board_h, Vector3.ZERO, _alpha * 0.96)
	_set_quad(_accent, _board_w * ACCENT_W, _board_h * 0.88,
		Vector3(-_board_w * 0.5 + _board_w * ACCENT_W * 0.5, 0.0, 0.004), _alpha)
	_set_quad(_top_line, _board_w, _board_h * 0.055,
		Vector3(0.0, _board_h * 0.5 - _board_h * 0.0275, 0.004), _alpha)
	_set_quad(_bottom_line, _board_w, _board_h * 0.02,
		Vector3(0.0, -_board_h * 0.5 + _board_h * 0.01, 0.004), _alpha * 0.6)

	var bar_h := _board_h * 0.055
	var bar_w := maxf(_board_w * _progress, 0.001)
	_set_quad(_bar, bar_w, bar_h,
		Vector3(-_board_w * 0.5 + bar_w * 0.5, -_board_h * 0.5 + bar_h * 0.5, 0.006), _alpha)

	# faixa: nome à esquerda, estado/tempo à direita (o tempo é discreto)
	var pad := _board_w * 0.022
	var title_w := _board_w * 0.64
	var status_w := _board_w * 0.26
	_title.width = maxf(title_w, 1.0)
	# combos longos não podem estourar a faixa nem invadir o tempo: mede a
	# largura real do texto na fonte e encolhe só o necessário
	var base_px := _board_h * 0.46 / 96.0
	# largura média de um caractere em caixa alta = ~0,037 da largura da faixa
	var per_char := _board_w * 0.037
	var fit := clampf(title_w * 0.95 / maxf(per_char * maxf(float(_title_text.length()), 1.0), 0.001), 0.6, 1.0)
	_title.pixel_size = base_px * fit
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_title.position = Vector3(-_board_w * 0.5 + pad + title_w * 0.5, 0.0, _title.position.z)
	_title.modulate = Color(0.96, 0.92, 0.81, _alpha)

	_status.width = maxf(status_w, 1.0)
	_status.pixel_size = _board_h * 0.26 / 44.0
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_status.position = Vector3(_board_w * 0.5 - pad - status_w * 0.5, 0.0, _status.position.z)
	var status_alpha := _alpha
	if _warning:
		status_alpha *= 0.62 + 0.38 * absf(sin(_clock * 7.0))
	_status.modulate = Color(_accent_color.lightened(0.35), status_alpha)


func _set_quad(mi: MeshInstance3D, w: float, h: float, pos: Vector3, alpha: float) -> void:
	mi.scale = Vector3(maxf(w, 0.001), maxf(h, 0.001), 1.0)
	mi.position = pos
	var m := mi.material_override as StandardMaterial3D
	if m != null:
		m.albedo_color.a = clampf(alpha, 0.0, 1.0)
	mi.visible = alpha > 0.004


func _process(delta: float) -> void:
	_clock += delta
	_alpha = move_toward(_alpha, _target_alpha, delta * FADE_SPEED)
	_pop = move_toward(_pop, 1.0, delta * 1.8)
	visible = _alpha > 0.004
	if not visible:
		set_process(false)
		return
	_layout()
