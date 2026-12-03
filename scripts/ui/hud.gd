class_name Hud
extends CanvasLayer

## HUD de partida no estilo de transmissao esportiva de varzea.
##
## Hierarquia enxuta: placar + cronometro (topo), tarja do modo, mensagens de
## lance (GOL!, contagem, LATERAL!) e o rodape de controles. Eventos e power-ups
## NÃO aparecem aqui: eles vivem no letreiro 3D do ceu (`SkyEvents`), para a tela
## nao competir com a partida.
##
## Todo o desenho e chapado, com a paleta do jogo (UiTheme).

var root: Control
## Notificações laterais (independentes do banner de evento).
var feed: EventFeed
var mode_label: Label
var hint: Label
var message: Label
## Canal próprio de MEMES BR sempre-ligados, durante o jogo (não anuncia evento).
var meme_label: Label

var _plate: Control
var _team_a: Label
var _team_b: Label
var _score: Label
var _clock: Label
var _flash: ColorRect

var _message_time := 0.0
var _message_dur := 1.0
var _flash_time := 0.0
var _flash_dur := 0.5
var _flash_strength := 0.0
var _meme_time := 0.0


func _ready() -> void:
	layer = 10

	root = Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	_build_scoreboard()
	_build_message()
	_build_mode_chip()
	_build_hint()
	_build_meme()

	feed = EventFeed.new()
	feed.name = "EventFeed"
	root.add_child(feed)

	_flash = ColorRect.new()
	_flash.color = Color(1.0, 1.0, 1.0, 0.0)
	_flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_flash)

	set_score(0, 0)
	set_clock(Cfg.MATCH_TIME)


# ---------------------------------------------------------------- construcao

func _build_scoreboard() -> void:
	var holder := Control.new()
	# placar no canto superior esquerdo, como a marca de transmissao: a faixa do
	# topo, à direita, fica livre para o letreiro de eventos do ceu
	holder.set_anchors_preset(Control.PRESET_TOP_LEFT)
	holder.offset_left = 18.0
	holder.offset_right = 578.0
	holder.offset_top = 14.0
	holder.offset_bottom = 118.0
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(holder)

	_plate = Plate.new()
	_plate.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(_plate)

	_team_a = _text(holder, 20, UiTheme.CREAM, 2.0, 0.7)
	_team_a.position = Vector2(10.0, 14.0)
	_team_a.size = Vector2(180.0, 42.0)
	_team_a.text = Cfg.TEAM_A_NAME

	_team_b = _text(holder, 20, UiTheme.CREAM, 2.0, 0.7)
	_team_b.position = Vector2(370.0, 14.0)
	_team_b.size = Vector2(180.0, 42.0)
	_team_b.text = Cfg.TEAM_B_NAME

	_score = _text(holder, 40, UiTheme.WHITE, 2.0, 1.1)
	_score.position = Vector2(190.0, 4.0)
	_score.size = Vector2(180.0, 56.0)
	_score.text = "0  x  0"

	_clock = _text(holder, 19, UiTheme.INK, 1.5, 0.8)
	_clock.position = Vector2(220.0, 78.0)
	_clock.size = Vector2(120.0, 24.0)
	_clock.text = "02:00"


func _text(parent: Control, size: int, color: Color, tracking: float, embolden: float) -> Label:
	var l := Label.new()
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_font_override("font", UiTheme.display_font(tracking, embolden))
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l


func _build_message() -> void:
	# acima dos jogadores e so sobre o painel decorativo do estadio: o contorno
	# grosso do banner_text garante leitura sem precisar de uma caixa na tela
	message = UiTheme.banner_text(96)
	message.set_anchors_preset(Control.PRESET_CENTER)
	message.offset_left = -520.0
	message.offset_right = 520.0
	message.offset_top = -130.0
	message.offset_bottom = 50.0
	root.add_child(message)


