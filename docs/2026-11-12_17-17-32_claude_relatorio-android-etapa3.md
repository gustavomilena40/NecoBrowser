# Relatório: Android, Etapa 3 (a tela do celular)

Data: 2026-11-12. Aparelho: moto g56 (Android 15, WebView 156). Plano:
`docs/2026-11-12_12-39-58_claude_plano-android.md`.

## O que foi feito

- `src/ui/Neco.UI.MobileMain.pas` (novo): a tela do celular, `TFormMobile`, que implementa
  `INecoWindow`. Reaproveita `TNecoTab`, os painéis, o tema, os sprites e o `TNecoApp`. A
  `Neco.UI.Main` (Windows) não mudou.
  - **Em cima:** a caixa de endereço com cadeado, estrela e recarregar, e a linha de progresso.
    As sugestões ocupam a tela inteira enquanto se digita.
  - **Embaixo:** voltar, avançar, a Neco, o botão de abas com a contagem e o menu (três
    pontos, com o número de barrados).
  - **Grade de abas:** cartões com favicon, título e a foto da página. A aba ativa tem borda
    azul. Fecha arrastando para o lado ou no X; "+" cria aba.
  - **Menu e menu do toque longo:** folhas que sobem de baixo. Enquanto estão abertas, a
    página dá lugar à foto dela, escurecida. Deitado, a folha tem no máximo 560 de largura e
    rola.
  - **Painéis em tela cheia:** Favoritos, Histórico, Downloads, Configurações e Atalhos. A
    tela de atalhos só aparece no menu com teclado físico.
  - **Botão voltar:** fecha, nesta ordem, o endereço ou as sugestões, a folha, o painel, a
    grade e o vídeo em tela cheia. Se nada estiver aberto, volta na página; se não houver
    para onde voltar, manda o app para o fundo (`moveTaskToBack`), como o Chrome.
  - **Toque longo:** num link, "abrir em nova aba" e "copiar link"; numa imagem, "abrir
    imagem em nova aba" e "baixar imagem".
  - **Teclado físico:** os mesmos atalhos do Windows (Ctrl+L/T/W/R/D/H/J, Ctrl+Tab, Alt+←/→,
    F5, F1, Esc).
- **Motor (`INecoEngine`):**
  - `CapturePreview` tira a foto da página: no Android é `WebView.draw` num bitmap e vira
    JPEG de 600 de largura; no Windows devolve vazio.
  - `DownloadUrl` baixa um endereço; no Windows não faz nada, porque o menu do próprio
    WebView2 já baixa.
  - Evento novo `OnContextMenu`, para o toque longo.
- **Java:** `capture`, `download`, toque longo (`getHitTestResult`), `toast`, `toBack`,
  `hasHardwareKeyboard`, `openDownloaded` (abre o arquivo baixado no app certo) e
  `showDownloads`. O botão voltar de dentro da página também chega ao Delphi.
- **Página de erro (`Neco.UI.ErrorView`):**
  - a coluna se ajusta à largura do celular e, deitado, a Neco encolhe; no Windows a coluna
    continua com 520×380;
  - caso novo de certificado inválido (só no Android) e texto próprio para "sem internet" no
    celular;
  - na grade, a aba com erro mostra o nome do site e a foto da tela da Neco.
- **Configurações no Android:** sem as linhas que só valem no Windows: barra de favoritos,
  navegador padrão e atualização automática. O atualizador do exe e a extensão de anúncios
  do YouTube não rodam no celular.
- **Favicon:** ao mudar de site, o ícone do site anterior é apagado. Antes, o ícone do Google
  ficava em outra página.
- **Log:** no Android, o `NecoTrace` vai sempre para o logcat (tag `NecoWeb`), e exceções não
  tratadas aparecem como `excecao: ...`.

## Duas mudanças de rumo durante a etapa

- **O app nasce no primeiro OnShow da tela, e não no dpr.**
  - No Android, `Application.Run` volta na hora e o form só é criado depois.
  - O dpr liberava o `NecoApp` depois do `Run`, e a tela o encontrava nulo. O app morria na
    partida só com "Process exited cleanly (1)".
  - Agora o `TFormMobile` cria o `NecoApp` no primeiro OnShow (sugestão sua), e ele vive até
    o processo acabar.
  - Gravar os dados quando o app vai para o fundo fica para a Etapa 4.
