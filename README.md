# FutCrazy

Futebol de várzea com física solta: um jogo de comédia física cujo cenário é uma partida de
futebol. O corpo não obedece, o gramado tem opinião e a cada poucos segundos o estádio
anuncia mais uma regra absurda no telão do céu.

Godot 4.7 · GL Compatibility · 3 modos · 13 eventos · áudio gravado (CC0) · interface
desenhada em código.

> **Futebol ridículo de propósito.** O caos é a proposta: física exagerada, carrinho que leva
> três jogadores junto, goleiro que agarra o nada. A regra que guia o projeto está em
> [`docs/DIRECAO.md`](docs/DIRECAO.md).

![Partida no modo 5x5: goleiro agarrando a bola](docs/images/defesa.png)

## 1. O jogo

Você não joga futebol: você tenta sobreviver a ele. O corpo é uma caixa com centro de massa
baixo, então chutar forte empurra quem chutou, carrinho mal calculado termina em queda e a
recuperação é física — o jogador levanta do jeito que a física deixar.

Por cima da partida, eventos caóticos mudam as regras do mundo por alguns segundos: pernas
três vezes maiores, gravidade lunar, campo inclinado, gramado ensaboado, invasão de um
gigante, bola de chumbo. Eles se combinam, são anunciados no céu do estádio e acabam sozinhos.

**Estado atual:** jogável de ponta a ponta (três modos, goleiros com defesa de mãos, opções
persistentes, remapeamento de teclas, quatro suítes de teste headless). Não há multiplayer
online, nem versão publicada em loja; o projeto roda a partir do código-fonte no editor.

![Gameplay: kickoff, chute e gol](docs/images/gameplay.gif)

## 2. Telas

| Menu principal | Escolha de modo |
| --- | --- |
| ![Menu](docs/images/menu.png) | ![Modos](docs/images/modos.png) |

| Campo todo (5x5) | Eventos no céu |
| --- | --- |
| ![Campo](docs/images/campo.png) | ![Eventos](docs/images/eventos.png) |

| Partida arcade | Controles e remapeamento |
| --- | --- |
| ![Partida](docs/images/partida.png) | ![Controles](docs/images/controles.png) |

Todas as imagens acima foram geradas pela própria build do repositório com as flags de
captura (`--shot*`) e vivem em [`docs/images/`](docs/images). A captura do campo todo é da
build 0.7 (ritmo novo); a de 0.6 continua em `docs/images/campo-0.6.png` para comparar o
enquadramento e a velocidade da bola lado a lado.

## 3. Funcionalidades

### Modos

| Modo | Campo | Câmera | O que é |
| --- | --- | --- | --- |
| **1 x BOT** | 21 m | lateral, follow suave | você contra um bot atrapalhado |
| **2 JOGADORES** | 21 m | lateral, follow suave | mesmo teclado, um de cada lado |
| **CAMPO TODO (5x5)** | 26 x 16 m | isométrica ortográfica | dez jogadores, goleiros, profundidade real e troca automática do controlado |

No 5x5 a bola e os corpos andam no plano XZ: dá para correr por dentro, pela lateral e em
diagonal. Você controla sempre o jogador azul mais próximo da bola — a seta acima da cabeça e
o anel no gramado mostram quem está na sua mão; o resto do time — incluindo o goleiro — joga
sozinho, com perseguição, apoio, formação deslocada e separação entre companheiros.

### Goleiros

Goleiros são jogadores como os outros, com uma regra a mais: podem **defender com as mãos**.

- **Captura** quando a bola está ao alcance, na altura certa e dentro da região de defesa —
  o goleiro estica os braços, as luvas fecham em volta da bola e ela fica presa às mãos.
- **Posse curta** de 1,35 s, com a física da bola desligada; depois ele lança para o campo na
  direção do ataque.
- **Rebatida** em bolas rápidas demais para agarrar: a bola sai espalmada para longe do gol.
- **Segurança**: dois goleiros nunca seguram a mesma bola, bola presa não faz gol nem gera
  lateral, e gol, lateral, pausa, reinício e fim de partida limpam a posse na hora.

### Eventos