func _build_mode_chip() -> void:
	var chip := Control.new()
	chip.set_anchors_preset(Control.PRESET_TOP_LEFT)
	chip.offset_left = 18.0
	chip.offset_top = 124.0
	chip.offset_right = 258.0
	chip.offset_bottom = 158.0
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chip.draw.connect(func() -> void:
		var w := chip.size.x
		var h := chip.size.y
		chip.draw_rect(Rect2(0.0, 0.0, w, h), Color(UiTheme.INK.r, UiTheme.INK.g, UiTheme.INK.b, 0.8))
		chip.draw_rect(Rect2(0.0, 0.0, 4.0, h), UiTheme.YELLOW)
	)
	root.add_child(chip)

	mode_label = Label.new()
	mode_label.position = Vector2(12.0, 0.0)
	mode_label.size = Vector2(230.0, 34.0)
	mode_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	mode_label.add_theme_font_size_override("font_size", 13)
	mode_label.add_theme_color_override("font_color", UiTheme.CREAM)
	mode_label.add_theme_font_override("font", UiTheme.display_font(1.6, 0.5))
	mode_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chip.add_child(mode_label)


func _build_hint() -> void:
	var bar := Control.new()
	bar.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bar.offset_top = -46.0
	bar.offset_bottom = 0.0
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.draw.connect(func() -> void:
		bar.draw_rect(Rect2(Vector2.ZERO, bar.size), Color(UiTheme.INK.r, UiTheme.INK.g, UiTheme.INK.b, 0.82))
		bar.draw_line(Vector2(0.0, 0.0), Vector2(bar.size.x, 0.0), Color(UiTheme.CREAM.r, UiTheme.CREAM.g, UiTheme.CREAM.b, 0.18), 1.0)
	)
	root.add_child(bar)

	hint = Label.new()
	hint.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hint.add_theme_font_size_override("font_size", 14)
	hint.add_theme_color_override("font_color", UiTheme.CREAM_DIM)
	hint.add_theme_font_override("font", UiTheme.display_font(1.2, 0.3))
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_child(hint)


func _build_meme() -> void:
	# canal separado de MEMES BR sempre-ligados, durante o jogo (não anuncia evento)
	meme_label = UiTheme.banner_text(44)
	meme_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	meme_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	meme_label.set_anchors_preset(Control.PRESET_CENTER)
	meme_label.offset_left = -520.0
	meme_label.offset_right = 520.0
	meme_label.offset_top = 96.0
	meme_label.offset_bottom = 180.0
	meme_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	meme_label.modulate.a = 0.0
	meme_label.text = ""
	root.add_child(meme_label)


# -------------------------------------------------------------------- API

func set_score(a: int, b: int) -> void:
	if _score != null:
		_score.text = "%d  x  %d" % [a, b]


func set_clock(t: float) -> void:
	if _clock == null:
		return
	var tt := maxf(t, 0.0)
	_clock.text = "%02d:%02d" % [int(tt) / 60, int(tt) % 60]


func set_mode_label(text: String) -> void:
	if mode_label != null:
		mode_label.text = text


func set_hint(text: String) -> void:
	if hint != null:
		hint.text = text


