class_name Cfg
extends RefCounted

## Dimensões e regras globais do jogo.
##
## O mundo usa sempre o mesmo sistema de eixos:
##   X = comprimento do campo (os gols ficam em ±field_half)
##   Y = altura / gravidade
##   Z = profundidade do gramado
##
## O modo arcade tem profundidade zero: o Z fica travado e o jogo é 2.5D.
## O 5x5 liga a profundidade (field_half_z > 0) e vira um campo bidimensional
## de verdade — mesmos gols, mesma câmera de origem, mais um eixo para jogar.
##
## Quem troca esses valores é `Game._apply_layout()`; nada aqui conhece "modos".

const HALF_ARCADE := 10.5          ## 21 m de comprimento (era 16 m)
const WIDTH_ARCADE := 0.0          ## sem profundidade: Z travado
const GOAL_HALF_W_ARCADE := 1.35   ## boca do gol na lateral

const HALF_FIELD := 13.0           ## 26 m de comprimento no 5x5
const WIDTH_FIELD := 8.0           ## 16 m de largura
const GOAL_HALF_W_FIELD := 2.45    ## gol mais largo: o goleiro precisa de área

## Valor ativo do modo atual. Lido por jogador, bola, estádio e IA.
static var field_half := HALF_ARCADE
static var field_half_z := WIDTH_ARCADE
static var goal_half_w := GOAL_HALF_W_ARCADE

const GOAL_H := 2.9              ## altura da boca do gol
const GOAL_DEPTH := 1.5          ## profundidade da rede
const BALL_RADIUS := 0.32

const MATCH_TIME := 120.0        ## duração padrão da partida em segundos
const START_COUNTDOWN := 3.0
const GOAL_PAUSE := 2.0

const TEAM_A_NAME := "AZUL"
const TEAM_A_COLOR := Color("#3b82f6")
const TEAM_B_NAME := "VERMELHO"
const TEAM_B_COLOR := Color("#ef4444")

## Câmera do arcade: ortográfica, quase de frente, com uma folga de
## acompanhamento lateral para o campo de 21 m caber inteiro na tela.
## O tamanho cobre o campo (24 m com gols e rede) mais a folga do follow, para
## nenhum gol sair do enquadramento quando a câmera acompanha a bola.
const ARCADE_CAM_SIZE := 17.0
const ARCADE_CAM_FOLLOW := 2.6
const ARCADE_CAM_DEAD_ZONE := 0.8

## Câmera do 5x5: isométrica (yaw + inclinação), ortográfica, enquadrando o
## campo todo. A posição é calculada a partir do alvo em Game._iso_camera_position().
const ISO_YAW_DEG := 30.0
const ISO_PITCH_DEG := 40.0
const ISO_DISTANCE := 42.0
## Aproximação do quadro do 5x5: 1,0 enquadraria o campo inteiro com a folga de
## 10% que _camera_size deixa; 0,94 troca metade dessa folga por jogadores ~6%
## maiores na tela. Mais que isso e a folga acaba: com ela vai embora a garantia
## de que os gols nunca saem do quadro quando a câmera acompanha a jogada.
const ISO_ZOOM := 0.94
## Quanto a câmera do 5x5 acompanha a bola (metros). Pequeno de propósito: o
## campo inteiro precisa continuar legível.
const ISO_FOLLOW_X := 2.0
const ISO_FOLLOW_Z := 0.7

## Profundidade visível do gramado. O arcade continua 2.5D (o Z do gameplay é
## travado em 0), mas o estádio precisa de um campo com largura para as
## arquibancadas fazerem sentido — 12 m é o suficiente para ler como campo.
const VIEW_HALF_Z_ARCADE := 6.0


static func view_half_z() -> float:
	return field_half_z if field_half_z > 0.01 else VIEW_HALF_Z_ARCADE


## Define o tamanho ativo do campo. Chamado ao montar cada modo.
static func configure(half_length: float, half_width: float, goal_width: float) -> void:
	field_half = half_length
	field_half_z = half_width
	goal_half_w = goal_width


## O modo atual é bidimensional (5x5) ou 2.5D (arcade)?
static func is_two_dimensional() -> bool:
	return field_half_z > 0.01


## Um ponto está dentro do gramado (com margem negativa para "dentro do campo")?
static func inside_pitch(p: Vector3, margin := 0.0) -> bool:
	return absf(p.x) <= field_half - margin and absf(p.z) <= field_half_z - margin