A cada 12–18 s (padrão) o letreiro do céu anuncia `PREPARE-SE` por 2,4 s e o evento vale por
8–10 s. Há 22% de chance de dois ao mesmo tempo, e o evento continua valendo depois do gol.
Os três últimos usados ficam fora do sorteio, então nada se repete em sequência.

| Evento | Efeito |
| --- | --- |
| PERNAS GIGANTES | pernas 3x maiores, alcance e potência de chute absurdos |
| CABEÇÃO | cabeça enorme com colisor real e equilíbrio péssimo |
| BOLA DE BORRACHA | bola muito mais elástica, leve e rosa |
| CAMPO DE TRAMPOLIM | chão e jogadores quicando sem parar |
| VELOCIDADE ABSURDA | todo mundo ~1,5× mais rápido e difícil de controlar |
| BRIGA GENERALIZADA | `S` vira soco; a bola fica, mas ninguém quer jogar |
| INVASÃO DOS GIGANTES | um jogador aleatório vira um gigante |
| GRAVIDADE LUNAR | todo mundo flutua, pulos longos, bola demora a cair |
| CAMPO INCLINADO | o gramado entorta e tudo é puxado para um lado |
| MINIATURAS | todo mundo encolhe e a bola vira um planeta |
| GRAMADO ENSABOADO | o chão perde atrito e os jogadores deslizam |
| VENTANIA | um vento sorteado empurra bola e jogadores |
| BOLA DE CHUMBO | a bola triplica de massa, para de quicar e fica cinza |

Cada evento liga e desliga só o que ligou (modificadores multiplicativos por id), então
combinações não brigam e nada fica residual ao acabar o tempo, reiniciar ou voltar ao menu.

### Interface

- **Placar** no canto superior esquerdo, com cronômetro e tarja do modo.
- **Letreiro de eventos no céu** (`scripts/sky_events.gd`): nome do evento (ou combo), estado
  e tempo restante numa faixa fina no alto do quadro, sobre a arquibancada — nunca sobre o
  gramado.
- **EventFeed**: cartões de transmissão com eventos e lances reais (`NA TRAVE!`,
  `QUE PANCADA!`, `QUE DEFESA!`), no máximo três na tela.
- **Rodapé de controles** gerado a partir das teclas configuradas, então remapear não deixa a
  ajuda mentindo.
- Menu, modos, opções, controles, créditos, pausa e resultado, todos desenhados por código em
  `scripts/ui/` (sem imagens de UI, sem fontes externas).

### Opções (todas funcionam)

| Aba | Opção | O que muda de fato |
| --- | --- | --- |
| ÁUDIO | volume geral / efeitos / torcida | volume dos buses `Master`, `SFX` e `Ambience` |
| VÍDEO | tela cheia, VSync, escala da interface | modo da janela, sincronia vertical e `content_scale_factor` |
| ACESSIBILIDADE | tremor, flashes, partículas | shake da câmera, flash de tela e poeira |
| PARTIDA | duração (1/2/3 min), ritmo dos eventos, dificuldade dos bots | tempo de jogo, intervalo/combos e agressividade da IA |

As preferências vivem em `user://futcrazy.cfg` e continuam salvas depois de fechar o jogo.
`RESTAURAR PADRÕES` pede confirmação antes de apagar tudo.

## 4. Controles

| Ação | Jogador 1 (AZUL) | Jogador 2 (VERMELHO, 2P) |
| --- | --- | --- |
| Mover para a esquerda | `A` | `←` |
| Mover para a direita | `D` | `→` |
| Pular | `W` | `↑` |
| Chutar | `ESPAÇO` | `ENTER` |
| Carrinho / ataque físico | `S` | `CTRL` |
| Profundidade (só no 5x5) | `↑` / `↓` | — |

Fixos: `ESC` pausa · `R` reinicia · `F11` tela cheia · `ENTER` confirma · `ESC` volta.

- No modo 1P as **setas** também servem como alternativa para mover (e para a profundidade no
  5x5); no 2P elas ficam reservadas para o jogador vermelho.
- Todas as ações de cada jogador podem ser **remapeadas** em `CONTROLES`. O jogo recusa tecla
  repetida e tecla reservada, e avisa qual ação já usa aquela tecla.
