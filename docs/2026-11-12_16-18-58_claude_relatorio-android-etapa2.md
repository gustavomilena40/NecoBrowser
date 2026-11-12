# Relatório: Android, Etapa 2 (motor completo)

Data: 2026-11-12. Aparelho: moto g56 (Android 15, WebView 156), no lugar do totem, que foi
desconectado. Plano: `docs/2026-11-12_12-39-58_claude_plano-android.md`.

## O que foi feito

- `src/engine/Neco.Engine.AndroidWebView.pas`: o `INecoEngine` inteiro sobre a ponte Java, sem
  mudar a interface. O `Neco.Engine.Factory` escolhe esse motor no Android.
- `java/.../NecoWebView.java`: reescrito. Eventos novos: pop-up, download, tela cheia, favicon,
  foco, link externo e erro de certificado. Métodos novos: tema escuro, pausa, consulta e
  cancelamento de download.
- `src/ui/Neco.UI.Tab.pas`: o filtro de anúncios agora é chamado de threads de fundo (até 20 no
  Android). A contagem continua atômica, e o aviso `tcBlocked` vai para a thread principal por
  `TThread.Queue`, no máximo um aviso pendente por vez. No Windows nada muda: lá o filtro já vem
  na thread principal.
- Os testes rodaram numa tela provisória (`Neco.UI.EngineTest`) que usava o `TNecoTab` de
  verdade. Ela está no commit `b079f67` e foi apagada no commit seguinte.

## Resultado dos testes

| Teste | Resultado |
|---|---|
| Anúncio de site conhecido | correiobraziliense.com.br: 34 bloqueados, contados pelo `TNecoTab` vindos das threads de fundo, sem travar |
| Download | `dummy.pdf` (13 KB) chegou em `/storage/emulated/0/Download/`, com notificação do Android. O progresso chegou ao `INecoDownload` (0 → 13264/13264, `ndsCompleted`) |
| Pop-up | Link com `target=_blank` e `window.open` viram aba nova e carregam |
| Vídeo em tela cheia | Ocupa a tela inteira sem as barras do sistema e volta com elas (`OnFullScreen` True/False) |
| Favicon | Chega como PNG |
| Endereço inexistente | `neNotFound`: vira a página de erro da Neco |
| Sem internet | Não testado: desligar o Wi-Fi derruba o `adb` sem fio. Fica para a Etapa 3, à mão |
| Tema escuro e claro | Troca ao vivo, sem recarregar: `prefers-color-scheme` passa a `dark` em 130 ms e volta a `light` |
| Fechar aba solta a memória | O WebView é destruído (`dumpsys`: `WebViews: 1` depois de fechar 2 de 3). Ver a nota abaixo |
| Atalho de teclado físico | Ctrl+L tratado e não chega à página; F5 chega como VK 116; teclas não tratadas seguem para a página |

## Problema achado e corrigido

**Atalhos de teclado:** o `OnKeyListener` do WebView nunca é chamado, porque o WebView manda as
teclas direto ao Chromium. Agora o NecoWebView é uma subclasse anônima que intercepta em
`dispatchKeyEvent`. Quando o Delphi trata o "apertar" de uma tecla, o "soltar" dela também não
vai para a página.

## Observações e pendências

- **Memória ao fechar abas:** com 3 sites de notícia, o renderer tinha 324 MB. Depois de fechar
  2 abas ficou em 318 MB, e em 326 MB depois de um aviso de memória crítica do sistema. Com uma
  aba só do UOL, o mesmo renderer tem 246 MB. O Chromium segura uns 75 MB que não devolve ao
  sistema, porque todas as abas dividem um único processo de renderer (Etapa 1). Não é
  vazamento nosso: o WebView foi destruído. Para a Etapa 4: o limite de páginas vivas conta
  mais do que fechar abas.
- **Certificado inválido:** o Android não tem página de erro própria do motor, e o `TNecoTab`
  conta com uma para `neCertificate`. Na Etapa 3, a página da Neco tem que cobrir esse caso.
- **Tema escuro abaixo do Android 13:** sem efeito. O escuro depende do tema do Context do
  WebView, que só vale do Android 13 em diante. No Android 10 a 12, o `setForceDark` também
  escureceria sites sem tema escuro (o Windows não faz isso), e escolher a estratégia exige a
  `androidx.webkit`. O totem é Android 13 com WebView 101: falta conferir lá.
- **Ordem dos avisos de erro:** o `TNecoTab` avisa `tcLoading` antes de gravar o erro e de
  avisar `tcError`. É assim também no Windows; quem desenha a tela deve olhar o `tcError`.
- **Favicon:** um site manda vários tamanhos, e o último a chegar vence. Na Etapa 3, ficar com
  o melhor tamanho para a tela.
- **Downloads:** antes do Android 10, vão para a pasta do próprio app. `blob:` e `data:` não
  são aceitos pelo `DownloadManager` e ficam de fora.
- **Medidor de memória:** conta só o processo do app, não o renderer.
- **APK:** 10,4 MB.

## Verificações

- Android64: 0 erros, 0 avisos. Win64 e Win32: 0 erros, 0 avisos.
- `tests\rodar-testes.cmd`: 128 verificações, 0 falhas.
- Arquivos tocados: sem U+FFFD, com BOM nos `.pas` e CRLF em todas as linhas.
- O moto voltou ao estado original: tempo de tela de 60 s, rotação automática desligada, o
  arquivo de teste apagado da pasta Downloads e o app fechado.
