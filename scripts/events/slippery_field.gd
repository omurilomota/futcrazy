class_name SlipperyFieldEvent
extends GameEvent

## GRAMADO ENSABOADO: a organização passou cera no gramado.
## Jogadores deslizam (pouca direção, mais velocidade) e o chão perde atrito.


func _init(g: Node = null) -> void:
	super(g)
	id = "slippery"
	title = "GRAMADO ENSABOADO"
	subtitle = "A organização encerou o campo. Boa sorte para ficar em pé."
	color = Color("#a3e635")
	duration = 9.0


func apply() -> void:
	super()
	for p in game.players:
		p.add_modifier(id, {"steer": 0.35, "speed": 1.12, "wobble": 1.8})
	if game.stadium != null and game.stadium.ground_mat != null:
		game.stadium.ground_mat.friction = 0.15


func clear() -> void:
	for p in game.players:
		p.remove_modifier(id)
	# o trampolim também mexe no material do chão; só o atrito é deste evento
	if game.stadium != null and game.stadium.ground_mat != null:
		game.stadium.ground_mat.friction = 1.0
