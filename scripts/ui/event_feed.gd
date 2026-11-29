class_name EventFeed
extends Control

## Notificações laterais no estilo "transmissão de várzea perdida no controle".
##
## Independente do banner do HUD:
##   banner  = o que está valendo agora (regra do evento);
##   feed    = o que acabou de acontecer (comentário curto e engraçado).
##
## Cartões entram pela direita, ficam ~3,4 s e saem. No máximo MAX_VISIBLE na
## tela e no máximo MAX_QUEUE esperando — o objetivo é dar personalidade, não
## cobrir a partida.

const MAX_VISIBLE := 3
const MAX_QUEUE := 4
const CARD_W := 342.0
const CARD_H := 70.0
const GAP := 8.0
const TOP := 220.0
const LIFE := 3.4
const DEDUPE_SECONDS := 1.5

const HEADERS := {
	"caos": "ALERTA DE CAOS",
	"evento": "PLANTÃO DO FUTCRAZY",
	"lance": "NA TRANSMISSÃO",
}

var _queue: Array = []
var _cards: Array[Control] = []
var _last_title_ms: Dictionary = {}


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## Enfileira uma notificação. `kind` = "caos", "evento" ou "lance".
func announce(kind: String, title: String, body: String, color: Color) -> void:
	if title == "":
		return
	# o mesmo título não pisca duas vezes em sequência
	var now := Time.get_ticks_msec()
	if now - int(_last_title_ms.get(title, -1000000)) < int(DEDUPE_SECONDS * 1000.0):
		return
	_last_title_ms[title] = now
	if _queue.size() >= MAX_QUEUE:
		return
	_queue.append({"kind": kind, "title": title, "body": body, "color": color})
	_pump()


func _process(delta: float) -> void:
	_pump()
	for card in _cards.duplicate():
		if not is_instance_valid(card) or card.get_meta("dying", false):
			continue
		card.set_meta("life", float(card.get_meta("life", LIFE)) - delta)
		if float(card.get_meta("life", LIFE)) <= 0.0:
			_dismiss(card)
	_layout(delta)


## Limpa tudo (kickoff, revanche, volta ao menu). Nenhuma notificação sobrevive
## ao fim de uma partida.
func clear() -> void:
	_queue.clear()
	for card in _cards:
		if is_instance_valid(card):
			card.queue_free()
	_cards.clear()


func _pump() -> void:
	while _queue.size() > 0 and _live_count() < MAX_VISIBLE:
		var entry: Dictionary = _queue.pop_front()
		_spawn(entry)


func _live_count() -> int:
	var n := 0
	for card in _cards:
		if is_instance_valid(card) and not card.get_meta("dying", false):
			n += 1
	return n


func _spawn(entry: Dictionary) -> void:
	var color: Color = entry.get("color", Color("#fde68a"))
	var card := Control.new()
	card.size = Vector2(CARD_W, CARD_H)
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.position = Vector2(_viewport_width() + 40.0, TOP + float(_cards.size()) * (CARD_H + GAP))
	card.modulate.a = 0.0
	card.set_meta("life", LIFE)
	card.set_meta("dying", false)
	card.set_meta("accent", color)
	card.draw.connect(_paint_card.bind(card, entry, color))
	add_child(card)
	_make_labels(card, entry, color)
	_cards.append(card)

	# bind_node: se o cartão for liberado (clear()), o tween morre junto
	var tw := create_tween().bind_node(card).set_parallel(true)
	tw.tween_property(card, "position:x", _target_x(), 0.34).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(card, "modulate:a", 1.0, 0.22)


func _paint_card(card: Control, entry: Dictionary, color: Color) -> void:
	var w := card.size.x
	var h := card.size.y
	card.draw_rect(Rect2(Vector2.ZERO, Vector2(w, h)), Color(UiTheme.INK.r, UiTheme.INK.g, UiTheme.INK.b, 0.9))
	card.draw_rect(Rect2(0.0, 0.0, 5.0, h), color)
	card.draw_rect(Rect2(0.0, 0.0, w, 2.0), Color(color.r, color.g, color.b, 0.65))
	card.draw_rect(Rect2(0.0, 0.0, w, h), Color(UiTheme.CREAM.r, UiTheme.CREAM.g, UiTheme.CREAM.b, 0.22), false, 1.0)
	# barra de vida (some da direita para a esquerda)
	var life := clampf(float(card.get_meta("life", LIFE)) / LIFE, 0.0, 1.0)
	card.draw_rect(Rect2(0.0, h - 3.0, w * life, 3.0), Color(color.r, color.g, color.b, 0.75))


func _dismiss(card: Control) -> void:
	card.set_meta("dying", true)
	var tw := create_tween().bind_node(card).set_parallel(true)
	tw.tween_property(card, "position:x", _viewport_width() + 30.0, 0.28).set_ease(Tween.EASE_IN)
	tw.tween_property(card, "modulate:a", 0.0, 0.28)
	tw.chain().tween_callback(func() -> void:
		_cards.erase(card)
		if is_instance_valid(card):
			card.queue_free()
	)


func _layout(delta: float) -> void:
	var live := 0
	var k := clampf(delta * 12.0, 0.0, 1.0)
	for card in _cards:
		if not is_instance_valid(card) or card.get_meta("dying", false):
			continue
		var target := Vector2(_target_x(), TOP + float(live) * (CARD_H + GAP))
		card.position = card.position.lerp(target, k)
		live += 1


func _target_x() -> float:
	return maxf(_viewport_width() - CARD_W - 18.0, 12.0)


## O Control pode não ter recebido o layout ainda quando o primeiro cartão entra;
## o tamanho do viewport é sempre confiável.
func _viewport_width() -> float:
	var w := size.x
	if w < CARD_W + 40.0:
		w = get_viewport_rect().size.x
	return w


# ------------------------------------------------------------------- cartões

## Textos do cartão: cabeçalho de transmissão, manchete e comentário.
func _make_labels(card: Control, entry: Dictionary, color: Color) -> void:
	var header := String(HEADERS.get(String(entry.get("kind", "lance")), "NA TRANSMISSÃO"))
	var h := Label.new()
	h.text = header
	h.position = Vector2(14.0, 6.0)
	h.size = Vector2(CARD_W - 26.0, 14.0)
	h.add_theme_font_size_override("font_size", 9)
	h.add_theme_color_override("font_color", color)
	h.add_theme_font_override("font", UiTheme.display_font(2.2, 0.6))
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(h)

	var t := Label.new()
	t.text = String(entry.get("title", ""))
	t.position = Vector2(14.0, 20.0)
	t.size = Vector2(CARD_W - 26.0, 22.0)
	t.add_theme_font_size_override("font_size", 17)
	t.add_theme_color_override("font_color", UiTheme.CREAM)
	t.add_theme_font_override("font", UiTheme.display_font(1.6, 0.9))
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(t)

	var b := Label.new()
	b.text = String(entry.get("body", ""))
	b.position = Vector2(14.0, 42.0)
	b.size = Vector2(CARD_W - 26.0, 22.0)
	b.add_theme_font_size_override("font_size", 11)
	b.add_theme_color_override("font_color", UiTheme.CREAM_DIM)
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.clip_text = true
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(b)
