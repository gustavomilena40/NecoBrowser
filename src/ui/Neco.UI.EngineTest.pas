unit Neco.UI.EngineTest;

{ PROVISÓRIO (fase 2, etapa 2): testes do motor do Android pela TNecoTab de verdade.
  Apagado no fim da etapa. O teste vem do intent:  am start -S -n <pacote>/<atividade> --es cmd <teste>
    ads:<url>       abre a página e conta os bloqueados
    popup           página com link target=_blank e window.open (toque com o adb)
    download:<url>  baixa o arquivo e acompanha o progresso
    video           vídeo com botão de tela cheia (toque com o adb); sai sozinho depois de 3 s
    favicon:<url>   tamanho do favicon recebido
    error:<url>     erro da navegação
    dark            página que mostra o esquema de cor; liga o escuro em 3 s e desliga em 6 s
    close           3 abas; fecha 2 depois de carregadas (memória medida pelo adb)
    keys            página em foco; registra as teclas de atalho (adb input keycombination)
  Tudo vai para o logcat com a etiqueta NecoWeb. As páginas de teste falam pelo título. }

interface

uses
  System.SysUtils, System.Classes, System.Types, System.UITypes, System.Diagnostics,
  System.Generics.Collections,
  FMX.Types, FMX.Controls, FMX.Forms, FMX.Graphics, FMX.Objects, FMX.StdCtrls, FMX.Layouts,
  FMX.Platform,
  Neco.Core.Blocklist, Neco.Engine.Intf, Neco.UI.Tab, Neco.UI.Theme, Neco.UI.Neco;

type
  TFormEngineTest = class(TForm)
  private
    FStrip: TRectangle;
    FStage: TNecoStage;
    FStatus: TLabel;
    FPage: TLayout;
    FBlocklist: TNecoBlocklist;
    FTabs: TObjectList<TNecoTab>;
    FCmd: string;
    FClock: TStopwatch;
    FTimer: TTimer;
    FStep: Integer;
    FLoaded: Integer;
    procedure BuildUI;
    procedure FormResized(Sender: TObject);
    procedure LoadBlocklist;
    procedure Log(const AText: string);
    function NewTab: TNecoTab;
    procedure PlaceTabs;
    procedure Start;
    procedure Tick(Sender: TObject);
    procedure TabChanged(Sender: TObject; AChange: TNecoTabChange);
    procedure TabNewWindow(Sender: TObject; const AUrl: string);
    procedure TabDownload(Sender: TObject; const ADownload: INecoDownload);
    procedure DownloadChanged(Sender: TObject);
    procedure TabKey(Sender: TObject; AKey: Word; AShift: TShiftState; var AHandled: Boolean);
    procedure TabFocus(Sender: TObject);
    procedure TabNavigated(Sender: TObject; const AUrl: string);
    procedure TabFullScreen(Sender: TObject; AValue: Boolean);
    function DataUrl(const AHtml: string): string;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
  end;

var
  FormEngineTest: TFormEngineTest;

implementation

{$R NecoData.res}

uses
  System.ZLib, System.NetEncoding, System.TypInfo,
  Androidapi.Helpers, Androidapi.JNI.App, Androidapi.JNI.GraphicsContentViewText,
  Androidapi.JNI.JavaTypes,
  Neco.Core.Settings, Neco.Engine.AndroidBridge, Neco.Engine.Factory;

