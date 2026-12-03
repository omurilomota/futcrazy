# GDD — FutCrazy

## Pitch

**Não é um simulador de futebol. É um jogo de comédia física cujo cenário é uma partida de futebol.**
A partida começa normal e vai perdendo a seriedade. A diversão vem antes do realismo:
trombadas, animações desajeitadas e situações inesperadas são features.

## Decisões fechadas

| Decisão | Escolha | Motivo |
| --- | --- | --- |
| Câmera | arcade lateral com follow suave; **isométrica** no campo todo | leitura imediata da física no arcade e noção de espaço no 5x5 |
| Controle | física livre: impulso, torque e três níveis de impacto | o corpo é a piada, não a punição |
| Adversário | bot simples; 2P local; time no campo todo | testável sozinho, sem netcode |
| Visual 3D | low-poly cartunesco com primitivas e GLB do próprio projeto | sem pipeline de modelagem externa |
| Visual 2D | cartaz de várzea + transmissão de TV, tudo por código | identidade própria sem asset de UI |
| Áudio | gravações CC0 (Freesound), recortadas por script | som natural, sem síntese nem placeholder |
| Eventos na tela | letreiro 3D no céu do estádio, acima da arquibancada | evento visível sem competir com a jogada |
| Eventos | eventos independentes com combos, sobrevivem ao gol | é o coração do jogo |
| Configurações | um gerenciador central persistido em `user://` | uma fonte de verdade, testável |

## Identidade visual

Direção: **futebol de várzea + transmissão esportiva + cartaz de campeonato local**.

- Paleta: verde escuro de campo, creme envelhecido (papel), amarelo de arbitragem (destaque),
  azul e vermelho dos times, preto esverdeado para contraste.
- Tipografia: fonte de fallback da engine deformada em `FontVariation` (peso alto + tracking +
  inclinação leve). Títulos em caixa alta com contorno escuro; corpo em caixa alta só em
  rótulos curtos.
- Formas: canto vivo, borda grossa, barra de destaque à esquerda dos botões, placar com cantos
  chanfrados e aba de cronômetro.
- Regras: nada de glassmorphism, gradiente em tudo, cartão arredondado genérico ou emoji como
  ícone. Nenhum elemento decorativo sem relação com futebol.
- Componentes reutilizáveis: `UiTheme` (paleta/tema), `FcButton`, `FcPoster`, `FcLogo`.
  A UI é montada por código — decisão consciente para permitir os testes headless percorrerem
  as telas reais; o custo é a árvore construída em `_ready()`.

## Modos

| Modo | Campo | Times | Controle |
| --- | --- | --- | --- |
| **1 x BOT** | 21 m, câmera lateral com follow | 1 x 1 | você x bot |
| **2 JOGADORES** | 21 m, câmera lateral com follow | 1 x 1 | teclado compartilhado |
| **CAMPO TODO** | 26 x 16 m, **câmera isométrica** | 5 x 5 com goleiros | você + 4 bots x 5 bots |

No campo todo, o humano controla sempre o jogador de linha azul mais perto da bola
(seta amarela flutuante + anel amarelo no gramado, para não perder de vista quem é seu). A
troca automática é conservadora: mínimo de **1,6 s** no jogador atual e o
candidato precisa estar **2,8 m** mais perto da bola — antes, com 1,4 m, a seleção pulava
entre dois vizinhos o tempo todo e o jogador perdia a noção de quem controlava.

Os bots restantes mantêm formação em XZ deslocada pela bola: o mais próximo persegue, o
segundo dá apoio e os outros cobrem a formação. A IA evita se empilhar (separação mínima de
2,8 m) e decide ~6 vezes por segundo, não a 60 Hz (ver *Ritmo e balanceamento*).

O 5x5 é um campo bidimensional de verdade: X é o comprimento (gols em ±13 m), Z é a
profundidade (laterais em ±8 m) e Y é altura. Diagonal não é mais rápida que eixo puro.

## Core loop

1. Partida de 2 minutos (1 ou 3 nas opções), gol em qualquer lado, kickoff com contagem + kickoff limpo.
2. Correr, pular, chutar, dar carrinho. Tudo por física: chutar forte empurra quem chutou.
3. A cada 12–18 s um evento é avisado (`PREPARE-SE`, 2,4 s) e ativado por 8–10 s.
4. Combos (22%) fazem dois eventos ao mesmo tempo; o evento continua valendo após o gol.
5. Gol → placar, flash, tremor, kickoff. Fim do tempo → tela de resultado com estatísticas,
   revanche e volta ao menu.

