class_name WindEvent
extends GameEvent

## VENTANIA: um vento lateral constante empurra a bola (e um pouco os jogadores).
## A direção é sorteada, então o mesmo evento nunca é igual duas vezes.


var _wind := Vector3.ZERO


func _init(g: Node = null) -> void:
	super(g)
	id = "wind"
	title = "VENTANIA"
	color = Color("#67e8f9")
	duration = 9.0


func apply() -> void:
	super()
	var angle := randf() * TAU
	_wind = Vector3(cos(angle), 0.0, sin(angle) * 0.6).normalized() * randf_range(7.0, 11.0)
	game.wind = _wind
	var direction := "DIREITA" if _wind.x > 0.0 else "ESQUERDA"
	if absf(_wind.z) > absf(_wind.x):
		direction = "PARA LONGE" if _wind.z < 0.0 else "PARA PERTO"
	subtitle = "VENTO %s · a bola vai passear" % direction
	if game.has_method("sfx_play"):
		game.sfx_play("whoosh", -8.0, 0.7)
	if game.has_method("excite"):
		game.excite(0.5)


func clear() -> void:
	game.wind = Vector3.ZERO
