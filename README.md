# Galática

Arcade espacial 2D para **Mac Intel (x86_64)**, feito com Swift, SpriteKit, AppKit e AVFoundation. Funciona inteiramente offline: pixel art original gerada no código, efeitos sonoros sintetizados e nenhuma dependência externa.

## Abrir e jogar

Abra `Galatica.xcodeproj` no Xcode, selecione o scheme compartilhado **Galatica**, destino **My Mac**, e execute com **⌘R**. Pressione **Enter** na tela inicial.

O executável compilado também pode ser aberto diretamente:

```sh
open build/Build/Products/Release/Galatica.app
```

### Requisitos

- Mac Intel, macOS **12.0 ou posterior**. Esse mínimo foi escolhido porque todos os frameworks e APIs usados estão disponíveis nele; o binário declara `minos 12.0`.
- Xcode 15 ou posterior para compilar; Swift 5.9 ou posterior para os testes SwiftPM. O projeto usa o modo de linguagem Swift 5.
- Ambiente verificado: Mac **x86_64**, macOS **26.7.3**, Xcode **26.4**, Swift **6.3**, SDK macOS **26.4**.
- Sem conta Apple, downloads, gerenciador de pacotes ou conexão de rede para jogar/compilar. Os comandos abaixo desativam assinatura para a execução local.

A janela pode ser redimensionada. SpriteKit preserva o campo vertical **480 × 720 (2:3)** com barras laterais quando necessário. Use o botão verde da janela ou **⌃⌘F** para tela cheia.

## Controles

| Tecla | Ação |
| --- | --- |
| ← / → ou A / D | Movimento horizontal contínuo |
| Espaço, mantendo pressionado | Disparo repetido |
| Enter | Iniciar / nova partida / continuar após pausa |
| P ou Esc | Pausar / continuar |
| R | Reiniciar após Game Over |
| M | Ativar / desativar áudio |
| ⌘N | Nova partida pelo menu |
| ⌃⌘F | Tela cheia |
| ⌘Q | Sair |

Perder o foco pausa a partida e limpa as teclas pressionadas. Voltar à janela mantém a pausa até confirmação.

## Regras

- Três vidas totais inicialmente: a nave ativa e duas reservas. O rodapé mostra as **reservas**.
- Abelhas amarelas/vermelhas, borboletas azuis e comandantes verdes entram em grupos por curvas Bézier, formam um esquadrão móvel, mergulham, disparam e retornam. Comandantes têm dois pontos de resistência e ficam azuis após o primeiro impacto; podem levar escoltas.
- Dificuldade cresce com a fase, respeitando limites de velocidade, projéteis e atacantes simultâneos definidos em `Difficulty`.
- Vida extra em **20.000 pontos** e a cada **60.000** adicionais, até **seis vidas**. Uma marca atingida quando já há seis vidas é consumida, sem acumular vidas ocultas.
- Desafios a cada **quatro fases**, com 40 alvos que percorrem curvas sem disparar. Bônus de 100 por acerto; acertar todos concede **10.000 de bônus** e destaque de perfeito. A pontuação normal dos alvos também é concedida.
- Uma fase só termina quando todos os inimigos programados foram gerados e destruídos ou concluíram sua saída. Intervalos entre grupos não encerram a fase.
- Recorde e preferência de áudio persistem em `UserDefaults` do app (`dev.pedro.Galatica`).

| Inimigo | Formação / entrada | Durante ataque, feixe ou retorno |
| --- | ---: | ---: |
| Abelha | 50 | 100 |
| Borboleta | 80 | 160 |
| Comandante | 150 | 400 |

### Captura e resgate

Um comandante para acima da nave e abre um feixe trator. Após 0,7 segundo de preparação, tocar o cone com o caça efetua a captura, consome uma vida e vincula o caça à identidade daquele comandante. A detecção usa a mesma geometria do desenho, incluindo as bordas e o tamanho do caça. Se restarem vidas, outra nave entra com proteção temporária; capturar a última encerra a partida.

