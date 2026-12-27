# Legenda: plano completo do app

Este é o único plano que você precisa seguir. Os arquivos em `docs/superpowers/` são o histórico em inglês. Se algo lá for diferente daqui, vale este arquivo.

## 1. O que é

Um app para macOS que mostra em português, ao vivo, tudo o que aparece em inglês no app Brilliant. O português fica por cima do texto original, no mesmo lugar, e você continua clicando no Brilliant normalmente. O app também lê a lição em voz alta.

**Deu certo se** você faz uma lição inteira em português e esquece que existe um tradutor.

**Deu errado se** o português cobre um botão ou uma resposta, pisca, chega tarde ou muda o sentido de um exercício.

## 2. Como o app fica

**Na lição**
- O português cobre cada parágrafo, com o mesmo tamanho, cor e fundo do inglês.
- Cliques, arrastos e rolagem passam direto para o Brilliant.
- Segurar a tecla Option direita mostra o inglês. Soltar volta para o português.
- Fórmulas, números, letras soltas e código ficam como estão.

**A pílula flutuante** (branca, com detalhes azuis, pode ser arrastada e lembra a posição)
- Liga e desliga a tradução, com um ponto de status
- Toca e para a voz
- "Ver em inglês nesta tela", para exercícios que dependem das palavras em inglês
- Ajustes

**Primeira abertura**, em três passos: permitir a gravação de tela, baixar os idiomas da Apple e escolher se quer baixar o tradutor melhor e a voz.

**Cores:** branco, azul `#1F6BFF` para ações e azul claro `#EAF1FF` para destaques. No modo escuro, a pílula é azul-marinho.

**Movimento**
- O português aparece em 180 ms.
- Quando chega a tradução melhor, só os parágrafos que mudaram trocam, em 250 ms, uma única vez.
- Tudo some na hora enquanto a tela rola ou se move.
- A pílula abre com uma mola suave.
- Com "Reduzir movimento" ligado no macOS, só há transições simples.

## 3. Como funciona

```
Janela do Brilliant
  → captura só essa janela (ScreenCaptureKit)
  → espera o texto parar por 250 ms
  → lê o inglês (Apple Vision)
  → junta as linhas em parágrafos
  → traduz na hora (Apple Translation)
  → desenha o português por cima
  → melhora a tradução (TranslateGemma, Hugging Face)
  → lê em voz alta (Kokoro, Hugging Face)
```

Tudo roda no Mac, de graça e sem chave de API. A internet só serve para baixar modelos e idiomas.

| Função | Escolha | Observação |
|---|---|---|
| Tradução instantânea | Apple Translation | Já vem no macOS |
| Tradução melhor, 24 GB de memória ou mais | TranslateGemma 12B, 4 bits | Cerca de 6,7 GB |
| Tradução melhor, 16 a 23 GB | TranslateGemma 4B, 4 bits | Confirmar o tamanho antes de baixar |
| Menos de 16 GB | Só Apple | |
| Voz | Kokoro 82M | Vozes `pf_dora`, `pm_alex`, `pm_santa` |
| Voz para comparar | Qwen3-TTS 0.6B | Fala português; sotaque brasileiro não garantido |
| Voz reserva | Voz da Apple | |

Os limites de memória são estimativas e precisam ser testados no seu Mac.

## 4. Onde estamos

| Parte | Situação |
|---|---|
| Tarefas 1 a 6 e 6b: lógica de texto (`Sources/LegendaCore`) | Pronta. 134 testes passam no Linux |
| Tarefa 7: app na barra de menus e janela de configuração | Escrita, mas **ainda não compilou em nenhum Mac** e não foi revisada |
| Tarefas 8 a 17 | Não começaram |

O app ainda não traduz nada. Isso começa na tarefa 10.

## 5. Regras do projeto

- macOS 26 ou mais novo, Mac com chip da Apple, Xcode 26, Swift 6.
- Todo texto que o usuário vê fica em português do Brasil.
- `LegendaCore` tem só lógica pura. Importa `Foundation` e, no Mac, `CoreGraphics` com `#if canImport(CoreGraphics)`. Nada de tela ali.
- As medidas em `LegendaCore` são em pontos, a partir do canto superior esquerdo da janela.
- O menor tamanho de letra é 85% do original. Se não couber, fica em inglês.
- Imagens da tela ficam só na memória e nunca são salvas.
- O repositório é público: nada de senhas ou dados pessoais.
- Uma tarefa por vez. Só passe para a próxima com os testes passando e o app abrindo.

**Comandos**

```bash
swift test
```

```bash
scripts/make-app.sh && open dist/Legenda.app
```

**Assinatura:** sem uma identidade fixa, o macOS pode pedir a permissão de tela de novo a cada build. Para evitar isso, entre com seu Apple ID em Xcode > Settings > Accounts, crie um certificado "Apple Development" e defina `LEGENDA_SIGN_ID` com o nome dele antes de rodar o script.

## 6. Etapa 1: a prova

