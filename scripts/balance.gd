class_name Balance
extends RefCounted

## Parâmetros de ritmo do jogo, em um lugar só.
##
## Por que este arquivo existe: o ritmo do FutCrazy vinha de vários números
## espalhados (aceleração do jogador, impulso do chute, teto da bola, velocidade
## do carrinho, multiplicador do evento de turbo). Cada um parecia razoável
## sozinho, mas somados deixavam a partida ilegível — principalmente no 5x5, com
## dez corpos no mesmo gramado. Aqui ficam os valores que definem "quão rápido o
## jogo anda", com o motivo de cada escolha. Nada aqui conhece modos nem cenas.
##
## Regra de ouro ao mexer: mudar um número muda a sensação de todos os modos.
## Teste com `--smoke`, `--smoke-campo` e, de preferência, jogando.

# ---------------------------------------------------------------- jogadores
## Velocidade de caminhada/corrida. 4,9 m/s atravessa os 26 m do 5x5 em ~5,3 s
## (antes eram 7,2 m/s: 3,6 s e a sensação de "patinação").
const PLAYER_SPEED := 4.9
## Aceleração no chão. 62 m/s² fazia o jogador chegar na velocidade máxima em
## 0,12 s (sem inércia nenhuma); 26 m/s² dá ~0,19 s, com peso e ainda responsivo.
const PLAYER_ACCEL_GROUND := 26.0
## No ar o controle é reduzido: manter o pulo comprometido é o que dá leitura.
const PLAYER_ACCEL_AIR := 8.0
## Multiplicador do freio quando o jogador solta a direção (parar é mais rápido
## do que acelerar, senão o corpo desliza e a mira fica imprecisa).
const PLAYER_BRAKE := 1.7
const JUMP_SPEED := 7.3            ## era 9,6: pulo de ~1,0 m de altura
const KICK_CD := 0.34
const KICK_RANGE := 1.55
## Impulso do chute. Com a massa da bola (0,55) isso dá ~12 m/s de saída — um
## chute forte que atravessa meio campo em ~1,2 s, não o campo inteiro em 0,6 s.
const KICK_POWER := 6.6
## Fração do impulso aplicada para cima: chute rasteiro com um leve chapéu.
const KICK_LIFT := 0.36
## Chute do bot fora da zona de ataque (fração do impulso do humano). Com o
## toque cheio a cada 0,34 s a bola nunca parava e a partida virava pingue-pongue:
## o bot conduz com toques curtos e só solta a bomba perto do gol.
const BOT_KICK_SOFT := 0.62
## Tempo mínimo entre dois chutes do mesmo bot. Sem isso ele reencosta na bola
## que acabou de empurrar e o jogo vira uma sequência de toques a 3 por segundo.
const BOT_KICK_GAP := 0.5
## A partir daqui (fração do comprimento do campo, no lado do ataque) o bot
## chuta com força total.
const BOT_KICK_FULL_ZONE := 0.35
const TACKLE_CD := 0.95
const TACKLE_SPEED := 8.2          ## era 13: o carrinho continua um disparo
const TACKLE_WINDOW := 0.34        ## janela de acerto um pouco mais generosa
const SHOVE_IMPULSE := 28.0        ## era 44: empurrão sem arremessar o corpo
const MAX_SPEED_LIMIT := 20.0      ## teto de segurança do corpo (era 34)
const MAX_SPIN_LIMIT := 18.0
## Limiares de impacto (escala de força recebida, não de velocidade).
const IMPACT_WOBBLE := 22.0
const IMPACT_OFF_BALANCE := 48.0
const MAX_DOWN_TIME := 1.35

# --------------------------------------------------------------------- bola
## Massa maior = o mesmo chute move menos a bola e ela resiste mais no corpo a
## corpo. 0,45 kg era leve demais para a força aplicada pelos impulsos.
const BALL_MASS := 0.55
## Teto duro de velocidade. 36 m/s tornava a trajetória impossível de seguir;
## 15 m/s é rápido o bastante para um chutão e continua legível.
const BALL_MAX_SPEED := 15.0
const BALL_BOUNCE := 0.55          ## era 0,62: quique alto virava pinball
const BALL_FRICTION := 0.9
const BALL_LINEAR_DAMP := 0.1      ## era 0,06: a bola perde energia rolando
## No 5x5 a bola rola em duas direções e passa por mais pés: um amortecimento
## um pouco maior faz a jogada assentar e dá tempo de ler o próximo lance.
const BALL_LINEAR_DAMP_FIELD := 0.15
const BALL_ANGULAR_DAMP := 0.6
## Posse do goleiro e devolução.
const BALL_HOLD_TIME := 1.35
const BALL_THROW_SPEED := 8.5      ## era 12,5
const BALL_THROW_LIFT := 2.6