## Ritmo e balanceamento

Todos os números que definem **quão rápido o jogo anda** vivem em `scripts/balance.gd`.
Nenhum script de gameplay guarda velocidade solta: mudar o ritmo é mudar um arquivo.

O problema que esse arquivo resolve: cada parâmetro parecia razoável sozinho, mas somados
deixavam o 5x5 ilegível — jogador a 7,2 m/s acelerando em 0,12 s, chute injetando 20 m/s na
bola, teto de 36 m/s, carrinho a 13 m/s e evento de turbo dobrando tudo isso.

| O que | Antes | Agora |
| --- | --- | --- |
| Velocidade do jogador | 7,2 m/s | **4,9 m/s** |
| Aceleração no chão | 62 m/s² | **26 m/s²** (+ 1,7× de freio ao soltar) |
| Pulo | 9,6 m/s | **7,3 m/s** |
| Impulso do chute | 9,0 | **6,6** (≈12 m/s de saída com a bola de 0,55 kg) |
| Teto da bola | 36 m/s | **15 m/s** |
| Quique / atrito da bola | 0,62 / 0,75 | **0,55 / 0,90** |
| Carrinho | 13 m/s, 0,28 s | **8,2 m/s, 0,34 s** |
| Empurrão corpo a corpo | 44 | **28** |
| Decisão da IA | a cada frame (60 Hz) | **~6–7 Hz com hesitação** |
| Intervalo de eventos | 8–12 s | **12–18 s** |
| Turbo do evento | 2,05× | **1,45×** |

A câmera do 5x5 aproximou 6% (`Cfg.ISO_ZOOM`) e acompanha a bola em uma faixa curta
(±2,0 m em X, ±0,7 m em Z), dentro da folga que garante os gols no quadro.

### Ritmo por modo

| Modo | Jogador | Teto da bola | Chute | Por quê |
| --- | --- | --- | --- | --- |
| **1 x BOT** | 5,15 m/s | 16,1 m/s | 6,9 | um contra um, espaço de sobra: pode ser um toque mais vivo |
| **2 JOGADORES** | 5,15 m/s | 16,1 m/s | 6,9 | idêntico ao 1xBOT de propósito — vantagem física entre dois humanos seria injusta |
| **CAMPO TODO** | 4,70 m/s | 14,0 m/s | 6,3 | dez corpos no mesmo gramado: mais devagar, bola mais mansa e amortecimento maior |

O perfil é escolhido por `Balance.set_mode()` dentro de `Game._apply_layout()`. O que separa o
1xBOT do 2P não é a física: é o cérebro do bot, por dificuldade (TRANQUILO decide a 0,24 s,
MALVADO a 0,12 s).

Os bots **conduzem** a bola: toque curto (62% do impulso) fora da zona de ataque, chute cheio
nela, e meio segundo de espera depois de cada toque. Sem isso cada bot chutava a cada 0,34 s
e a bola não parava no chão — o que aparecia como "jogo rápido demais" era, em boa parte,
pingue-pongue de toques.

## Fluxo de telas

```
Menu principal
 ├─ JOGAR → Seleção de modo → preparação → contagem → partida
 ├─ OPÇÕES → (volta para o menu)
 ├─ CONTROLES → (volta para o menu)
 ├─ CRÉDITOS → (volta para o menu)
 └─ SAIR

Partida
 ├─ ESC → Pausa
 │   ├─ CONTINUAR → partida
 │   ├─ REINICIAR (confirma) → partida
 │   ├─ CONTROLES / OPÇÕES → volta para a pausa
 │   └─ VOLTAR AO MENU (confirma) → menu principal
 └─ fim do tempo → Resultado
     ├─ REVANCHE → partida
     └─ MENU PRINCIPAL → menu principal
```

Durante a pausa o relógio, a física e os eventos param; o áudio continua no estado em que
estava (sem loop de tensão). Nenhuma tela sobrepõe a outra: cada `_open()` esconde as demais.


## Pilares