Objetivo: ver o português da Apple em cima do Brilliant, rápido e alinhado.

### Tarefa 7: terminar o app básico
- [ ] Rodar `swift test` no Mac e corrigir os erros de compilação. Se um teste de `LegendaCore` falhar só no Mac, descobrir a causa antes de mudar o teste.
- [ ] Gerar e abrir o app. Conferir o ícone na barra de menus, a janela branca e os botões "Abrir Ajustes do Sistema" e "Baixar idiomas".
- [ ] Tirar de `.github/workflows/mac.yml` o passo temporário "Show Translation API".
- [ ] Conferir se o app reconhece quando o Brilliant está aberto (`isBrilliant` em `Readiness.swift`).

**Pronto quando:** com a permissão dada, os idiomas baixados e o Brilliant aberto, o menu diz "Traduzindo para o português."

### Tarefa 8: ver e ler a janela do Brilliant
Criar `BrilliantWindow.swift`, `WindowCapture.swift` e `TextReader.swift`.

```swift
struct WindowSnapshot: Equatable, Sendable { let id: CGWindowID; let frame: CGRect; let isVisible: Bool }
@MainActor final class BrilliantWindow { func current() -> WindowSnapshot? }
struct Frame: @unchecked Sendable { let image: CGImage; let windowSize: CGSize; let tileHashes: [UInt64]; let time: TimeInterval }
actor WindowCapture { func frames(of window: CGWindowID) async throws -> AsyncStream<Frame>; func stop() async }
struct TextReader: Sendable { func read(_ image: CGImage, windowSize: CGSize) async throws -> [TextLine] }
```

- [ ] Teste com a imagem `docs/superpowers/plans/assets/brilliant-intro.png` (janela de 1000 x 567,5 pontos): deve achar "Intro to Language Models", um parágrafo de duas linhas que termina em "are everywhere." e o botão "Continue" com centro perto de (500, 520,5).
- [ ] Ler com `RecognizeTextRequest`: nível preciso, idioma `en-US`, detecção automática desligada. Ignorar linhas abaixo de `minimumConfidence`.
- [ ] Achar a maior janela visível do Brilliant. Ela conta como não visível quando outra janela a cobre. As janelas da própria Legenda não contam.
- [ ] Capturar no máximo 10 quadros por segundo, sem cursor e sem sombra, na escala nativa, divididos em 16 x 12 blocos. Reiniciar se a janela mudar de tamanho ou de monitor.
- [ ] `Frame.time` e `ChangeDetector.tick` usam o mesmo relógio.

**Pronto quando:** o teste passa e o app consegue listar os parágrafos da lição aberta.

### Tarefa 9: traduzir com a Apple
Criar `AppleTranslator.swift`.

```swift
protocol Translating: Sendable { func translate(_ blocks: [Block]) async throws -> [Int: String] }
actor AppleTranslator: Translating { init() }
```

- [ ] Usar `TranslationSession(installedSource:target:)`. No macOS 26.4 ou mais novo, usar `preferredStrategy: .lowLatency`.
- [ ] Colocar o ID do bloco em `clientIdentifier`, porque a Apple não documenta a ordem das respostas.
- [ ] Teste: dois blocos entram, os mesmos dois IDs saem, nenhum vazio, e "Continue" volta traduzido.

**Pronto quando:** o teste passa no seu Mac com os idiomas instalados.

### Tarefa 10: desenhar por cima da lição
Criar `Overlay.swift`, `Coordinator.swift` e `ProofLog.swift`.

```swift
struct PlacedText: Equatable { let placement: Placement; let background: RGB; let ink: RGB }
@MainActor protocol OverlayShowing { func show(_ texts: [PlacedText], over window: WindowSnapshot); func hide() }
@MainActor final class Coordinator {
  init(translator: any Translating, overlay: any OverlayShowing)
  func start(); func stop()
  func tilesChanged(unread: Set<Int>, moving: Set<Int>)
  func handle(lines: [TextLine], frame: Frame, unread: Set<Int>, moving: Set<Int>) async
  func windowChanged(_ window: WindowSnapshot?)
}
```

- [ ] Ordem: `mergeRead`, `groupParagraphs`, `shouldTranslate`, `LessonState.apply`, traduzir, `placeBlocks`, `visible`, desenhar. `mergeRead` roda antes de `noteRead`.
- [ ] Linhas novas nunca se juntam com uma linha mantida só porque toca um bloco em movimento.
- [ ] Textos não traduzidos, como fórmulas, vão para `placeBlocks` em `otherText`.
- [ ] Um ponto é fundo quando cada canal de cor está a até 10 do fundo do bloco. Pontos fora da imagem não são fundo.
- [ ] O painel não tem borda, não recebe foco, ignora o mouse, acompanha tela cheia e tem o tamanho da janela do Brilliant.
- [ ] Preencher os dois retângulos de `patches` e depois escrever o português na largura `fit.size.width`.
- [ ] Gravar `settle_to_draw_ms,block_count,unfitted_count` em `~/Library/Logs/Legenda/proof.csv`.