const
  CPopup =
    '<!doctype html><html><head><meta name="viewport" content="width=device-width,initial-scale=1">' +
    '<title>popup</title></head><body style="margin:0;font:22px sans-serif">' +
    '<a href="https://example.com/?de=link" target="_blank" style="display:block;height:45vh;' +
    'background:#cde;padding:24px">link com target=_blank</a>' +
    '<button style="display:block;width:100%;height:45vh;font-size:22px" ' +
    'onclick="window.open(''https://example.org/?de=window.open'')">window.open</button>' +
    '</body></html>';

  CVideo =
    '<!doctype html><html><head><meta name="viewport" content="width=device-width,initial-scale=1">' +
    '<title>video</title></head><body style="margin:0;background:#000">' +
    '<video id="v" style="width:100%" playsinline muted loop ' +
    'src="https://interactive-examples.mdn.mozilla.net/media/cc0-videos/flower.mp4"></video>' +
    '<button style="display:block;width:100%;height:50vh;font-size:28px" onclick="var v=' +
    'document.getElementById(''v'');v.play();v.requestFullscreen()">tela cheia</button>' +
    '<script>document.addEventListener("fullscreenchange",function(){document.title=' +
    '"fullscreen="+(document.fullscreenElement?1:0)})</script></body></html>';

  CDark =
    '<!doctype html><html><head><meta name="viewport" content="width=device-width,initial-scale=1">' +
    '<meta name="color-scheme" content="light dark"><title>esquema</title></head>' +
    '<body style="font:22px sans-serif;padding:24px"><h1>Esquema de cor</h1><script>' +
    'var q=matchMedia("(prefers-color-scheme: dark)");function f(){document.title="esquema="+' +
    '(q.matches?"dark":"light")}q.addEventListener("change",f);f()</script></body></html>';

  CKeys =
    '<!doctype html><html><head><meta name="viewport" content="width=device-width,initial-scale=1">' +
    '<title>teclas</title></head><body style="font:22px sans-serif;padding:24px">' +
    '<input id="i" style="font-size:22px;width:90%" autofocus><script>' +
    'document.getElementById("i").focus();document.addEventListener("keydown",function(e){' +
    'document.title="pagina recebeu "+(e.ctrlKey?"ctrl+":"")+e.key})</script></body></html>';

  CCloseUrls: array[0..2] of string = ('https://g1.globo.com/', 'https://www.uol.com.br/',
    'https://www.terra.com.br/');

{ TFormEngineTest }

constructor TFormEngineTest.Create(AOwner: TComponent);
var
  I: JIntent;
  Cfg: TNecoEngineConfig;
begin
  inherited CreateNew(AOwner);
  FClock := TStopwatch.StartNew;
  NecoSetTheme(ntDark);
  Fill.Kind := TBrushKind.Solid;
  Fill.Color := Palette.Toolbar;
  FTabs := TObjectList<TNecoTab>.Create(True);
  FBlocklist := TNecoBlocklist.Create;
  BuildUI;
  OnResize := FormResized;
  I := TAndroidHelper.Activity.getIntent;
  if (I <> nil) and I.hasExtra(StringToJString('cmd')) then
    FCmd := JStringToString(I.getStringExtra(StringToJString('cmd')));
  Log('inicio cmd=' + FCmd);
  LoadBlocklist;
  Cfg := Default(TNecoEngineConfig);
  Cfg.BackgroundColor := $FFFFFFFF;
  NecoEngineSetup(Cfg);
  FTimer := TTimer.Create(Self);
  FTimer.Interval := 1000;
  FTimer.OnTimer := Tick;
  FTimer.Enabled := True;
  Start;
end;

destructor TFormEngineTest.Destroy;
begin
  if FTimer <> nil then
    FTimer.Enabled := False;
  FTabs.Free;
  NecoEngineShutdown;
  FBlocklist.Free;
  inherited;
end;

procedure TFormEngineTest.BuildUI;
begin
  FStrip := TRectangle.Create(Self);
  FStrip.Parent := Self;
  FStrip.Align := TAlignLayout.Top;
  FStrip.Height := CTabStripHeight;
  FStrip.Fill.Color := Palette.Window;
  FStrip.Stroke.Kind := TBrushKind.None;
  FStage := TNecoStage.Create(Self);
  FStage.Parent := FStrip;
  FStage.Align := TAlignLayout.Contents;
  FStatus := NecoNewLabel(Self, Self, '', 11, Palette.TextMuted);
  FStatus.Position.Y := 1000;
  FStatus.Align := TAlignLayout.Top;
  FStatus.Height := 34;
  FStatus.Margins.Rect := TRectF.Create(8, 2, 8, 2);
  FStatus.WordWrap := True;
  FPage := TLayout.Create(Self);
  FPage.Parent := Self;
  FPage.Align := TAlignLayout.Client;