> A identidade completa (o que preservar, o que não fazer e os três critérios de toda mudança)
> está em [`DIRECAO.md`](DIRECAO.md). Este GDD descreve o jogo; aquele documento decide o que
> o jogo **pode se tornar**.

- **Legibilidade**: evento sempre anunciado antes de mudar as regras.
- **Independência**: cada evento liga/desliga só o seu efeito (modificadores por id).
- **Controle apesar do caos**: impacto comum cambaleia, impacto forte desequilibra e só a
  colisão violenta derruba; queda completa tem teto de 1,35 s e levantada física.
- **Física como piada**: nada de ragdoll permanente.
- **Transmissão com personalidade**: o letreiro no céu diz a regra, o EventFeed comenta o lance.
- **Hierarquia de leitura**: placar e cronômetro, campo com jogadores e bola, eventos no céu,
  dicas de controles discretas no rodapé. Nada tapa a jogada.
- **Personalidade**: a interface deve ser reconhecível sem ler o nome do jogo.

## Sistemas

- Física em dois planos: corpos rígidos 3D; o arcade trava Z e a inclinação lateral, o 5x5
  libera Z e a inclinação em X e Z (mantendo o yaw travado para o corpo não girar à toa).
- Jogador: caixa + esfera de cabeça, centro de massa baixo, torque de reequilíbrio em 3D,
  chute com recuo, carrinho com janela de acerto. Estados de impacto:
  `WOBBLE` (0,4 s, controle a 80%), `OFF_BALANCE` (0,6 s, controle a 40%, sem chute),
  `DOWN` (até 1,35 s, flail + levantada por impulso de quadril). Uma válvula de escape
  (`_emergency_recover`) existe só para corpo preso; a recuperação normal é sempre física.
- Papéis: `field` (linha) e `gk` (goleiro, boné amarelo, sempre corta para frente).
- Entrada: `A`/`D` movem, `W` pula, `ESPAÇO` chuta, `S` dá carrinho; no 5x5 as setas dão
  profundidade. As ações vivem no `InputMap` (`p1_*`, `p2_*`) e são definidas pelo gerenciador
  central, com remapeamento, validação de conflito e teclas reservadas.
- Bola: bounce 0.55, atrito 0.90, limite de 15 m/s, squash, rastro acima de 11 m/s (só
  aparece no chutão).
- Goleiro: cobre a boca do gol em X e Z, sai até 1,3 m na direção da bola e **defende com as
  mãos**. Captura quando a bola está ao alcance (2,1 m), abaixo de 2,5 m, vindo para o gol e
  dentro da região de defesa: estica os braços, as luvas fecham em volta da bola e ela fica
  presa às mãos por 1,35 s, com a física desligada, até ser lançada para o campo. Bola rápida
  demais (acima de 11 m/s) é **espalmada** para longe do gol. As mãos ficam sempre à frente
  do corpo, na direção do campo — andar de costas não vira o goleiro para o próprio gol. Dois goleiros nunca seguram a
  mesma bola, bola presa não faz gol nem lateral, e gol, lateral, pausa, reinício e fim de
  partida limpam a posse.
- Bots: perseguição (só o mais perto), apoio (o segundo), formação deslocada pela vocação da
  vaga (zagueiro cobre, atacante acompanha), separação de 2,8 m e três níveis de dificuldade.
  A IA decide ~6–7 vezes por segundo, com fase própria: entre decisões mantém a intenção, o
  que dá hesitação natural e impede reação instantânea. A defesa de mãos do goleiro é a única
  ação que roda todo frame. O alvo de cada bot aparece no overlay de debug (F3).
- Câmera: arcade ortográfica lateral com dead zone de 0,8 m e follow limitado a 2,6 m;
  5x5 ortográfica isométrica (yaw 30°, inclinação 40°), enquadrando o campo inteiro com
  follow discreto. O tamanho é calculado pelo retângulo projetado, com zoom de 6%
  (`Cfg.ISO_ZOOM`) e acompanhamento da bola limitado a ±2,0 m em X e ±0,7 m em Z — dentro da
  folga que mantém os gols no quadro.
- Eventos: `EventManager` com aviso, ativação, duração (8–10 s), combos (máx. 2),
  anti-repetição dos 3 últimos, tabela de `INCOMPATIBLE` (combos que se anulariam ou
  empilhariam o mesmo efeito são evitados) e limpeza.