Testes, com tradutor e painel falsos:
- [ ] tradução atrasada nunca aparece na tela nova
- [ ] tudo some assim que os blocos mudam
- [ ] some quando a janela se move ou é coberta, e volta quando ela para
- [ ] tradução lenta não trava a próxima leitura
- [ ] um bloco que continua na tela não é pedido de novo
- [ ] tradução que falhou é tentada de novo, no máximo 3 vezes
- [ ] fórmulas não vão para o tradutor

**Pronto quando:** você vê português em cima de uma lição real.

### Tarefa 11: testar em 20 telas reais
Inclua um exercício de arrastar, uma rolagem, uma múltipla escolha e uma animação. Anote em `docs/proof-results.md`.

| O que medir | Passa se |
|---|---|
| Tempo típico até o português aparecer | até 0,7 s |
| Tempo nos 10% mais lentos | até 1,2 s |
| Telas em que o português cobre um botão ou resposta | no máximo 2 de 20 |
| Cliques, arrastos ou rolagens bloqueados | 0 |
| Português antigo em tela nova | 0 |
| Português sobrando em cima de outro app | 0 |
| Pisca com a tela parada por 60 s | não |

**Pare aqui e decida.** Se ficou lento ou desalinhado, corrija antes de seguir. Não vale fazer o resto em cima de uma base ruim.

## 7. Etapa 2: o app completo

### Tarefa 12: pílula e ajustes
- [ ] Pílula flutuante com os quatro controles da seção 2, animação de mola e modo escuro
- [ ] Tecla Option direita mostra o inglês
- [ ] "Ver em inglês nesta tela" vale até a tela mudar
- [ ] Quando o português não cabe, ele aparece ao passar o mouse sobre o inglês

**Pronto quando:** você controla tudo sem abrir o menu, e a pílula não atrapalha os cliques na lição.

### Tarefa 13: glossário e traduções salvas
- [ ] Glossário editável com o termo em inglês, o português desejado e as versões erradas a trocar
- [ ] A correção acontece depois da tradução, porque o TranslateGemma não aceita instruções
- [ ] Termos sem versão errada conhecida não são alterados, para não quebrar gênero e plural
- [ ] Traduções salvas no Mac, com um botão para apagar

**Pronto quando:** "language model" sai sempre como "modelo de linguagem" nos casos cadastrados, e uma tela repetida aparece na hora.

## 8. Etapa 3: tradução melhor

### Tarefa 14: TranslateGemma
- [ ] Usar a biblioteca `mlx-swift-lm` (github.com/ml-explore/mlx-swift-lm)
- [ ] Mostrar tamanho e termos de uso do Gemma antes de baixar. O download continua de onde parou e o arquivo é conferido
- [ ] Escolher o modelo pela memória do Mac
- [ ] A Apple aparece primeiro, e a versão melhor troca uma única vez. Meta: até 3 s por parágrafo
- [ ] Descarregar o modelo após 5 minutos sem uso ou quando faltar memória
- [ ] Se falhar, a tradução da Apple continua, sem mensagem de erro sobre a lição

### Tarefa 15: comparação às cegas
- [ ] Comparar 30 trechos reais sem saber qual tradutor fez cada um

**O TranslateGemma só fica se você preferir pelo menos 18 dos 30.** Senão, remova: ele ocupa disco, memória e bateria.

## 9. Etapa 4: voz

### Tarefa 16: ler a lição
- [ ] Usar a biblioteca `mlx-audio-swift` (github.com/Blaizzy/mlx-audio-swift). Ela pede Swift 6.3 ou mais novo
- [ ] Escrever números, porcentagens e contas por extenso antes de falar. Sem isso, "33%" fica mudo
- [ ] Lista de pronúncia editável para nomes e termos como "ChatGPT" e "token"
- [ ] Tocar a tela toda de cima para baixo, com a frase atual em azul claro
- [ ] Ícone de som ao lado do parágrafo quando o mouse chega perto
- [ ] Parar ao mudar de tela. Leitura automática desligada por padrão
- [ ] Se o Kokoro falhar, usar a voz da Apple

**Pronto quando:** a voz começa em até 1 s com o modelo já carregado.

### Tarefa 17: escolher a voz
- [ ] Ouvir Kokoro e Qwen3-TTS nas mesmas frases e escolher uma. O sotaque do Kokoro pode não soar totalmente brasileiro

## 10. Riscos

- **Apple Vision:** nunca foi testado com o Brilliant. É o maior risco da etapa 1.
- **Bordas finas:** uma borda encostada no texto pode ser coberta. Confira nos botões da tarefa 11.
- **Exercícios de palavras:** o app não os reconhece sozinho. Use "Ver em inglês nesta tela".
- **Texto dentro de animações** pode continuar em inglês.
- **Termos de uso do Brilliant** não foram verificados. Trate o app como uso pessoal.

**Fora da versão 1:** outros apps, outros idiomas, App Store e reconhecimento de fala.