end;

procedure TFormEngineTest.Log(const AText: string);
begin
  NecoAndroidLog(Format('[%d ms] %s', [FClock.ElapsedMilliseconds, AText]));
  FStatus.Text := AText;
end;

procedure TFormEngineTest.LoadBlocklist;
var
  RS: TResourceStream;
  Z: TZDecompressionStream;
begin
  RS := TResourceStream.Create(HInstance, 'NECO_BLOCKLIST', RT_RCDATA);
  try
    Z := TZDecompressionStream.Create(RS);
    try
      FBlocklist.LoadFromStream(Z);
    finally
      Z.Free;
    end;
  finally
    RS.Free;
  end;
end;

function TFormEngineTest.DataUrl(const AHtml: string): string;
begin
  // Base64 sem quebra de linha: o URL.Encode troca espaço por '+', que a URL data: não desfaz.
  Result := 'data:text/html;charset=utf-8;base64,' +
    TBase64Encoding.Create(0).EncodeBytesToString(TEncoding.UTF8.GetBytes(AHtml));
end;

function TFormEngineTest.NewTab: TNecoTab;
begin
  Result := TNecoTab.Create(Self, FBlocklist,
    function: Boolean
    begin
      Result := True;
    end);
  Result.OnChanged := TabChanged;
  Result.OnNewWindow := TabNewWindow;
  Result.OnDownload := TabDownload;
  Result.OnKey := TabKey;
  Result.OnPageFocus := TabFocus;
  Result.OnNavigated := TabNavigated;
  Result.OnFullScreen := TabFullScreen;
  FTabs.Add(Result);
  PlaceTabs;
end;

procedure TFormEngineTest.PlaceTabs;
var
  Svc: IFMXScreenService;
  S: Single;
  R: TRectF;
  I: Integer;
begin
  S := 1;
  if TPlatformServices.Current.SupportsPlatformService(IFMXScreenService, Svc) then
    S := Svc.GetScreenScale;
  R := FPage.AbsoluteRect;
  for I := 0 to FTabs.Count - 1 do
  begin
    FTabs[I].Engine.SetBounds(TRect.Create(Round(R.Left * S), Round(R.Top * S),
      Round(R.Right * S), Round(R.Bottom * S)));
    FTabs[I].Engine.SetVisible(I = FTabs.Count - 1);
  end;
end;

procedure TFormEngineTest.FormResized(Sender: TObject);
begin
  FStage.SeatX := ClientWidth / 2;
  if FTabs.Count > 0 then
    PlaceTabs;
end;

procedure TFormEngineTest.Start;
var
  T: TNecoTab;
  U: string;
  I: Integer;
begin
  if FCmd.StartsWith('ads:') or FCmd.StartsWith('favicon:') or FCmd.StartsWith('error:') or
    FCmd.StartsWith('download:') then
  begin
    U := FCmd.Substring(FCmd.IndexOf(':') + 1);
    NewTab.Navigate(U);
  end
  else if FCmd = 'popup' then
    NewTab.Navigate(DataUrl(CPopup))
  else if FCmd = 'video' then
    NewTab.Navigate(DataUrl(CVideo))
  else if FCmd = 'dark' then
    NewTab.Navigate(DataUrl(CDark))
  else if FCmd = 'keys' then
  begin
    T := NewTab;
    T.Navigate(DataUrl(CKeys));
  end
  else if FCmd = 'close' then
    for I := 0 to High(CCloseUrls) do
      NewTab.Navigate(CCloseUrls[I]);
end;

procedure TFormEngineTest.Tick(Sender: TObject);
var
  T: TNecoTab;
begin
  Inc(FStep);
  if (FCmd = 'dark') and (FTabs.Count > 0) then
  begin
    if FStep = 3 then
    begin
      Log('SetDarkMode(True)');
      FTabs[0].Engine.SetDarkMode(True);
    end
    else if FStep = 6 then
    begin
      Log('SetDarkMode(False)');
      FTabs[0].Engine.SetDarkMode(False);
    end;
  end
  else if (FCmd = 'close') and (FLoaded >= 3) and (FTabs.Count = 3) and (FStep > 25) then
  begin
    // Fecha as duas primeiras; a terceira (visível) fica.
    for T in FTabs.ToArray do
      if T <> FTabs.Last then
        FTabs.Remove(T);
    Log('FECHOU 2 ABAS, sobra ' + IntToStr(FTabs.Count));
  end;
