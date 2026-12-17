program NecoBrowserMobile;

{ NecoBrowser no Android (fase 2). Usa o mesmo src do Windows (NecoBrowser.dpr), com a tela
  do celular (Neco.UI.MobileMain) no lugar da do Windows. }

uses
  System.StartUpCopy,
  System.SysUtils,
  FMX.Forms,
  FMX.Skia,
  Neco.Core.Trace in 'src\core\Neco.Core.Trace.pas',
  Neco.Core.Url in 'src\core\Neco.Core.Url.pas',
  Neco.Core.Files in 'src\core\Neco.Core.Files.pas',
  Neco.Core.Blocklist in 'src\core\Neco.Core.Blocklist.pas',
  Neco.Core.Bookmarks in 'src\core\Neco.Core.Bookmarks.pas',
  Neco.Core.History in 'src\core\Neco.Core.History.pas',
  Neco.Core.Settings in 'src\core\Neco.Core.Settings.pas',
  Neco.Core.Favicons in 'src\core\Neco.Core.Favicons.pas',
  Neco.Core.Updater in 'src\core\Neco.Core.Updater.pas',
  Neco.Core.AdExtension in 'src\core\Neco.Core.AdExtension.pas',
  Neco.Engine.Intf in 'src\engine\Neco.Engine.Intf.pas',
  Neco.Engine.Null in 'src\engine\Neco.Engine.Null.pas',
  Neco.Engine.Factory in 'src\engine\Neco.Engine.Factory.pas',
  Neco.Engine.AndroidBridge in 'src\engine\Neco.Engine.AndroidBridge.pas',
  Neco.Engine.AndroidWebView in 'src\engine\Neco.Engine.AndroidWebView.pas',
  Neco.UI.Theme in 'src\ui\Neco.UI.Theme.pas',
  Neco.UI.Tab in 'src\ui\Neco.UI.Tab.pas',
  Neco.UI.Frame in 'src\ui\Neco.UI.Frame.pas',
  Neco.Mascot.Sound in 'src\mascot\Neco.Mascot.Sound.pas',
  Neco.Mascot.Anim in 'src\mascot\Neco.Mascot.Anim.pas',
  Neco.Mascot.AnimLib in 'src\mascot\Neco.Mascot.AnimLib.pas',
  Neco.Mascot.Config in 'src\mascot\Neco.Mascot.Config.pas',
  Neco.Mascot.Acts in 'src\mascot\Neco.Mascot.Acts.pas',
  Neco.Mascot.Actor in 'src\mascot\Neco.Mascot.Actor.pas',
  Neco.Mascot.Character in 'src\mascot\Neco.Mascot.Character.pas',
  Neco.Mascot.Char.AACC in 'src\mascot\Neco.Mascot.Char.AACC.pas',
  Neco.Mascot.Char.Chaos in 'src\mascot\Neco.Mascot.Char.Chaos.pas',
  Neco.Mascot.Stage in 'src\mascot\Neco.Mascot.Stage.pas',
  Neco.Mascot.Sprite in 'src\mascot\Neco.Mascot.Sprite.pas',
  Neco.Mascot.WebRain in 'src\mascot\Neco.Mascot.WebRain.pas',
  Neco.UI.SidePanel in 'src\ui\Neco.UI.SidePanel.pas',
  Neco.UI.Downloads in 'src\ui\Neco.UI.Downloads.pas',
  Neco.UI.Bookmarks in 'src\ui\Neco.UI.Bookmarks.pas',
  Neco.UI.Settings in 'src\ui\Neco.UI.Settings.pas',
  Neco.UI.ErrorView in 'src\ui\Neco.UI.ErrorView.pas',
  Neco.UI.History in 'src\ui\Neco.UI.History.pas',
  Neco.UI.DefaultBrowser in 'src\ui\Neco.UI.DefaultBrowser.pas',
  Neco.UI.Shortcuts in 'src\ui\Neco.UI.Shortcuts.pas',
  Neco.UI.Instance in 'src\ui\Neco.UI.Instance.pas',
  Neco.UI.App in 'src\ui\Neco.UI.App.pas',
  Neco.UI.MobileMain in 'src\ui\Neco.UI.MobileMain.pas';

begin
  // O FMX desenha pelo Skia: ícones e texto das barras saem lisos (sem o serrilhado do
  // desenho padrão do Android). A biblioteca (libsk4d.a) vai dentro do .so do app.
  GlobalUseSkia := True;
  Application.Initialize;
  // No Android o Run volta na hora (o laço de mensagens é o do próprio Android) e o form
  // só nasce depois. Por isso o app (dados, lista de bloqueio, motor) é criado pela tela,
  // no primeiro OnShow, e vive até o processo acabar. Gravar os dados quando o app vai
  // para o fundo é a etapa 4.
  Application.CreateForm(TFormMobile, FormMobile);
  Application.Run;
end.
