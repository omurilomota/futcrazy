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
| Áudio | sintetizado por script | som sem licença de asset |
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
(seta amarela), com troca automática e histerese de 1,4 m + cooldown de 0,6 s. Os bots
restantes mantêm formação em XZ deslocada pela bola: o mais próximo persegue, o segundo
dá apoio e os outros cobrem a formação. A IA evita se empilhar (separação mínima).

O 5x5 é um campo bidimensional de verdade: X é o comprimento (gols em ±13 m), Z é a
profundidade (laterais em ±8 m) e Y é altura. Diagonal não é mais rápida que eixo puro.

## Core loop

1. Partida de 2 minutos (1 ou 3 nas opções), gol em qualquer lado, kickoff com contagem.
2. Correr, pular, chutar, dar carrinho. Tudo por física: chutar forte empurra quem chutou.
3. A cada 8–12 s um evento é avisado (`PREPARE-SE`, 1,8 s) e ativado por 8–10 s.
4. Combos (30%) fazem dois eventos ao mesmo tempo; o evento continua valendo após o gol.
5. Gol → placar, flash, tremor, kickoff. Fim do tempo → tela de resultado com estatísticas,
   revanche e volta ao menu.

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

- **Legibilidade**: evento sempre anunciado antes de mudar as regras.
- **Independência**: cada evento liga/desliga só o seu efeito (modificadores por id).
- **Controle apesar do caos**: impacto comum cambaleia, impacto forte desequilibra e só a
  colisão violenta derruba; queda completa tem teto de 1,35 s e levantada física.
- **Física como piada**: nada de ragdoll permanente.
- **Transmissão com personalidade**: o banner diz a regra, o EventFeed comenta o lance.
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
- Entrada: ações no `InputMap` (`p1_*`, `p2_*`) definidas pelo gerenciador central; no 1P as
  setas também controlam o P1. Remapeamento com validação de conflito e teclas reservadas.
- Bola: bounce 0.62, limite de 36 m/s, squash, rastro acima de 13 m/s.
- Goleiro: cobre a boca do gol em X e Z, sai até 1,3 m na direção da bola, pula em bola
  alta e dá carrinho quando ela chega rápida.
- Bots: perseguição (só o mais perto), apoio (o segundo), formação deslocada, separação e
  três níveis de dificuldade. O alvo de cada bot aparece no overlay de debug (F3).
- Câmera: arcade ortográfica lateral com dead zone de 0,8 m e follow limitado a 2,6 m;
  5x5 ortográfica isométrica (yaw 30°, inclinação 40°), enquadrando o campo inteiro com
  follow discreto. O tamanho é calculado pelo retângulo projetado.
- Eventos: `EventManager` com aviso, ativação, duração (8–10 s), combos (máx. 2),
  anti-repetição dos 3 últimos, limpeza e fichas no HUD.
- EventFeed: cartões laterais com cabeçalho de transmissão, título e comentário; também
  recebe lances espontâneos detectados de verdade (`NA TRAVE!`, `QUE PANCADA!`, defesa do
  goleiro, gol de longe, lateral), com cooldown por tipo e no máximo 3 na tela.
- Estádio: gramado listrado, linhas/áreas/círculo central, traves colidíveis, rede,
  arquibancada, torcida em MultiMesh, placas, torres de luz e painel com a marca do jogo.
- Áudio: pool de efeitos no bus `SFX`, torcida no bus `Ambience`, intensidade dinâmica e
  `shutdown()` explícito no encerramento.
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
6. **0.6 — Corpo articulado**: humanoide no Blender + ragdoll real como protótipo isolado
   (`scenes/dev/`), antes de qualquer substituição do corpo atual.
7. **0.7 — Mais caos**: eventos por time, modos extras (primeiro a 5), seleção de eventos,
   múltiplas bolas.
8. **1.0 — Produto**: progressão, online, ranking, presets de exportação.
