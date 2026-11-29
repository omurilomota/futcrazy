# Changelog

Formato baseado em [Keep a Changelog](https://keepachangelog.com/pt-BR/1.1.0/) e
versionamento semântico.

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
