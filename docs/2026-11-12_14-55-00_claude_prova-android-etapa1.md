# Fase 2 (Android), Etapa 1: relatório da prova técnica do WebView

Data: 2026-11-12. Commit da prova: `2280185` (o app de prova `Neco.UI.MobileProbe.pas` está
nesse commit e saiu no seguinte).

## Aparelho

A prova começou no totem (Gertec SK-210, Android 13, WebView 101). O totem foi desconectado no
meio, e a prova seguiu no **moto g56 5G**: Android 15 (API 35), WebView do Google 156,
1080×2400, densidade 2,44, 8 GB de RAM.

O que foi visto no totem antes de ele sair:
- a camada do WebView fora do lugar certo (abaixo);
- a lista de bloqueio levou 743 ms para carregar (323 a 400 ms no moto).

**Fica pendente para o totem:** repetir a régua e o modo escuro no WebView 101.

## O que ficou no projeto

- `java/io/github/gustavomilena40/necobrowser/NecoWebView.java` e `NecoWebListener.java`,
  compilados por `tools/android_jar.sh` em `lib/necoweb.jar`, que o `.dproj` referencia
  (`JavaReference`). Java 8 sem lambdas: o `android.jar` não traz o `LambdaMetafactory` e o
  dexer do Delphi não faz desugaring.
- `src/engine/Neco.Engine.AndroidBridge.pas`: importação JNI das duas classes. O Delphi
  implementa o `NecoWebListener` com um `TJavaLocal`.
- `tools/build_android.sh`:
  - apaga o dex antigo antes do build, porque o msbuild não reconverte um `.jar` que mudou;
  - falha se o msbuild não rodar (antes, um APK velho era copiado como se fosse novo).

## As cinco perguntas

| Pergunta | Resposta | O que foi preciso |
|---|---|---|
| O WebView fica no lugar certo sobre a tela do FMX (escala, barra de status, girar)? | **Sim** | A camada dos WebViews vai para o `RelativeLayout` do form do FMX (tag `FMXForm`), logo depois do `FormView`, que é a `SurfaceView` onde o FMX desenha. É onde o próprio Delphi põe os controles nativos. Num `addContentView` comum, o WebView fica escondido atrás da superfície. A posição em pixels físicos é `AbsoluteRect` × `GetScreenScale`, sem desconto da barra de status. Girando, o tamanho acompanha (443×829 em pé, 937×310 deitado), sem o app reiniciar. |
| Teclado virtual: o campo da página sobe e não fica atrás do teclado? | **Sim, com ajuste** | O FMX não encolhe a janela quando o teclado abre. O Java mede quanto o teclado cobre (inset `ime()` no Android 11+, área visível da janela antes disso) e encolhe cada WebView até o topo dele. Ao fechar, volta ao tamanho. |
| O filtro do Delphi aguenta a thread de fundo do `shouldInterceptRequest`? | **Sim** | 50 páginas reais (notícias, compras, Wikipédia, sites de fora), 50 carregadas e 0 por tempo esgotado. 5.743 requisições, 419 bloqueadas, 0 erros, 0 quedas. O filtro foi chamado de 20 threads diferentes. Consulta mais lenta: 10,8 ms. Por página, todas as consultas somadas: 5 a 108 ms. O plano B (lista em Java) **não é necessário**. |
| Pausar e voltar: o vídeo para no fundo e volta? | **Sim, com ajuste** | `onPause` e `pauseTimers` param os timers de JavaScript (o contador ficou em 17 durante 10 s no fundo), mas **não param o som**. O `pauseMedia` roda um script que pausa `video` e `audio` e suspende os `AudioContext`. Esses `AudioContext` são registrados por um script injetado no começo de cada página. Com ele, o tocador do app passou de `started` a `stopped` no fundo. Nada recomeça sozinho ao voltar. |
| Memória de um WebView por aba | **Medida** | Tabela abaixo |

### Memória (moto g56, PSS depois de 20 a 30 s em repouso, build Debug)

| Abas vivas | App | Processo da página | Total |
|---|---|---|---|
| 0 (sem WebView) | 168 MB | 0 | 168 MB |
| 1 | 313 MB | 162 MB | 475 MB |
| 3 | 316 MB | 302 MB | 618 MB |
| 6 | 304 MB | 419 MB | 723 MB |

- **Um processo de página só para todas as abas.** O WebView do Android não abre um processo
  por aba, como o WebView2 faz.
- **O primeiro WebView é o mais caro**, +145 MB no próprio app. Desses, 88 MB são da categoria
  "gráficos", o buffer da página numa tela de 1080×2400. O resto é o motor do WebView carregado
  no app.
- **Cada aba a mais custa de 35 a 70 MB.**
- Para a Etapa 4, o limite de 3 páginas vivas é conservador para este aparelho. A proposta é
  decidir o limite pela memória do aparelho (`ActivityManager.getMemoryClass` ou a RAM total), e
  não por um número fixo, e medir de novo no totem (4 GB).

## Modo escuro (Android 13+)

- `setAlgorithmicDarkeningAllowed(true)` sozinho **não faz nada** com o tema do FMX, que é
  claro. A página recebe `prefers-color-scheme: light`.
- Criando o WebView com um contexto de tema escuro (`ContextThemeWrapper` com
  `Theme_DeviceDefault`), a página recebe `dark`, e a página sem cores próprias fica escura.
- **Para a Etapa 2:** o tema é lido quando o WebView é criado. Trocar o tema com a aba aberta
  vai pedir recriar o WebView (guardando o estado), ou valer só para as abas novas.
- **Fica pendente:** testar no WebView 101 do totem.

## Achados para as próximas etapas

- **Main do Delphi:** a thread principal do Delphi **é** a thread de interface do Android. Os
  eventos do WebView chegam direto, sem fila. Só o `shouldBlock` vem de outras threads.
- **Endereços que não são da web:** o Mercado Livre tentou abrir `intent://`, e o WebView deu
  `ERR_UNKNOWN_URL_SCHEME`. A Etapa 2 trata `intent:`, `market:`, `tel:` e `mailto:` no
  `shouldOverrideUrlLoading` (abrir o app certo ou ignorar).
- **Lista de bloqueio:** carregar os 78 mil hosts leva de 0,3 a 0,7 s, na abertura. Na Etapa 6,
  levar para uma thread ou para um formato já pronto.
- **Mais de um aparelho no `adb`:** os scripts precisam do aparelho certo (`ANDROID_SERIAL`).
