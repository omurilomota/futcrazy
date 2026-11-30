class_name TurboSpeedEvent
extends GameEvent

## Velocidade absurda: todo mundo acelera demais e o controle fica uma loteria.

const Pace := preload("res://scripts/balance.gd")


func _init(g: Node = null) -> void:
	super(g)
	id = "turbo_speed"
	title = "VELOCIDADE ABSURDA"
	color = Color("#facc15")
	duration = 10.0


func apply() -> void:
	super()
	for p in game.players:
		p.add_modifier(id, {
			"speed": Pace.TURBO_SPEED_MULT,
			"steer": 0.62,
			"kick_power": 1.25,
			"wobble": 1.5,
		})


func clear() -> void:
	for p in game.players:
		p.remove_modifier(id)
