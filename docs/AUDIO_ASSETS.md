# Assets de áudio

Todos os efeitos do FutCrazy são **gravações**, não sons sintetizados. Cada arquivo de
`assets/audio/` vem de uma gravação publicada no [Freesound](https://freesound.org) sob
**Creative Commons 0 (CC0 1.0)** — domínio público, sem exigência de atribuição. Os créditos
abaixo são cortesia e registro de procedência, não obrigação legal.

Os trechos foram recortados, normalizados e (no caso da torcida) costurados em loop por
[`tools/build_audio.py`](../tools/build_audio.py), que baixa as fontes originais e reproduz
exatamente os arquivos versionados:

```bash
python3 -m pip install numpy soundfile
python3 tools/build_audio.py            # regera assets/audio/*.wav
godot --headless --path . --import      # reimporta os WAV no Godot
```

## Arquivos em uso

| Arquivo | Duração | O que é | Onde toca | Fonte (ID) | Autor | Licença |
| --- | --- | --- | --- | --- | --- | --- |
| `kick.wav` | 0,20 s | chute forte na bola | chute do jogador e do bot | [555042](https://freesound.org/s/555042/) | bittermelonheart | CC0 |
| `bounce.wav` | 0,42 s | bola quicando no gramado | quique da bola, pouso de jogador, trampolim | [662258](https://freesound.org/s/662258/) | jamesdrake89 | CC0 |
| `hit.wav` | 0,42 s | impacto de corpo | carrinho, pancada, choque entre jogadores | [517744](https://freesound.org/s/517744/) | danlucaz | CC0 |
| `slide.wav` | 1,81 s | corpo arrastando na grama | carrinho deslizando | [390371](https://freesound.org/s/390371/) | Josethehedgehog | CC0 |
| `whoosh.wav` | 0,48 s | deslocamento rápido de ar | chutão, passada veloz, vento, eventos de escala | [719637](https://freesound.org/s/719637/) | zapsplat.com | CC0 |
| `whistle.wav` | 0,38 s | apito de árbitro | início, gol, fim de partida | [538422](https://freesound.org/s/538422/) | Rosa-Orenes256 | CC0 |
| `toot.wav` | 0,17 s | apito curto (mesmo material, corte curto) | contagem regressiva do kickoff | [538422](https://freesound.org/s/538422/) | Rosa-Orenes256 | CC0 |
| `goal.wav` | 3,40 s | explosão de torcida | gol | [346689](https://freesound.org/s/346689/) | deleted_user_2104797 | CC0 |
| `crowd.wav` | 24,00 s | ambiência de estádio em loop | bus `Ambience`, volume segue a tensão da partida | [39733](https://freesound.org/s/39733/) | huubjeroen | CC0 |
| `event.wav` | 1,50 s | vinheta de metais | anúncio e ativação de evento | [705658](https://freesound.org/s/705658/) | laffik | CC0 |
| `ui.wav` | 0,24 s | clique curto | botões, navegação de menu, pausa | [876009](https://freesound.org/s/876009/) | SignatureSoundsOrg | CC0 |
| `moon.wav` | 3,20 s | vento longo | evento GRAVIDADE LUNAR | [726319](https://freesound.org/s/726319/) | ZIP.Creates | CC0 |
| `rumble.wav` | 2,60 s | ronco grave | evento CAMPO INCLINADO | [444422](https://freesound.org/s/444422/) | MTJohnson | CC0 |

`crowd.wav` é a única faixa longa e toca em loop contínuo; as demais são disparadas por
evento de jogo. Nenhum arquivo é música e nenhum pertence a outro jogo, filme ou trilha.

## Mixagem

| Item | Como funciona |
| --- | --- |
| Buses | `SFX` (efeitos) e `Ambience` (torcida) enviam para `Master`; os três têm volume em `OPÇÕES → ÁUDIO` |
| Retrigger | dois disparos do mesmo efeito em menos de 30 ms viram um só (`Sfx.RETRIGGER_MS`) |
| Variação | cada disparo recebe `pitch_scale` aleatório entre 0,96 e 1,05, então a repetição não soa idêntica |
| Torcida | loop com volume entre −30 dB e −11 dB seguindo a intensidade da partida; não é ruído constante no máximo |
| Pausa/menu | o áudio respeita a pausa e é encerrado por `Sfx.shutdown()` ao sair da partida |

## Regras para novos sons

1. A gravação precisa ser **CC0 ou equivalente** (domínio público, sem atribuição obrigatória
   para uso comercial). Nada de áudio ripado de jogos, filmes ou bibliotecas pagas.
2. Adicione a fonte em `SRC` de `tools/build_audio.py`, rode o script e versione o `.wav`.
3. Registre na tabela acima: arquivo, duração, uso, ID, autor e licença.
4. Se o som não existir para uma ação, **deixe a ação sem som**. Um placeholder sintetizado é
   pior do que o silêncio.
