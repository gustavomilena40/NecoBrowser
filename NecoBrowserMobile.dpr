program NecoBrowserMobile;

{ NecoBrowser no Android (fase 2). Usa o mesmo src do Windows (NecoBrowser.dpr), com a tela
  do celular (Neco.UI.MobileMain) no lugar da do Windows. }

uses
  System.StartUpCopy,
  FMX.Forms,
  Neco.Core.Trace in 'src\core\Neco.Core.Trace.pas',
  Neco.Core.Url in 'src\core\Neco.Core.Url.pas',
  Neco.Core.Files in 'src\core\Neco.Core.Files.pas',
  Neco.Core.Settings in 'src\core\Neco.Core.Settings.pas',
  Neco.Core.Blocklist in 'src\core\Neco.Core.Blocklist.pas',
  Neco.Engine.Intf in 'src\engine\Neco.Engine.Intf.pas',
  Neco.Engine.Null in 'src\engine\Neco.Engine.Null.pas',
  Neco.Engine.Factory in 'src\engine\Neco.Engine.Factory.pas',
  Neco.Engine.AndroidBridge in 'src\engine\Neco.Engine.AndroidBridge.pas',
  Neco.Engine.AndroidWebView in 'src\engine\Neco.Engine.AndroidWebView.pas',
  Neco.UI.Theme in 'src\ui\Neco.UI.Theme.pas',
  Neco.UI.Frame in 'src\ui\Neco.UI.Frame.pas',
  Neco.UI.Neco in 'src\ui\Neco.UI.Neco.pas',
  Neco.UI.Tab in 'src\ui\Neco.UI.Tab.pas',
  Neco.UI.MobileMain in 'src\ui\Neco.UI.MobileMain.pas',
  Neco.UI.EngineTest in 'src\ui\Neco.UI.EngineTest.pas';

begin
  Application.Initialize;
  // PROVISÓRIO (etapa 2): os testes do motor no lugar da tela do celular.
  Application.CreateForm(TFormEngineTest, FormEngineTest);
  Application.Run;
end.