- Configurações antigas são migradas automaticamente: quem estava no padrão anterior
  (`PULAR` em `E`, carrinho em `SHIFT`, profundidade em `W`/`S`) passa para o padrão novo, e
  quem tinha remapeado à mão mantém o que escolheu.

## 5. Instalação e execução

Pré-requisitos:

- **Godot 4.7** (o projeto declara `config/features = 4.7` e é verificado em `4.7.2.stable`).
  A build padrão com renderer *GL Compatibility* já serve; não há plugin nem dependência de
  asset store.
- Git, para clonar.

```bash
git clone <url-do-repositorio> futcrazy
cd futcrazy

# abrir no editor
godot -e --path .

# rodar direto no menu
godot --path .
```

Para entrar direto em um modo sem passar pelo menu, rode `scenes/dev/sandbox.tscn` (F6) ou
mude `autostart_mode` no nó raiz de uma cópia de `main.tscn` no Inspector.

Na primeira execução o Godot importa os assets (`assets/models`, `assets/textures`,
`assets/audio`, `assets/sky`). Se preferir fazer isso sem abrir a janela:

```bash
godot --headless --path . --import
```

Exportação: o projeto não versiona presets de exportação. Para gerar um binário, instale os
templates de exportação da mesma versão da engine e crie o preset em *Projeto → Exportar*
(Windows Desktop ou Linux/X11). O jogo não usa nada específico de plataforma.

## 6. Estrutura do projeto

```
main.tscn                     cena principal (hierarquia explícita de nós)
project.godot                 versão, autoload Settings, GL Compatibility
scripts/game.gd               modos, estados, gols, kickoff, câmera, testes headless
scripts/player.gd             corpo físico, chute, carrinho, stun, defesa do goleiro
scripts/ball.gd               bola, quique, rastro, posse do goleiro, modificadores
scripts/bot_brain.gd          IA de linha e de goleiro (perseguição, apoio, captura)
scripts/stadium.gd            estádio procedural dimensionado pelo campo
scripts/sky_events.gd         letreiro 3D de eventos no céu
scripts/settings.gd           configurações, persistência e InputMap (autoload)
scripts/audio.gd              pool de efeitos, torcida em loop, buses e shutdown
scripts/event_manager.gd      aviso → ativação → duração → limpeza
scripts/events/*.gd           um arquivo por evento
scripts/ui/                   menu, HUD, feed, tema, botões e marca (tudo em código)
scripts/dev/                  galeria de UI e sandbox (ferramentas de desenvolvimento)
assets/models|textures|sky    modelos GLB, texturas e céu HDR
assets/audio/                 gravações CC0 usadas pelo jogo (ver docs/AUDIO_ASSETS.md)
tools/blender/                scripts que geram os modelos GLB
tools/build_audio.py          recorta e normaliza as gravações de áudio
docs/GDD.md                   game design document
docs/DEVELOPMENT.md           guia de desenvolvimento e depuração
docs/AUDIO_ASSETS.md          origem, autor e licença de cada som
docs/images/                  capturas geradas pela própria build
scenes/dev/                   ui_gallery.tscn e sandbox.tscn (F6)
.github/workflows/ci.yml      importação + testes headless
```

## 7. Desenvolvimento e testes

```bash
godot --headless --path . --import          # reimporta assets novos
godot --headless --path . -- --smoke        # arcade: eventos, gol, 2P, tempo ereto
godot --headless --path . -- --smoke-campo  # 5x5: elenco, goleiros, posse, letreiro, campo
godot --headless --path . -- --smoke-fisica # física: níveis de impacto, stun, travas XZ
godot --headless --path . -- --smoke-ui     # telas, persistência, teclas, migração, áudio
godot --headless --path . -- --smoke-ritmo  # instrumentação: 20 s em cada modo, sem eventos
```

As suítes saem com código 1 em caso de falha e imprimem `RESULTADO: OK` no fim. Elas usam
`Engine.time_scale = 2.0` e cenários determinísticos (posição de bola, goleiro e eventos),
então não dependem de sorte da partida.

