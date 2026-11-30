# Licenças de assets

## Áudio — CC0 (terceiros)

Todos os efeitos e a ambiência de estádio são **gravações** do [Freesound](https://freesound.org)
publicadas sob **Creative Commons 0 (CC0 1.0)**: domínio público, uso comercial permitido, sem
atribuição obrigatória. Nada foi extraído de jogos, filmes ou bibliotecas pagas.

| Item | Origem | Licença | Atribuição exigida |
| --- | --- | --- | --- |
| `assets/audio/*.wav` (13 arquivos) | Freesound — IDs, autores e links em [`docs/AUDIO_ASSETS.md`](docs/AUDIO_ASSETS.md) | CC0 1.0 | não (crédito é cortesia) |

Os WAV versionados são recortes das gravações originais, feitos por
[`tools/build_audio.py`](tools/build_audio.py) (recorte, normalização, loop da torcida). Rodar
o script de novo reproduz os mesmos arquivos; o MP3 de origem fica em cache em `.preview/sfx`.

## Texturas e céu — CC0

| Item | Origem | Licença | Atribuição exigida |
| --- | --- | --- | --- |
| `assets/textures/*_diff_1k.jpg` (grama, concreto, metal) | imagens CC0 em resolução 1k, nomes no padrão de download do catálogo Poly Haven | CC0 1.0 | não |
| `assets/sky/puresky_1k.hdr` | HDR de céu CC0, mesmo padrão de nomenclatura | CC0 1.0 | não |

Esses arquivos entraram no repositório antes desta versão e **o link de cada download não foi
registrado**. Ao mexer neles, anote a página de origem na tabela acima.

## Produzido pelo projeto

| Item | Origem | Licença | Atribuição exigida |
| --- | --- | --- | --- |
| Modelos e materiais 3D (`assets/models/*.glb`) | gerados por [`tools/blender/`](tools/blender) | mesma do repositório | não |
| Estádio, torcida, jogadores, bola, efeitos e UI | código do projeto (`scripts/`) | mesma do repositório | não |
| Ícone (`icon.svg`) | desenhado no próprio projeto | mesma do repositório | não |
| Tipografia da interface | fonte de fallback embutida na engine, deformada em tempo de execução por `FontVariation` (peso, espaçamento e inclinação) | OFL (embutida na engine Godot) | não |
| Engine | Godot 4.7 | MIT | não (não redistribuímos binários da engine) |

## Regra para assets futuros

Ao adicionar qualquer arquivo externo (modelo, textura, som, fonte, animação), registre nesta
tabela — ou em `docs/AUDIO_ASSETS.md`, se for áudio: **arquivo, autor, origem (URL), licença e
exigência de atribuição**. Sem essa linha, o asset não entra no repositório.

## Licença do repositório

O repositório **não tem arquivo `LICENSE`**. Até que o proprietário escolha uma licença, o
código deve ser tratado como **todos os direitos reservados**. Os assets de terceiros são CC0 e
não impõem condição sobre o código; a escolha de licença do projeto continua livre.
