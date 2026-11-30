# Changelog

Formato baseado em [Keep a Changelog](https://keepachangelog.com/pt-BR/1.1.0/) e
versionamento semântico.

## [0.7.0] — 2026-11-29

Esta versão é sobre **ritmo**. O jogo era rápido em todos os modos e o CAMPO TODO virou uma
confusão de corpos: cada parâmetro parecia razoável sozinho, mas somados não davam tempo de
ler a jogada. Todos os números de ritmo foram reunidos em `scripts/balance.gd` e reajustados
juntos — sem `Engine.time_scale`.

### Adicionado
- **`scripts/balance.gd`**: fonte única do ritmo (jogador, bola, IA, goleiro, troca de jogador
  e eventos), com o motivo de cada número documentado.
- **Perfil de ritmo por modo**: 1xBOT e 2P compartilham 5,15 m/s e teto de 16,1 m/s; o 5x5 usa
  4,70 m/s, 14,0 m/s e amortecimento maior. `Balance.set_mode()` é chamado por `_apply_layout()`.
- **`--smoke-ritmo`**: 20 s de bola rolando em cada modo sem eventos, medindo velocidade média
  e de pico (jogador e bola), jogadores na região da bola, espaçamento entre companheiros,
  trocas de jogador e contagem de ações. Instrumentação, não teste de aprovação.
- Freio mais forte que a aceleração quando o jogador solta a direção: o corpo para sem
  deslizar meia quadra.
- IA com **tempo de decisão** (~6–7 Hz, fase própria por jogador): entre uma decisão e outra
  o bot mantém a intenção, o que cria hesitação e evita reação instantânea a cada toque na
  bola. A defesa de mãos do goleiro continua rodando todo frame.

### Mudado
- **Jogadores**: 7,2 → **4,9 m/s**; aceleração 62 → **26 m/s²** (ar: 18 → 8); pulo 9,6 →
  **7,3 m/s**; carrinho 13 → **8,2 m/s** com janela de 0,28 → **0,34 s**; empurrão 44 →
  **28**; teto de velocidade do corpo 34 → **20**.
- **Bola**: impulso do chute 9,0 → **6,6**, massa 0,45 → **0,55 kg**, teto 36 → **15 m/s**,
  quique 0,62 → **0,55**, atrito 0,75 → **0,90**, amortecimento linear 0,06 → **0,10** e
  arremesso do goleiro 12,5 → **8,5 m/s**. A trajetória passou a ser seguível a olho.
- **IA do 5x5**: separação entre companheiros 2,2 → **2,8 m**, apoio 3,4 → **3,6 m**, distância
  de aproximação da bola maior, carrinho bem mais raro (chance por decisão, não por frame) e
  chute só com a bola à frente — antes o bot chutava para trás, no próprio gol.
- **Bots conduzem em vez de espancar a bola**: 62% do impulso fora da zona de ataque, chute
  cheio dentro dela e 0,5 s de espera depois de cada toque (antes eram ~3 toques/s).
- **Troca automática do jogador**: 1,4 m de margem e 0,6 s de espera → **2,8 m** e **1,6 s**,
  com troca só quando o atual não está mais na disputa.
- **Goleiros**: rebatida só acima de **11 m/s** (era 19) e carrinho apenas com a bola a menos
  de 2,6 m vindo para o gol.
- **Eventos**: intervalo 8–12 → **12–18 s**, aviso 1,8 → **2,4 s**, combo 30% → **22%** e
  VELOCIDADE ABSURDA 2,05× → **1,45×** (com `steer` menos travado).
- **Combos compatíveis**: o segundo evento não pode anular nem empilhar o primeiro
  (`EventManager.INCOMPATIBLE`) — bola de borracha + bola de chumbo não sai mais.
- **Marcador do jogador controlado**: seta maior e mais saturada, mais um **anel amarelo no
  gramado** (`top_level`, então não gira junto com o tombo).
- **Câmera do 5x5**: zoom de 6% (`Cfg.ISO_ZOOM`) e follow curto da bola (±2,0 m em X,
  ±0,7 m em Z), sem tirar os gols do quadro.

## [0.6.0] — 2026-11-29

Esta versão é sobre **apresentação**: controles que qualquer pessoa entende, goleiros que
defendem de verdade, eventos no céu do estádio no lugar de banners empilhados e áudio gravado
no lugar de sons sintetizados.

### Adicionado
- **Defesa de mãos dos goleiros**: captura quando a bola está ao alcance (2,1 m), abaixo de
  2,5 m, vindo para o gol e dentro da região de defesa; pose de braços esticados, luvas em
  volta da bola, **posse de 1,35 s** com a física desligada e devolução para o campo.
  Bolas acima de 19 m/s são **espalmadas** para longe do gol em vez de agarradas.
- Segurança da posse: dois goleiros nunca seguram a mesma bola, bola presa não faz gol nem
  lateral, `_reset_positions`, gol, lateral, pausa, reinício e fim de partida limpam o
  estado, e a bola recém-lançada ignora colisões por 0,14 s para sair de dentro do corpo do
  goleiro sem ser empurrada pela física.
- **Eventos no céu** (`scripts/sky_events.gd`): letreiro 3D ancorado no alto do quadro, sobre
  a arquibancada, com `PREPARE-SE`, nome do evento (combo longo vira `EVENTO +1`), tempo
  restante discreto, barra de progresso, cor do evento e animação curta de entrada.
- **`docs/AUDIO_ASSETS.md`**: origem, autor, duração, uso e licença de cada som.
- **`tools/build_audio.py`**: recorte/normalização/loop reprodutíveis das gravações.
- Flags de captura `--shot-eventos`, `--shot-defesa` (cenários determinísticos) e
  `--shot-gif` (40 quadros em `.preview/frames`).
- Verificações novas no `--smoke-campo` (goleiro agarra, segura e devolve; letreiro aparece e
  limpa; círculo central deitado) e no `--smoke-ui` (teclas A/D/W/ESPAÇO/S, setas de
  profundidade, P2 preservado e migração de configuração v3 → v4).

### Mudado
- **Controles do P1**: `A`/`D` movem, `W` pula, `ESPAÇO` chuta e `S` dá carrinho. O carrinho
  saiu de `SHIFT` e a profundidade do 5x5 foi para as setas (`↑`/`↓`). O P2 continua com
  `←`/`→`, `↑`, `ENTER` e `CTRL`.
- **Migração de configurações (v4)**: quem estava exatamente no padrão antigo (`PULAR` em
  `E`, carrinho em `SHIFT`, profundidade em `W`/`S`) é migrado; remapeamentos intencionais e
  as demais preferências são preservados.
- **Placar** passou do centro para o canto superior esquerdo, liberando a faixa direita do
  topo para o letreiro de eventos.
- A IA do goleiro decide entre capturar, espalmar ou sair de carrinho, e não chuta mais a
  bola quando a intenção é agarrar.
- `--shot` e `--shot-campo` esperam a mensagem de kickoff sair do quadro antes de capturar.

### Removido
- **Todo o áudio procedural**: `AudioStreamGenerator`, síntese de ondas e `tools/gen_audio.py`.
  `beep.wav` e `squeak.wav` saíram; entraram `toot.wav` e gravações CC0 do Freesound para
  chute, quique, impacto, carrinho, whoosh, apito, gol, torcida, evento, UI, gravidade lunar e
  tremor. `Sfx.play()` ganhou retrigger de 30 ms para não empilhar o mesmo som no mesmo frame.
- **Banner central de evento e fichas do canto superior direito**: a informação de evento
  agora existe em um lugar só. Placar, cronômetro, mensagens de gol/fim e o EventFeed
  continuam no HUD.

### Corrigido
- **Círculo central em pé**: o `TorusMesh` já nasce deitado no plano XZ e recebia uma rotação
  extra de 90°. A rotação saiu, a espessura foi igualada à das linhas (0,14 m) e a altura
  evita conflito com o gramado.
- O pico de velocidade da bola logo após o arremesso do goleiro era o empurrão de
  desencaixe do colisor do corpo; a janela sem colisão resolveu.

## [0.5.0] — 2026-11-27

Esta versão é sobre **corpo e espaço**: cair deixa de ser rotina, o arcade ganha campo e o
5x5 deixa de ser um campo lateral com a câmera inclinada para virar um gramado bidimensional.

### Adicionado
- **Três níveis de impacto** (`player.gd`): `WOBBLE` (cambaleio, controle a 80%),
  `OFF_BALANCE` (controle a 40%, sem chute) e `DOWN` (queda completa). Impacto comum não
derruba mais; só carrinho violento e combinados de evento terminam no chão.
- **Recuperação física de verdade**: torque de equilíbrio em 3D orientado pelo eixo do corpo,
  impulso de quadril na levantada e amortecimento separado do yaw. A rotação não é mais
  reescrita (o antigo "teleporte de pé" sumiu). Uma válvula de escape (`_emergency_recover`)
só roda em corpo preso ou posição inválida e conta em `hard_recoveries`.
- **Métricas de física**: `falls`, `down_time`, `uncontrolled_time` e `hard_recoveries` por
  jogador; `stats["falls"]` na partida e linha `QUEDAS` no resultado.
- **Arcade de 21 m** (era 16 m) com câmera ortográfica de enquadramento maior, dead zone de
  0,8 m e follow limitado a 2,6 m — os gols nunca saem da tela.
- **5x5 bidimensional de verdade**: o corpo e a bola passam a andar no plano **XZ**
  (`set_field_mode`), o campo tem 26 x 16 m, a boca do gol aumenta para 2,45 m de meia
  largura e o gol só conta dentro dela. Lateral de fundo e lateral de campo são detectadas
  e a bola volta pelo lado certo.
- **Formações em XZ**: goleiro, dois zagueiros em faixas opostas, um meia e um atacante —
  nada de fila em uma linha. O time adversário espelha X e Z.
- **IA 2D** (`bot_brain.gd`): perseguição só do mais próximo, apoio do segundo, formação
  deslocada pela bola, separação entre companheiros (evita aglomeração), aproximação por
  trás em relação ao próprio gol e goleiro cobrindo a boca do gol em X e Z.
- **Câmera isométrica ortográfica** no 5x5 (yaw 30°, inclinação 40°), com tamanho calculado
  pelo retângulo projetado do campo e follow discreto. O painel de marca do estádio não é
  construído nesse modo (ele flutuava sobre o gramado).
- **EventFeed** (`scripts/ui/event_feed.gd`): cartões que entram pela direita com cabeçalho
  `PLANTÃO DO FUTCRAZY` / `ALERTA DE CAOS`, manchete, comentário e barra de vida. Máximo de
  três na tela, fila de quatro, deduplicação e limpeza no kickoff/menu.
- **Notificações espontâneas** de lances realmente detectados: `NA TRAVE!` (colisão nomeada
  nas traves), `QUE PANCADA!`, `ISSO FOI UM CARRINHO?`, `QUE QUEDA!`, `O GOLEIRO ACORDOU!`,
  `CHUTAÇO!`, `GOL DE VÁRZEA!`/`QUE GOLAÇO!` e `FOI PARA FORA!`, cada um com cooldown.
- **Três eventos novos**: `GRAMADO ENSABOADO` (atrito e direção), `VENTANIA` (força de vento
  sorteada na bola e nos jogadores) e `BOLA DE CHUMBO` (massa 3,2x, quase sem quique).
- **Anti-repetição e cadência**: 8–12 s entre anúncios, 1,8 s de preparação, 8–10 s de efeito,
  30% de combo (máximo dois simultâneos) e os três últimos eventos fora do sorteio.
- **Overlay de debug** (`scripts/ui/debug_overlay.gd`) com **F3** ou `--debug`: limites do
  campo, vaga de formação, alvo/intenção da IA, estado físico, vetores, vento, inclinação e
  janela de eventos. Nunca aparece para o jogador comum.
- **`--smoke-fisica`**: valida os três níveis de impacto, o teto de stun, a levantada natural
  (sem recuperação de emergência) e as travas XZ x 2.5D com um boneco isolado.
- Verificações novas em `--smoke` (13 eventos, tempo sem controle, arcade sem profundidade),
  `--smoke-campo` (largura, faixas de formação em Z, bola em Z, câmera e enquadramento) e
  `--smoke-ui` (5x5 liga XZ, arcade volta ao 2.5D, feed cria e limpa cartões, cadência de
  eventos, ações de profundidade e combo de dois eventos aplicado e limpo por inteiro).

### Mudado
- **`PULAR` do P1 passou de `W` para `E`** e entraram as ações `p1_up`/`p1_down` (`W`/`S`)
  para o 5x5. No modo 1P as setas também movem em XZ. Configurações antigas são migradas
  (`CONFIG_VERSION` 3).
- `home_x` virou `home_pos` (Vector3) e o `BotBrain` recebe a vaga como `Vector2` em XZ.
- Estádio dimensionado por comprimento **e largura**: laterais, círculo central, áreas e
  bandeirinhas proporcionais ao campo; traves nomeadas (`PostL`/`PostR`/`PostBar`).
- A duração dos eventos é normalizada pelo gerenciador (8–10 s), sem tocar no valor
  declarado por cada evento.
- Projeto, CI e documentação passam a apontar para **Godot 4.7.2** (antes 4.6/4.7 misturados).

### Corrigido
- **Jogadores nasciam empilhados na origem** antes de qualquer partida: eles se empurravam e
  empurravam a bola durante o menu. Agora nascem na vaga, congelados.
- **Corpo podia "dormir"** e ignorar o torque de equilíbrio, congelando no ar depois de um
  kickoff. Jogadores agora têm `can_sleep = false`.
- **Gol passando ao lado** da boca do gol contava ponto; agora vira lateral.
- **Chute e carrinho** usavam só o sinal de X; agora seguem a direção real no plano XZ.
- **Corpo lançado para fora do mundo** em combos que mudam o tamanho do colisor (gigante +
  miniaturas durante uma disputa): entrou um teto de velocidade linear/angular e um resgate
  para a vaga de formação quando a posição sai de um envelope seguro.
- **Câmera e tremor**: o tremor não briga mais com o follow nem com a inclinação do campo.

### Não implementado (propostas descartadas nesta versão)
- **Bola gêmea / chuva de bolas** exigiriam suporte a múltiplas bolas no `game.gd` e na IA.
- **Árbitro invasor** precisa de um corpo com colisão e IA própria — fica para depois do
  humanoide articulado.
- **Ragdoll real (`PhysicalBoneSimulator3D`)**: continua fora do jogo; o próximo passo é uma
  cena de laboratório isolada em `scenes/dev/` para comparar com o corpo atual.

## [0.4.0] — 2026-11-25

Esta versão é sobre **identidade e acabamento**: o jogo deixa de parecer um protótipo com
elementos padrão da engine e passa a ter interface, fluxo e configurações de produto.

### Adicionado
- **Identidade visual própria** (`scripts/ui/ui_theme.gd`): paleta de várzea (verde de campo,
  creme envelhecido, amarelo de arbitragem, azul e vermelho dos times), tipografia pesada de
  cartaz via `FontVariation` e caixas de canto vivo. Nenhum asset externo.
- **Menu principal reconstruído**: cartaz desenhado por código (`FcPoster`), marca vetorial
  com bola (`FcLogo`), botões reais com hover/pressionado/foco/desabilitado (`FcButton`),
  carimbo inclinado, versão discreta e o estádio 3D ao fundo.
- **Tela de seleção de modo** com três cartões (nome, descrição, característica, formato e
  mini-campo desenhado) e estado de seleção visível.
- **Tela de opções funcional** em quatro abas: áudio (3 sliders), vídeo (tela cheia, VSync,
  escala da interface), acessibilidade (tremor, flashes, partículas) e partida (duração,
  ritmo dos eventos, dificuldade dos bots). Inclui restaurar padrões com confirmação.
- **Tela de controles** com as cinco ações de cada jogador, remapeamento real, validação de
  conflito, recusa de teclas reservadas e restauração do padrão.
- **Tela de pausa completa**: continuar, reiniciar, controles, opções e voltar ao menu, com
  confirmação para o que descarta a partida. O relógio para de verdade.
- **Tela de resultado** estilo transmissão: vencedor, placar, gols, chutes, carrinhos e
  pancadas, com revanche e volta ao menu.
- **HUD de transmissão**: placar em blocos (time / número / time) com aba de cronômetro,
  tarja do modo, banner de evento colorido, fichas de eventos ativos com tempo restante e
  rodapé de controles gerado a partir das teclas configuradas.
- **Gerenciador central de configurações** (`scripts/settings.gd`, autoload `Settings`) com
  persistência em `user://futcrazy.cfg`.
- **Sistema de ações no InputMap** (`p1_*` / `p2_*`), com alças de seta extras no modo 1P.
- **Buses de áudio** `SFX` e `Ambience` criados em tempo de execução; os sliders controlam
  `Master`, `SFX` e `Ambience` de verdade.
- **Níveis de dificuldade dos bots** (`TRANQUILO`, `NORMAL`, `MALVADO`) que mudam perseguição,
  chance de carrinho e frequência de trapalhadas.
- **Teste `--smoke-ui`**: percorre menu, modos, início de partida, pausa, retomada, resultado,
  revanche, volta ao menu, opções, controles, persistência em disco, conflito de teclas,
  limpeza de eventos e encerramento do áudio.
- **Flags de captura** `--shot-modes`, `--shot-options`, `--shot-controls`, `--shot-credits`,
  `--shot-pause` e `--shot-result`.
- **Workflow de CI** (`.github/workflows/ci.yml`): instala Godot 4.6.3, importa e roda os três
  testes headless.

### Mudado
- `project.godot` passa a declarar **Godot 4.6** (era 4.7) e registra o autoload `Settings`.
- O painel do estádio deixou de duplicar o placar ao vivo e agora mostra a marca do jogo e o
  nome do estádio — o placar de verdade é o do HUD.
- A dica de controles da partida é montada a partir das teclas configuradas.
- A contagem/GOL subiu para cima dos jogadores, sem tapar a jogada.
- README, GDD, CONTRIBUTING e ASSET_LICENSES atualizados para o estado real do jogo (três
  modos, dez eventos, opções e testes).

### Alterado
- **`main.tscn` com hierarquia real**: `Main`, `WorldEnvironment`, `Camera`, `Stadium`, `Ball`,
  `Sfx`, `Events`, `Hud` e `Menu` são nós de verdade, e `game.gd` os obtém com `@onready`
  tipado. Estádio, bola e jogadores de prévia aparecem no editor (`@tool`).
- **Cenas de desenvolvimento**: `scenes/dev/ui_gallery.tscn` (todas as telas de UI sobre o
  estádio) e `scenes/dev/sandbox.tscn` (herda a cena principal e entra direto em um modo),
  ambas executáveis com F6.
- **`docs/DEVELOPMENT.md`**: abertura do projeto, cenas, autoloads, breakpoints, colisões,
  monitores, profiler, testes e receitas de manutenção.

### Corrigido
- **Vazamento de áudio no encerramento** (issue P0): `Sfx.shutdown()` para todos os players,
  solta as referências de stream, duplica o recurso da torcida em vez de mutar o cache
  importado e o jogo espera o AudioServer reciclar os playbacks antes de sair. Não há mais
  avisos de `AudioStreamWAV`/`AudioStreamPlaybackWAV`.
- O ritmo dos eventos configurado nas opções não é mais sobrescrito ao iniciar a partida
  (os testes fixam o próprio ritmo com `events_override`).
- Menu e pausa não dependem mais de teclas numéricas escondidas em texto.

### Removido
- `scripts/menu.gd` e `scripts/hud.gd` (substituídos por `scripts/ui/menu.gd` e
  `scripts/ui/hud.gd`).

## [0.3.0] — 2026-11-22

### Adicionado
- **Modo Campo Todo (5x5)** com campo maior (24 m), câmera aberta, formação por time,
  goleiros com IA própria e troca automática do jogador controlado (seta amarela).
- Opção `3` no menu inicial e flag de captura `--shot-campo`.
- Teste automatizado `--smoke-campo`: valida 10 jogadores, 2 goleiros, gol, evento e limites.
- Áreas, círculo central e linhas de fundo no estádio, dimensionados pelo campo ativo.
- Dica de modo no HUD (`CAMPO TODO • 5 x 5 COM GOLEIROS`) e resumo de estatísticas no fim.
- Preview `@tool` no editor: `main.tscn` mostra estádio, bola e jogadores, sem rodar o jogo.

### Corrigido
- Fogo amigo: carrinho não derruba mais companheiro de time (só na briga generalizada).
- Lateral devolve a bola perto de onde saiu, em vez de teleportar para o centro.
- Bola parada sem ninguém por perto volta ao centro após 6 s (não trava a partida).
- Gol não cancela mais os eventos ativos; o efeito continua valendo no kickoff.
- Evento de briga não sobrescreve mais a dica de controles do modo atual.
- Goleiro sempre corta a bola para frente, nunca para o próprio gol.

## [0.2.0] — 2026-11-22

### Adicionado
- Áudio 100% sintetizado (`tools/gen_audio.py`): chute, pancada, quique, whoosh, apito,
  gol com torcida, vinheta de evento, beeps e ambiência em loop com intensidade dinâmica.
- Dois jogadores locais no mesmo teclado, menu inicial e pausa (`ESC`).
- Tela de fim com revanche (`R`) e volta ao menu (`ESC`).
- Poeira em pousos/carrinhos/chutes, rastro na bola veloz e flash de tela no gol.

## [0.1.0] — 2026-11-22

### Adicionado
- Partida 1x1 de 2 minutos com física livre, chute com recuo, carrinho, stun e kickoff.
- 7 eventos com aviso, duração, combos e limpeza independente.
- Estádio procedural, HUD, bot simples e teste automatizado `--smoke`.