`--smoke-ritmo` não é teste de aprovação: ele roda 20 s de bola rolando em 1xBOT e 20 s no
5x5, **com os eventos desligados**, e imprime velocidade média/pico dos jogadores e da bola,
quantos jogadores disputam a região da bola, o espaçamento entre companheiros, quantas trocas
de jogador aconteceram e a contagem de chutes/carrinhos/pancadas. Serve para comparar
mudanças de balanceamento com números em vez de impressão.

Capturas de tela (gravam em `.preview/preview.png`, fora do controle de versão):

```bash
godot --path . -- --shot           # partida arcade em câmera lenta
godot --path . -- --shot-campo     # campo todo
godot --path . -- --shot-menu      # menu principal
godot --path . -- --shot-modes     # seleção de modo
godot --path . -- --shot-options   # opções
godot --path . -- --shot-controls  # controles
godot --path . -- --shot-credits   # créditos
godot --path . -- --shot-pause     # pausa
godot --path . -- --shot-result    # fim de partida
godot --path . -- --shot-eventos   # letreiro de eventos no céu (cenário forçado)
godot --path . -- --shot-defesa    # goleiro segurando a bola (cenário forçado)
godot --path . -- --shot-gif       # 40 quadros em .preview/frames para montar um GIF
```

Ferramentas de depuração: **F3** liga o overlay de diagnóstico (limites do campo, estado
físico, vaga de formação, alvo da IA, temporizadores e modificadores ativos) e **F6** roda a
cena aberta — `main.tscn`, `scenes/dev/ui_gallery.tscn` ou `scenes/dev/sandbox.tscn`. Guia
completo com breakpoints, monitores e profiler em [`docs/DEVELOPMENT.md`](docs/DEVELOPMENT.md).

## 8. Assets e créditos

| Item | Origem | Licença |
| --- | --- | --- |
| Efeitos sonoros e ambiência (`assets/audio/*.wav`) | gravações do Freesound, recortadas por `tools/build_audio.py` | CC0 1.0 |
| Modelos e materiais 3D (`assets/models/*.glb`) | gerados por `tools/blender/` | mesma do repositório |
| Texturas e céu HDR (`assets/textures`, `assets/sky`) | pacotes CC0 (ver [`ASSET_LICENSES.md`](ASSET_LICENSES.md)) | CC0 |
| Estádio, torcida, jogadores, bola, UI e tipografia da interface | código do projeto (`scripts/`) | mesma do repositório |

Autores, links e o uso de cada som estão em [`docs/AUDIO_ASSETS.md`](docs/AUDIO_ASSETS.md);
a tabela completa de licenças, em [`ASSET_LICENSES.md`](ASSET_LICENSES.md).

## 9. Contribuição

Fluxo Gitflow + gitmoji, hook de mensagem de commit e checklist de PR estão em
[`CONTRIBUTING.md`](CONTRIBUTING.md). Resumo:

```bash
git config core.hooksPath _githooks
git switch -c feature/minha-ideia develop
# ... commits no formato "✨ feat(escopo): descrição no imperativo"
```

Antes de abrir o pull request, rode `--import` e as quatro suítes headless listadas acima. Se
mexer em áudio, regere os WAV com `tools/build_audio.py` e atualize
[`docs/AUDIO_ASSETS.md`](docs/AUDIO_ASSETS.md). Issues e PRs são bem-vindos; descreva o
comportamento observado, o esperado e como reproduzir.

## 10. Licença

O repositório **não tem arquivo `LICENSE`**: até que o proprietário escolha uma licença, o
código deve ser tratado como **todos os direitos reservados**. Os assets de terceiros usados
no jogo são CC0 (domínio público) e não impõem condição sobre o código — veja
[`ASSET_LICENSES.md`](ASSET_LICENSES.md).

## Documentação

- [`docs/GDD.md`](docs/GDD.md) — design: pilares, mecânicas, eventos e regras.
- [`docs/DEVELOPMENT.md`](docs/DEVELOPMENT.md) — ambiente, arquitetura, debug e receitas.
- [`docs/AUDIO_ASSETS.md`](docs/AUDIO_ASSETS.md) — procedência e licença de cada som.
- [`CHANGELOG.md`](CHANGELOG.md) — histórico de versões.
- [`CONTRIBUTING.md`](CONTRIBUTING.md) — fluxo de branches, commits e revisão.