Havendo um comandante disponível na formação, a primeira tentativa de feixe é priorizada após seis segundos de jogo na fase e as seguintes a cada 12 segundos, respeitando as vagas de ataque e os mergulhos em andamento. O feixe não depende mais de sortear um comandante entre todos os inimigos. Caças duplos, caças ausentes durante reposição e partidas com outro caça ainda capturado não permitem uma nova captura.

Destruir **o comandante portador enquanto ataca, emite o feixe ou retorna do ataque** liberta o caça e forma duas naves lado a lado. O conjunto tem uma área de colisão maior e dispara dois projéteis paralelos. Um impacto remove a nave resgatada e devolve o conjunto à forma simples, sem descontar outra vida. Resgatar não acrescenta uma vida à reserva.

Destruir o portador **na formação ou durante sua entrada** perde a oportunidade de resgate: o caça capturado torna-se vermelho, desce como um objeto hostil e sai do campo. Ele pode ser atingido ou colidir com o jogador e não concede pontos. Atirar diretamente no caça ainda preso também o destrói, sem descontar vidas novamente. Identidades e estados impedem pontuação, captura e resgate duplicados.

## Compilar e validar

```sh
# App Debug para Intel
xcodebuild -project Galatica.xcodeproj -scheme Galatica \
  -configuration Debug -arch x86_64 -derivedDataPath build \
  CODE_SIGNING_ALLOWED=NO build

# App Release para Intel
xcodebuild -project Galatica.xcodeproj -scheme Galatica \
  -configuration Release -arch x86_64 -derivedDataPath build \
  CODE_SIGNING_ALLOWED=NO build

# Testes de lógica, sem interface gráfica
swift test --arch x86_64

# Verificação completa: lógica, Debug, app nativo e Release
Scripts/verify.sh
```

`Scripts/verify.sh` cria logs e `smoke.json` em `build/validation/`. O teste do aplicativo exige uma sessão gráfica macOS ativa. Ele abre uma **SKView real**, exercita a cena com passos de tempo controlados e termina com código diferente de zero se alguma verificação falhar. Preserva o recorde e a preferência de áudio anteriores.

Para rodar apenas esse teste após compilar Debug:

```sh
build/Build/Products/Debug/Galatica.app/Contents/MacOS/Galatica \
  --smoke-test --report /tmp/galatica-smoke.json
```

Os **22 testes XCTest** verificam pontuação única, vidas, proteção, captura da última vida, identidade do comandante, resgate, perda de uma nave dupla, caça capturado atingido, vidas extras e limites, ondas pendentes, transições únicas, bônus de desafio e a geometria de captura do raio trator. Estão no pacote SwiftPM da raiz: abra `Package.swift` no Xcode para executá-los pelo Test Navigator ou use `swift test`. O scheme do aplicativo compila e executa o jogo; os testes de lógica são executados pelo pacote.

O teste do app verifica captura nas bordas do feixe, proteção Debug sem bloquear captura, aquecimento, limites do cone, nave ausente, captura única, ataque natural sem configuração Debug e mergulho completo pelo F2, além de menu, início, movimento contínuo e seus limites, disparo mantido, colisão de projétil, resistência dupla, pontuação única, perda de vida, pausa por foco, continuação, áudio, captura, feixe, retorno, resgate, nave dupla → simples, Game Over, reinício limpo, caça solto/atingido, última vida, avanço, desafio com saída, desafio perfeito e delta anormal.

### Atalhos disponíveis somente em Debug

| Tecla | Cenário |
| --- | --- |
| F1 | Ir à fase de desafio 4 |
| F2 | Iniciar mergulho e raio trator reais, alinhados ao jogador; a captura acontece pelo feixe |
| F3 | Fazer o portador mergulhar e destruí-lo pelo fluxo real de resgate |
| F4 | Aplicar um impacto, removendo proteção para testar a perda |
| F5 | Eliminar a onda inteira, incluindo grupos ainda pendentes |
| F6 | Alternar proteção contra disparos/colisões; o raio trator continua capturando |