func flash(text: String, color: Color, seconds := 1.6) -> void:
	if message == null:
		return
	message.text = text
	message.add_theme_color_override("font_color", color)
	message.pivot_offset = message.size * 0.5
	message.scale = Vector2(1.25, 1.25)
	var tw := create_tween()
	tw.tween_property(message, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_message_time = seconds
	_message_dur = maxf(seconds, 0.01)
	message.modulate.a = 1.0


func clear_message() -> void:
	if message != null:
		message.text = ""
	_message_time = 0.0


## Meme BR sempre-ligado, DURANTE o jogo; efêmero; NÃO anuncia evento; canal próprio.
func meme(text: String, seconds := 1.1) -> void:
	if meme_label == null or text == "":
		return
	meme_label.text = text
	meme_label.modulate.a = 1.0
	_meme_time = seconds


func set_ui_visible(v: bool) -> void:
	if root != null:
		root.visible = v


func flash_screen(color: Color, strength := 0.4) -> void:
	var scale := Settings.flash_scale() if Settings != null else 1.0
	_flash_strength = clampf(strength * scale, 0.0, 1.0)
	_flash_dur = 0.45
	_flash_time = _flash_dur
	if _flash != null:
		_flash.color = Color(color.r, color.g, color.b, _flash_strength)


# ---------------------------------------------------------------- processo

func _process(delta: float) -> void:
	if _meme_time > 0.0 and meme_label != null:
		_meme_time -= delta
		meme_label.modulate.a = clampf(_meme_time / 0.35, 0.0, 1.0)
		if _meme_time <= 0.0:
			meme_label.text = ""

	if _message_time > 0.0:
		_message_time -= delta
		message.modulate.a = clampf(_message_time / maxf(_message_dur * 0.5, 0.01), 0.0, 1.0)
		if _message_time <= 0.0:
			message.text = ""

	if _flash_time > 0.0:
		_flash_time = maxf(0.0, _flash_time - delta)
		if _flash != null:
			_flash.color.a = _flash_strength * (_flash_time / _flash_dur)


## Placar em blocos: time A | numero | time B, com aba de cronometro embaixo.
class Plate extends Control:
	func _draw() -> void:
		var w := size.x
		var bar_h := 74.0
		var cut := 12.0
		var ink := Color(UiTheme.INK.r, UiTheme.INK.g, UiTheme.INK.b, 0.94)
		var a := Cfg.TEAM_A_COLOR.darkened(0.45)
		var b := Cfg.TEAM_B_COLOR.darkened(0.45)

		# aba do cronometro (desenhada primeiro, atras da barra)
		var tab := PackedVector2Array([
			Vector2(w * 0.5 - 62.0, bar_h - 2.0),
			Vector2(w * 0.5 + 62.0, bar_h - 2.0),
			Vector2(w * 0.5 + 62.0, bar_h + 22.0),
			Vector2(w * 0.5 + 54.0, bar_h + 30.0),
			Vector2(w * 0.5 - 54.0, bar_h + 30.0),
			Vector2(w * 0.5 - 62.0, bar_h + 22.0),
		])
		draw_colored_polygon(tab, UiTheme.YELLOW)

		# barra principal com cantos chanfrados
		var bar := PackedVector2Array([
			Vector2(cut, 0.0),
			Vector2(w - cut, 0.0),
			Vector2(w, cut),
			Vector2(w, bar_h - cut),
			Vector2(w - cut, bar_h),
			Vector2(cut, bar_h),
			Vector2(0.0, bar_h - cut),
			Vector2(0.0, cut),
		])
		draw_colored_polygon(bar, ink)
		draw_rect(Rect2(0.0, 0.0, 190.0, bar_h), a)
		draw_rect(Rect2(370.0, 0.0, w - 370.0, bar_h), b)

		# faixa superior amarela: assinatura de transmissao
		draw_rect(Rect2(0.0, 0.0, w, 3.0), UiTheme.YELLOW)
		# borda creme
		var outline := bar.duplicate()
		outline.append(bar[0])
		draw_polyline(outline, UiTheme.CREAM, 2.0)
		# separadores
		draw_line(Vector2(190.0, 4.0), Vector2(190.0, bar_h), Color(UiTheme.CREAM.r, UiTheme.CREAM.g, UiTheme.CREAM.b, 0.35), 1.5)
		draw_line(Vector2(370.0, 4.0), Vector2(370.0, bar_h), Color(UiTheme.CREAM.r, UiTheme.CREAM.g, UiTheme.CREAM.b, 0.35), 1.5)
		# faixas de cor dos times nas pontas
		draw_rect(Rect2(0.0, bar_h - 4.0, 190.0, 4.0), Cfg.TEAM_A_COLOR)
		draw_rect(Rect2(370.0, bar_h - 4.0, w - 370.0, 4.0), Cfg.TEAM_B_COLOR)