- **Skia ligado no celular** (sugestão sua): `GlobalUseSkia := True` e `FMX.Skia` no
  `NecoBrowserMobile.dpr`, mais o define `SKIA` no `NecoBrowserMobile.dproj`. Ícones e texto
  saem lisos. O APK foi de 11,6 MB para 20,6 MB, porque a biblioteca entra dentro do `.so`.

## Resultado dos testes

| Teste | Resultado |
|---|---|
| Navegar só com o polegar | Endereço, Enter, voltar, avançar, abas e menu ficam todos na metade de baixo ou na barra de cima. Ao tocar no endereço, o texto todo fica selecionado e o teclado abre |
| Abrir e fechar 10 abas pela grade | 10 abas abertas pelo "+", com fotos na grade, que rola. Fechadas 5 arrastando e 4 no X, até sobrar 1, a ativa |
| Menu e painéis sem piscar | Menu: a foto da página aparece escurecida embaixo. Painéis: tela cheia. Tocar fora da folha fecha |
| Girar a tela | Menu, grade, Histórico e página de erro se refazem deitados e voltam certos em pé |
| Tema escuro e claro | Troca pelo menu, em tudo: barras, folha, grade e painéis |
| Botão voltar | Fecha teclado e endereço → folha → painel → grade, volta na página e por fim manda o app para o fundo. O processo continua vivo e, ao voltar ao app, tudo está como estava |
| Toque longo | Link: "abrir em nova aba" abre a aba e mostra o aviso. Imagem: "baixar imagem" baixa (Example.jpg, 9 KB, aviso "Baixando") |
| Downloads | O item aparece concluído. Tocar nele abre o seletor do Android ("Arquivos", "Files do Google") |
| Favoritos | A estrela fica amarela e aparece o aviso; o item está no painel |
| Página de erro | Endereço inexistente: a Neco caída, com o texto inteiro, em pé e deitado |

## Problemas achados e corrigidos

- **App morria na partida:** era o `NecoApp` liberado no dpr. Ver acima.
- **Folha do menu:** cortava os textos da direita e, deitado, passava do tamanho da tela.
  Agora ela rola e tem largura máxima.
- **Página de erro:** o texto era cortado no celular e, deitado, a página passava por cima
  das barras.
- **Favicon do site anterior:** corrigido no motor, quando o site muda.
- **Aba com erro na grade:** tinha a foto da página anterior e o título da página de erro do
  WebView ("Página da Web não disponível"). Agora tem a foto da Neco e o nome do site. O
  título também vale para a aba do Windows.
- **Abrir o arquivo baixado dava `EJNIFatal: method not found`:** o `necoweb.jar` estava mais
  velho que o `NecoWebView.java`. Gerei o jar de novo.

## Pendências

- **Campo de endereço (TEdit):** o estilo de campo do Android ainda deixa um traço fino sob o
  texto. Esconder as peças do estilo não resolve tudo. Combinado com você: vai ser uma etapa
  intermediária própria, com um projeto de teste separado.
- **Cor da barra de status:** o `SystemStatusBar.BackgroundColor` é aplicado, mas a barra
  continua cinza escura. É provável que seja o Android 15 (app de alvo 35 desenha de ponta a
  ponta e ignora a cor). Fica para a etapa do TEdit ou para a Etapa 4.
- **Aba sem foto:** mostra só um círculo no lugar da foto.
- **Sugestões:** não deu para avaliar com o histórico curto do aparelho.
- **Sem internet:** continua sem teste, porque desligar o Wi-Fi derruba o `adb`. Precisa ser
  à mão.
- **Google:** a página dele não troca de tema ao vivo; ela lê o tema só ao carregar.
- **Downloads:** a lista some quando o app é fechado (como no Windows).

## Fora do código desta etapa

Arquivos do projeto do **Windows** que mudaram fora do que fiz, com horário entre 16:43 e
16:58 (parece o "ativar Skia" da IDE aplicado no projeto do Windows):

- `NecoBrowser.dpr`: ganhou `FMX.Skia` e `GlobalUseSkia := True`.
- `NecoBrowser.dproj` ganhou:
  - as plataformas Android e o define `SKIA`;
  - o ícone padrão do Delphi no lugar do `data\neco.ico`;
  - uma cópia do pós-compilação começando com `&&copy`, o que faz a compilação Win32 falhar
    nesse passo. O exe sai, mas o `blocklist-hosts.txt` não é copiado.
- `NecoBrowser.res`: mudou (já estava modificado antes).
- `NecoBrowser.Artwork/Android/`: pasta nova.

Nenhum deles entrou no commit da etapa.
