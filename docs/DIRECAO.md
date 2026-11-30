# Direção criativa — identidade do FutCrazy

Este documento vale para **toda** mudança de gameplay, arte, áudio e UI. Se uma proposta
entrar em conflito com ele, a proposta é que muda.

## O que o FutCrazy é

Um jogo de futebol **arcade**, de comédia física e humor propositalmente absurdo. Não é — e
não deve tentar ser — um simulador de futebol. O objetivo não é eliminar o caos: é fazer o
caos produzir **momentos memoráveis e compreensíveis**.

> O FutCrazy deve ser um jogo de futebol ridículo, não um jogo ridículo de tão malfeito.

A meta de experiência: alguém vê 20 segundos de gameplay e pensa *"que jogo maluco é esse?
quero jogar"*.

## O que preservar sempre

- **Física exagerada**: corpos que tombam, quicam e voam.
- **Colisões engraçadas**: carrinho que leva três jogadores junto é conteúdo, não bug.
- **Personagens desajeitados**, feitos de primitivas — a estética é parte da piada.
- **Carrinhos absurdos**, inclusive fora de hora.
- **Gols inesperados**, inclusive os que ninguém sabe explicar.
- **Eventos malucos** e imprevisíveis.
- **Humor visual e sonoro**: exagerado e cartunesco é melhor que realista.
- **Torcida e estádio caricatos**: bonecos esquisitos pulando descoordenadamente valem mais
  que uma arquibancada fotorrealista.

## O que não fazer

- **Não priorizar realismo** em detrimento da diversão.
- **Não implementar formação tática rígida**: os jogadores precisam apenas de comportamento
  minimamente inteligente para não virarem uma pilha de bonecos. Zonas fixas, marcação
  individual e "posição tática" não são objetivos do projeto.
- **Não perseguir animação realista** de captura de movimento; exagero e leitura valem mais.
- **Não adicionar sistemas complexos** (árbitro, impedimento, VAR, táticas) só porque jogos
  de futebol convencionais têm.
- **Não deixar a IA tecnicamente defeituosa** confundindo defeito com graça: um bot que
  erra o carrinho é engraçado; um bot que ignora a bola, trava no lugar ou age diferente
  para cada time é bug.

## Os três critérios de toda mudança

1. **Aumenta a diversão?**
2. **Preserva a identidade cômica?**
3. **Melhora a experiência sem eliminar a imprevisibilidade?**

Se a resposta a qualquer um for "não", a solução precisa ser repensada — não empurrada.

## Prioridades atuais

Em ordem. O que está acima manda mais que o que está abaixo.

1. Reduzir a velocidade excessiva de todos os modos. (feito em 0.7)
2. Tornar o 5x5 compreensível sem perder o caos. (feito em 0.7)
3. Câmera e identificação da bola.
4. IA sem aglomeração constante, mas engraçadamente incompetente.
5. Resposta dos controles e das colisões.
6. Eventos malucos com frequência equilibrada.
7. Personagens e animações cômicas.
8. Torcida, estádio e efeitos visuais.
9. Áudio cartunesco de qualidade (fim do procedural).
10. Menus, apresentação de gols e reinícios.

Itens 1, 2 e 6 foram atacados na 0.7 (`scripts/balance.gd`, `bot_brain.gd`,
`event_manager.gd`). Os de baixo continuam abertos — e agora com critério escrito.

## Como isso vira decisão técnica

- **Caos controlado**: o limite não é a força, é a leitura. Um carrinho pode mandar três
  jogadores para longe; dez corpos em cima da bola o tempo todo é confusão. Quando um lance
  fica ilegível, a resposta preferida é melhorar a leitura (contraste da bola, rastro,
  câmera, marcador), não cortar a potência do lance.
- **Ritmo**: os números de ritmo vivem em [`scripts/balance.gd`](../scripts/balance.gd), com o
  motivo de cada um documentado. Mexer em um muda todos os modos — ajuste olhando o jogo,
  não a planilha.
- **IA engraçadamente incompetente**: hesitação, erro de carrinho e cambaleio são
  intencionais. O que não pode acontecer é a IA parar de disputar a bola, perseguir um ponto
  fixo a partida inteira ou se comportar diferente por time.
- **Áudio**: efeitos cartunescos e exagerados, gravados (ver
  [`AUDIO_ASSETS.md`](AUDIO_ASSETS.md)). Nada de síntese procedural.
- **Testes não julgam graça**: `--smoke*` garantem que nada quebrou. Se um ajuste passa nos
  testes e ficou sem piada, o ajuste está errado.

## Exemplos de decisões já tomadas sob esta direção

| Decisão | Por quê |
| --- | --- |
| VELOCIDADE ABSURDA em 1,45× (era 2,05×) | com 2× a piada virava borrão: não dava para ver o tropeço |
| Combos em 22% e com pares incompatíveis | caos ocasional diverte; caos permanente cansa |
| Separação de 2,8 m entre companheiros | evita o amontoado sem criar marcação tática |
| Bola com teto de 15 m/s | o chutão continua um chutão, mas dá para seguir a trajetória |
| Bots conduzindo com toque curto | o toque cheio a cada 0,34 s era pingue-pongue, não futebol de várzea |