Em teclados Apple, pode ser necessário **Fn + F1…F6**. F2 depende de ainda haver um comandante na onda e de estar em configuração simples. Para testar o feixe naturalmente, alinhe-se abaixo de um comandante durante seu ataque. Pressione F2 e aguarde aproximadamente três segundos sem se mover ou disparar para observar a captura real. Depois, F3 e F4 verificam resgate e perda da segunda nave. F6 protege de dano durante esse teste sem bloquear o raio trator. F1 seguido de F5 verifica o desafio perfeito. Os atalhos e `--smoke-test` não existem no Release.

Para exibir o contador nativo de FPS/nós em Debug:

```sh
open build/Build/Products/Debug/Galatica.app --args --show-fps
```

## Organização

- `Galatica/App/main.swift`: aplicação, janela, menus, SKView e teclado.
- `Galatica/Core/GameRules.swift`: tabela de pontos, dificuldade, vidas, captura/resgate e progresso de fases, sem dependência de SpriteKit.
- `Galatica/Game/GameScene.swift`: estados da partida e atualização por delta time.
- `Galatica/Game/StageDirector.swift`: grupos, formação, curvas, mergulhos, escoltas, feixe, retorno e desafios.
- `Galatica/Game/Entities.swift`: naves, projéteis, trajetórias e categorias de física.
- `Galatica/Game/Combat.swift`: colisões por varredura, dano, captura, resgate e efeitos.
- `Galatica/Game/PixelArt.swift`: texturas locais com filtro nearest e quadros de asas/dano.
- `Galatica/Game/Audio.swift`: seis efeitos WAV sintetizados, vozes limitadas e falha de áudio tolerada.
- `Galatica/Game/Interface.swift`: telas, HUD, estrelas, vidas e marcadores de fase.
- `Galatica/Game/DebugTools.swift`: atalhos e validação no app, condicionados a `DEBUG`.
- `Tests/GalaticaCoreTests`: testes independentes da apresentação.
- `Scripts/generate_project.py`: gerador local do `.xcodeproj`, sem bibliotecas externas; execute após acrescentar/remover fontes.

A simulação rejeita intervalos maiores que 250 ms e limita passos a 1/30 s. A entrada usa estado das teclas, sem depender da repetição do sistema. A colisão de projéteis varre o segmento entre quadros; categorias SpriteKit complementam os contatos da nave. Consumo de projéteis, estados de inimigos e identidades de eventos impedem contatos repetidos. Projéteis, partículas e ações encerrados são removidos; uma nova partida limpa os nós e estados. As texturas são mantidas em cache, o cenário usa 95 estrelas, há no máximo oito projéteis amigos e 24 inimigos, e cada explosão cria 12 fragmentos breves. A SKView busca 60 FPS.

## Escopo da validação

Verificado em 1 de dezembro de 2026: builds **Debug e Release x86_64**, **22/22 testes de lógica** e **35/35 verificações no aplicativo**. A inspeção da janela confirmou tela inicial, arte, movimento, disparos, HUD, pausa e tela cheia com proporção preservada. O contador nativo indicou aproximadamente **57–60 FPS** durante a inspeção (medição pontual, não um benchmark prolongado).

Compilação e execução são verificadas no Mac Intel descrito acima, que possui Radeon Pro 5500 XT; o desempenho em GPU integrada permanece sem medição. O deployment target macOS 12 está declarado e inspecionado no binário; não há uma instalação de macOS 12 disponível para testar a execução nessa versão. A validação de áudio confirma geração/reprodução pela API e alternância da preferência; não substitui uma avaliação auditiva em diferentes dispositivos. A assinatura é local, sem notarização para distribuição pública.

Referência de mecânicas: [manual clássico de Galaga](https://www.nintendo.co.jp/clv/manuals/en/pdf/CLV-P-NABNE_en.pdf). Este projeto é uma homenagem independente com código, sprites e sons próprios.