end;

procedure TFormEngineTest.TabChanged(Sender: TObject; AChange: TNecoTabChange);
var
  T: TNecoTab;
begin
  T := TNecoTab(Sender);
  case AChange of
    tcTitle:
      Log('titulo: ' + T.Title);
    tcLoading:
      if not T.Loading then
      begin
        Log(Format('carregou %s bloqueados=%d erro=%s', [T.Url, T.BlockedCount,
          GetEnumName(TypeInfo(TNecoNavError), Ord(T.NavError))]));
        Inc(FLoaded);
        if (FCmd = 'close') and (FLoaded = 3) then
          Log('TODAS AS ABAS CARREGARAM');
      end;
    tcError:
      Log('erro da aba: ' + GetEnumName(TypeInfo(TNecoNavError), Ord(T.NavError)) + ' ' + T.Error);
    tcFavicon:
      Log(Format('favicon: %d bytes (PNG=%s)', [Length(T.Favicon),
        BoolToStr((Length(T.Favicon) > 4) and (T.Favicon[1] = Ord('P')), True)]));
  end;
end;

procedure TFormEngineTest.TabNavigated(Sender: TObject; const AUrl: string);
begin
  Log('navegou (historico): ' + AUrl);
end;

procedure TFormEngineTest.TabNewWindow(Sender: TObject; const AUrl: string);
begin
  Log('NOVA JANELA pedida: ' + AUrl);
  NewTab.Navigate(AUrl);
  Log(Format('abas: %d', [FTabs.Count]));
end;

procedure TFormEngineTest.TabDownload(Sender: TObject; const ADownload: INecoDownload);
begin
  Log(Format('DOWNLOAD comecou: %s -> %s estado=%d', [ADownload.Url, ADownload.FilePath,
    Ord(ADownload.State)]));
  ADownload.OnChanged := DownloadChanged;
end;

procedure TFormEngineTest.DownloadChanged(Sender: TObject);
var
  D: INecoDownload;
begin
  if not Supports(Sender, INecoDownload, D) then
    Exit;
  Log(Format('download %d/%d estado=%s arquivo=%s', [D.Received, D.Total,
    GetEnumName(TypeInfo(TNecoDownloadState), Ord(D.State)), D.FilePath]));
end;

procedure TFormEngineTest.TabKey(Sender: TObject; AKey: Word; AShift: TShiftState;
  var AHandled: Boolean);
var
  S: string;
begin
  S := '';
  if ssCtrl in AShift then
    S := S + 'ctrl+';
  if ssShift in AShift then
    S := S + 'shift+';
  if ssAlt in AShift then
    S := S + 'alt+';
  Log(Format('ATALHO %s%d (%s)', [S, AKey, Char(AKey)]));
  // Ctrl+L é do navegador; o resto segue para a página.
  AHandled := (ssCtrl in AShift) and (AKey = Ord('L'));
end;

procedure TFormEngineTest.TabFocus(Sender: TObject);
begin
  Log('pagina ganhou o foco');
end;

procedure TFormEngineTest.TabFullScreen(Sender: TObject; AValue: Boolean);
var
  T: TNecoTab;
begin
  Log('TELA CHEIA: ' + BoolToStr(AValue, True));
  T := TNecoTab(Sender);
  if AValue then
  begin
    // Sai sozinho depois de 3 s, como faria o botão voltar na etapa 3.
    TThread.CreateAnonymousThread(
      procedure
      begin
        Sleep(3000);
        TThread.Queue(nil,
          procedure
          begin
            if FTabs.Contains(T) then
            begin
              Log('saindo da tela cheia pelo script');
              T.Engine.ExecuteScript('document.exitFullscreen()');
            end;
          end);
      end).Start;
  end;
end;

end.
