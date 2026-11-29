class_name HeavyBallEvent
extends GameEvent

## BOLA DE CHUMBO: a bola triplica de massa e para de quicar.
## Chutar longe deixa de ser fácil — o jogo vira disputa de força.


func _init(g: Node = null) -> void:
	super(g)
	id = "heavy_ball"
	title = "BOLA DE CHUMBO"
	subtitle = "Alguém trocou a bola por uma âncora."
	color = Color("#9ca3af")
	duration = 9.0


func apply() -> void:
	super()
	game.ball.add_modifier(id, {
		"mass": 3.2,
		"bounce": 0.2,
		"friction": 0.9,
		"tint": Color("#8b95a3"),
	})


func clear() -> void:
	game.ball.remove_modifier(id)