- Apresentação dos eventos: letreiro 3D no céu (`scripts/sky_events.gd`) com `PREPARE-SE`,
  nome do evento (combo vira `EVENTO +1` quando não cabe), tempo restante discreto e barra
  de progresso. Fica na faixa do topo do quadro, sobre a arquibancada, e nunca cobre o
  gramado. O placar sai do centro para o canto superior esquerdo para liberar essa faixa.
- EventFeed: cartões laterais com cabeçalho de transmissão, título e comentário; também
  recebe lances espontâneos detectados de verdade (`NA TRAVE!`, `QUE PANCADA!`, defesa do
  goleiro, gol de longe, lateral), com cooldown por tipo e no máximo 3 na tela.
- Estádio: gramado listrado, linhas/áreas/círculo central, traves colidíveis, rede,
  arquibancada, torcida em MultiMesh, placas, torres de luz e painel com a marca do jogo.
- Áudio: **gravações** CC0 (`assets/audio/`, origem em `docs/AUDIO_ASSETS.md`), pool de
  efeitos no bus `SFX`, torcida em loop no bus `Ambience` com intensidade dinâmica, retrigger
  de 30 ms e variação leve de pitch, além de `shutdown()` explícito no encerramento. Nada de
  síntese em tempo de execução.
- Configurações: áudio, vídeo, acessibilidade e partida, persistidas em `user://futcrazy.cfg`.
- Acessibilidade: intensidade de tremor, intensidade de flashes, partículas e escala da UI.
- Fluxo: menu (3 modos), pausa, resultado; preview `@tool` no editor.

## Regras de borda

- Carrinho não atinge companheiro de time (exceto na briga generalizada).
- Bola fora: volta como lateral perto de onde saiu (no 5x5 pode sair pela linha de fundo
  ou pela lateral e volta pelo lado correspondente); bola parada sem ninguém por 6 s volta
  ao centro.
- Gol: só conta dentro da boca do gol (|z| ≤ `Cfg.goal_half_w`); fora dela é lateral.
- Evento ativo não é cancelado no gol; só é limpo ao acabar o tempo, reiniciar ou sair.
- Nenhum evento pode deixar modificador ou estado global residual (testado em `--smoke-ui`).

## Fora do escopo atual

Multiplayer online, goleiros controláveis, ragdoll real (`PhysicalBoneSimulator3D`),
seleção de eventos individuais, placar persistente entre sessões, presets de exportação.
Propostas de evento que exigem suporte a múltiplas bolas (bola gêmea, chuva de bolas) e
árbitro invasor ficam fora desta versão: o `game.gd` e a IA assumem uma bola só.

## Roadmap

1. **0.1 — Base** ✅: 1x1, 7 eventos, estádio, HUD, smoke test.
2. **0.2 — Sabor** ✅: áudio, 2P local, menu/pausa, partículas.
3. **0.3 — Campo todo** ✅: 5x5 com goleiros, formação, troca de jogador, correções.
4. **0.4 — Identidade** ✅: UI própria, menu/modos/opções/controles/pausa/resultado,
   configurações persistentes, HUD de transmissão, correção do vazamento de áudio, CI.
5. **0.5 — Corpo e espaço** ✅: três níveis de impacto com levantada física, arcade de 21 m
   com follow, 5x5 isométrico bidimensional (movimento, formação, IA, goleiro, bola, gols e
   laterais em XZ), cadência de eventos, EventFeed e três eventos novos.
6. **0.6 — Apresentação e som** ✅: controles W/S, goleiros com defesa de mãos, eventos no
   céu, HUD hierárquico, áudio gravado (fim da síntese) e README profissional.
7. **0.7 — Ritmo e leitura** ✅: velocidade, bola, IA, troca de jogador, goleiros, câmera e
   eventos rebalanceados a partir de `scripts/balance.gd`; 5x5 legível.
8. **0.8 — Corpo articulado**: humanoide no Blender + ragdoll real como protótipo isolado
   (`scenes/dev/`), antes de qualquer substituição do corpo atual.
9. **0.9 — Mais caos**: eventos por time, modos extras (primeiro a 5), seleção de eventos,
   múltiplas bolas.
10. **1.0 — Produto**: progressão, online, ranking, presets de exportação.