# --------------------------------------------------------------------- bots
## Intervalo base entre decisões da IA. Antes a IA recalculava tudo a 60 Hz e
## reagia no mesmo frame em que a bola mudava de lado; agora cada bot "pensa"
## de 6 a 8 vezes por segundo, com fase própria (nem todos no mesmo frame).
const BOT_DECISION_TIME := 0.15
const BOT_DECISION_JITTER := 0.05
## Distância mínima entre companheiros antes de um empurrar o outro (evita o
## amontoado de cinco corpos no mesmo metro quadrado).
const BOT_SEPARATION := 2.8
## Distância do apoio em relação à bola.
const BOT_SUPPORT_DISTANCE := 3.6
## Defesa do goleiro.
const GK_CATCH_REACH := 2.1
const GK_CATCH_HEIGHT := 2.5
const GK_PARRY_SPEED := 11.0       ## acima disso só dá para espalmar
const GK_PARRY_IMPULSE := 6.0
const GK_TACKLE_SPEED := 5.5       ## bola mais lenta não pede carrinho antes

# ----------------------------------------------------- ritmo por modo
## O 1xBOT e o 2 JOGADORES dividem o mesmo campo de 21 m, um contra um: mudar a
## física entre eles seria arbitrário (e injusto no 2P, onde os dois são
## humanos). O que separa os dois é o cérebro do bot, por dificuldade. O 5x5 tem
## dez corpos no mesmo gramado, então ganha um perfil próprio: um pouco mais
## lento, com a bola mais mansa e o chute um toque mais fraco — é o que a
## legibilidade do campo todo pede.
const ARCADE_SPEED := 1.05
const ARCADE_BALL := 1.07
const ARCADE_KICK := 1.05
const FIELD_SPEED := 0.96
const FIELD_BALL := 0.93
const FIELD_KICK := 0.95

## Perfil ativo. Quem troca é `Game._apply_layout()` — o único lugar do jogo
## que sabe qual modo está em campo.
static var speed_scale := ARCADE_SPEED
static var ball_scale := ARCADE_BALL
static var kick_scale := ARCADE_KICK


## Escolhe o perfil de ritmo: 5x5 (bidimensional) ou arcade (1xBOT / 2P).
static func set_mode(field_mode: bool) -> void:
	if field_mode:
		speed_scale = FIELD_SPEED
		ball_scale = FIELD_BALL
		kick_scale = FIELD_KICK
	else:
		speed_scale = ARCADE_SPEED
		ball_scale = ARCADE_BALL
		kick_scale = ARCADE_KICK


## Teto de velocidade da bola no modo ativo.
static func ball_ceiling() -> float:
	return BALL_MAX_SPEED * ball_scale


## Amortecimento linear da bola no modo ativo.
static func ball_damp() -> float:
	return BALL_LINEAR_DAMP_FIELD if ball_scale < 1.0 else BALL_LINEAR_DAMP


# --------------------------------------------------- troca de jogador (5x5)
## Tempo mínimo no jogador atual antes de qualquer troca automática.
const SWITCH_MIN_HOLD := 1.6
## Quanto o candidato precisa estar mais perto da bola para justificar a troca.
## Com 1,4 m a seleção pulava entre dois jogadores vizinhos o tempo todo.
const SWITCH_MARGIN := 2.8

# ------------------------------------------------------------------- eventos
## Cadência padrão: 12–18 s entre anúncios (era 8–12), 2,4 s de preparação
## (era 1,8) e 22% de combo (era 30%). Menos coisas acontecendo ao mesmo tempo.
const EVENT_MIN_GAP := 12.0
const EVENT_MAX_GAP := 18.0
const EVENT_WARN := 2.4
const EVENT_COMBO := 0.22
## Multiplicador do evento VELOCIDADE ABSURDA (era 2,05×, que somado à aceleração
## antiga deixava o controle impossível).
const TURBO_SPEED_MULT := 1.45


## Intervalo de decisão do bot para uma habilidade (0,62 … 1,22). Bot melhor
## pensa um pouco mais rápido, mas nunca a 60 Hz.
static func bot_decision_time(skill: float) -> float:
	return clampf(BOT_DECISION_TIME / maxf(skill, 0.4), 0.10, 0.30)
