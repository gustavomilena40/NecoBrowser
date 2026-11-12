unit Neco.UI.MobileProbe;

{ PROVISÓRIO (fase 2, etapa 1): prova técnica do WebView do Android. Apagado no fim da etapa.
  O teste vem do intent que abre o app:  am start -S -n <pacote>/<atividade> --es cmd <teste>
    ruler      página com régua nos 4 cantos e um campo no pé (posição, escala, teclado)
    pages      50 páginas seguidas com o bloqueador do Delphi ligado
    timer      contador em JavaScript (pausar e voltar)
    tabs:N     N WebViews vivos, só o último visível (memória por aba)
    dark       página sem cor própria e com prefers-color-scheme, com o modo escuro ligado
    url:<x>    abre o endereço x
  Tudo vai para o logcat com a etiqueta NecoWeb. }

interface

uses
  System.SysUtils, System.Classes, System.Types, System.UITypes, System.Diagnostics,
  System.Generics.Collections,
  FMX.Types, FMX.Controls, FMX.Forms, FMX.Graphics, FMX.Objects, FMX.StdCtrls, FMX.Layouts,
  FMX.Platform,
  Androidapi.JNIBridge, Androidapi.JNI.JavaTypes,
  Neco.Core.Blocklist, Neco.Engine.AndroidBridge, Neco.UI.Theme, Neco.UI.Neco;

type
  TFormProbe = class;

  TProbeListener = class(TJavaLocal, JNecoWebListener)
  private
    FForm: TFormProbe;
  public
    constructor Create(AForm: TFormProbe);
    function shouldBlock(id: Integer; url: JString): Boolean; cdecl;
    procedure onEvent(id: Integer; kind: Integer; text: JString; value: Integer); cdecl;
  end;

  TFormProbe = class(TForm)
  private
    FStrip: TRectangle;
    FStage: TNecoStage;
    FStatus: TLabel;
    FPage: TLayout;
    FListener: TProbeListener;
    FViews: TList<JNecoWebView>;
    FBlocklist: TNecoBlocklist;
    FCmd: string;
    FTimer: TTimer;
    FClock: TStopwatch;
    // pages
    FUrls: TArray<string>;
    FIndex: Integer;
    FPageStartMs: Int64;
    FFinishedMs: Int64;
    FTotBlocked, FTotCalls, FPagesOk, FPagesTimeout: Integer;
    FMaxMs: Double;
    // tabs
    FTabsPending: Integer;
    FFilterThreads: Integer;
    procedure BuildUI;
    procedure FormResized(Sender: TObject);
    procedure LoadBlocklist;
    procedure Log(const AText: string);
    procedure Status(const AText: string);
    function NewView(AId: Integer): JNecoWebView;
    procedure PlaceViews;
    procedure Start;
    procedure Tick(Sender: TObject);
    procedure NextPage;
    procedure Event(AId, AKind: Integer; const AText: string; AValue: Integer);
    function AppEvent(AAppEvent: TApplicationEvent; AContext: TObject): Boolean;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    function Filter(const AUrl: string): Boolean;
  end;

var
  FormProbe: TFormProbe;

implementation

{$R NecoData.res}

uses
  System.ZLib, Androidapi.Helpers, Androidapi.JNI.App, Androidapi.JNI.GraphicsContentViewText,
  Neco.Core.Settings;

const
  CPages: array[0..49] of string = (
    'https://g1.globo.com/', 'https://www.uol.com.br/', 'https://www.terra.com.br/',
    'https://www.folha.uol.com.br/', 'https://www.estadao.com.br/', 'https://www.r7.com/',
    'https://www.metropoles.com/', 'https://www.cnnbrasil.com.br/', 'https://www.ig.com.br/',
    'https://www.tecmundo.com.br/', 'https://canaltech.com.br/', 'https://olhardigital.com.br/',
    'https://www.tudocelular.com/', 'https://www.techtudo.com.br/', 'https://www.infomoney.com.br/',
    'https://exame.com/', 'https://www.cartacapital.com.br/', 'https://veja.abril.com.br/',
    'https://www.otempo.com.br/', 'https://www.correiobraziliense.com.br/',
    'https://www.gazetadopovo.com.br/', 'https://www.em.com.br/', 'https://www.lance.com.br/',
    'https://ge.globo.com/', 'https://www.omelete.com.br/', 'https://www.minhaserie.com.br/',
    'https://www.tudogostoso.com.br/', 'https://receitas.globo.com/', 'https://www.climatempo.com.br/',
    'https://pt.wikipedia.org/wiki/Brasil', 'https://pt.wikipedia.org/wiki/Gato',
    'https://www.bbc.com/portuguese', 'https://www.bbc.com/news', 'https://edition.cnn.com/',
    'https://www.theguardian.com/international', 'https://www.reuters.com/', 'https://apnews.com/',
    'https://www.imdb.com/', 'https://www.weather.com/', 'https://www.reddit.com/',
    'https://stackoverflow.com/questions', 'https://github.com/', 'https://news.ycombinator.com/',
    'https://www.mercadolivre.com.br/', 'https://www.magazineluiza.com.br/',
    'https://www.americanas.com.br/', 'https://www.kabum.com.br/', 'https://www.zoom.com.br/',
    'https://www.buscape.com.br/', 'https://www.tabnews.com.br/');

  CRuler =
    '<!doctype html><html><head><meta name="viewport" content="width=device-width,initial-scale=1">' +
    '<style>html,body{margin:0;height:100%;font:16px sans-serif}' +
    'body{box-sizing:border-box;border:4px solid red;background:#fff}' +
    '.c{position:fixed;width:48px;height:48px;color:#fff;font-weight:bold;display:flex;' +
    'align-items:center;justify-content:center}' +
    '#tl{top:0;left:0;background:#c00}#tr{top:0;right:0;background:#090}' +
    '#bl{bottom:0;left:0;background:#00c}#br{bottom:0;right:0;background:#c0c}' +
    '#info{position:absolute;top:70px;left:16px;right:16px}' +
    '#busca{position:fixed;bottom:64px;left:16px;right:16px;font-size:18px;padding:8px}' +
    '</style></head><body><div class="c" id="tl">TL</div><div class="c" id="tr">TR</div>' +
    '<div class="c" id="bl">BL</div><div class="c" id="br">BR</div><div id="info"></div>' +
    '<input id="busca" placeholder="Campo no pé da página">' +
    '<script>function i(){document.getElementById("info").innerHTML="innerWidth "+innerWidth+' +
    '" x innerHeight "+innerHeight+"<br>devicePixelRatio "+devicePixelRatio+"<br>"+navigator.userAgent;' +
    'console.log("ruler "+innerWidth+"x"+innerHeight+" dpr "+devicePixelRatio)}' +
    'addEventListener("resize",i);i()</script></body></html>';

  CTimer =
    '<!doctype html><html><head><meta name="viewport" content="width=device-width,initial-scale=1">' +
    '</head><body style="font:24px sans-serif;padding:24px"><div id="n">0</div><script>' +
    'var n=0,t0=Date.now();setInterval(function(){n++;document.getElementById("n").textContent=' +
    'n+" ticks em "+Math.round((Date.now()-t0)/1000)+" s"},250);' +
    'function rel(){console.log("timer ticks="+n+" elapsed_ms="+(Date.now()-t0))}</script></body></html>';

  CDark =
    '<!doctype html><html><head><meta name="viewport" content="width=device-width,initial-scale=1">' +
    '<style>#q::after{content:"CLARO (prefers-color-scheme: light)"}' +
    '@media (prefers-color-scheme: dark){#q::after{content:"ESCURO (prefers-color-scheme: dark)"}}' +
    '</style></head><body style="font:20px sans-serif;padding:24px"><h1>Página sem cores</h1>' +
    '<p>Fundo e texto padrão do navegador.</p><p id="q"></p>' +
    '<script>console.log("dark matchMedia="+matchMedia("(prefers-color-scheme: dark)").matches)</script>' +
    '</body></html>';

  // Um toque liga um tom quase mudo (ganho 0,001): o sistema conta como player tocando.
  CAudio =
    '<!doctype html><html><body style="margin:0"><button id="b" style="width:100vw;height:100vh;' +
    'font-size:40px">tocar</button><script>document.getElementById("b").onclick=function(){' +
    'var c=new AudioContext(),o=c.createOscillator(),g=c.createGain();g.gain.value=0.001;' +
    'o.connect(g);g.connect(c.destination);o.start();this.textContent="tocando";' +
    'setInterval(function(){console.log("audio estado="+c.state)},2000)}</script></body></html>';

  CTabsUrls: array[0..5] of string = (
    'https://g1.globo.com/', 'https://www.uol.com.br/', 'https://pt.wikipedia.org/wiki/Brasil',
    'https://www.terra.com.br/', 'https://www.bbc.com/portuguese', 'https://www.mercadolivre.com.br/');

{ TProbeListener }

constructor TProbeListener.Create(AForm: TFormProbe);
begin
  inherited Create;
  FForm := AForm;
end;

function TProbeListener.shouldBlock(id: Integer; url: JString): Boolean;
begin
  // Thread de fundo do WebView: nada de FMX aqui, e nenhuma exceção volta ao Java.
  try
    Result := FForm.Filter(JStringToString(url));
  except
    Result := False;
  end;
end;

procedure TProbeListener.onEvent(id: Integer; kind: Integer; text: JString; value: Integer);
var
  S: string;
begin
  S := JStringToString(text);
  if TThread.CurrentThread.ThreadID = MainThreadID then
    FForm.Event(id, kind, S, value)
  else
    TThread.Queue(nil,
      procedure
      begin
        FForm.Event(id, kind, S, value);
      end);
end;

{ TFormProbe }

constructor TFormProbe.Create(AOwner: TComponent);
var
  Svc: IFMXApplicationEventService;
  I: JIntent;
begin
  inherited CreateNew(AOwner);
  IsMultiThread := True;
  FClock := TStopwatch.StartNew;
  NecoSetTheme(ntDark);
  Fill.Kind := TBrushKind.Solid;
  Fill.Color := Palette.Toolbar;
  FViews := TList<JNecoWebView>.Create;
  FBlocklist := TNecoBlocklist.Create;
  BuildUI;
  OnResize := FormResized;
  if TPlatformServices.Current.SupportsPlatformService(IFMXApplicationEventService, Svc) then
    Svc.SetApplicationEventHandler(AppEvent);
  I := TAndroidHelper.Activity.getIntent;
  if (I <> nil) and I.hasExtra(StringToJString('cmd')) then
    FCmd := JStringToString(I.getStringExtra(StringToJString('cmd')));
  if FCmd = '' then
    FCmd := 'ruler';
  Log(Format('inicio cmd=%s webview=%s delphiMainEhUiThread=%s', [FCmd,
    JStringToString(TJNecoWebView.JavaClass.providerVersion),
    BoolToStr(TJNecoWebView.JavaClass.isUiThread, True)]));
  LoadBlocklist;
  FListener := TProbeListener.Create(Self);
  FTimer := TTimer.Create(Self);
  FTimer.Interval := 250;
  FTimer.OnTimer := Tick;
  FTimer.Enabled := True;
  Start;
end;

destructor TFormProbe.Destroy;
var
  V: JNecoWebView;
begin
  if FTimer <> nil then
    FTimer.Enabled := False;
  for V in FViews do
    V.destroy;
  FViews.Free;
  FBlocklist.Free;
  inherited;
end;

procedure TFormProbe.BuildUI;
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

procedure TFormProbe.Log(const AText: string);
begin
  NecoAndroidLog(Format('[%d ms] %s', [FClock.ElapsedMilliseconds, AText]));
end;

procedure TFormProbe.Status(const AText: string);
begin
  FStatus.Text := AText;
end;

procedure TFormProbe.LoadBlocklist;
var
  RS: TResourceStream;
  Z: TZDecompressionStream;
  T: TStopwatch;
begin
  T := TStopwatch.StartNew;
  try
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
  except
    on E: Exception do
      Log('lista de bloqueio falhou: ' + E.Message);
  end;
  Log(Format('lista de bloqueio: %d hosts em %d ms', [FBlocklist.Count, T.ElapsedMilliseconds]));
end;

var
  GThreads: TThreadList<TThreadID>;

function TFormProbe.Filter(const AUrl: string): Boolean;
var
  L: TList<TThreadID>;
  Id: TThreadID;
begin
  // Quantas threads diferentes chamam o filtro (só para o relatório).
  Id := TThread.CurrentThread.ThreadID;
  L := GThreads.LockList;
  try
    if not L.Contains(Id) then
    begin
      L.Add(Id);
      AtomicIncrement(FFilterThreads);
    end;
  finally
    GThreads.UnlockList;
  end;
  Result := FBlocklist.IsUrlBlocked(AUrl);
end;

function TFormProbe.NewView(AId: Integer): JNecoWebView;
begin
  Result := TJNecoWebView.JavaClass.init(TAndroidHelper.Activity, AId, FListener);
  FViews.Add(Result);
end;

procedure TFormProbe.PlaceViews;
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
  for I := 0 to FViews.Count - 1 do
  begin
    FViews[I].setBounds(Round(R.Left * S), Round(R.Top * S), Round(R.Width * S), Round(R.Height * S));
    FViews[I].setVisible(I = FViews.Count - 1);
  end;
  Log(Format('bounds logico %.1f,%.1f %.1fx%.1f escala %.2f -> px %d,%d %dx%d', [R.Left, R.Top,
    R.Width, R.Height, S, Round(R.Left * S), Round(R.Top * S), Round(R.Width * S),
    Round(R.Height * S)]));
end;

procedure TFormProbe.FormResized(Sender: TObject);
begin
  FStage.SeatX := ClientWidth / 2;
  if FViews.Count > 0 then
    PlaceViews;
end;

procedure TFormProbe.Start;
var
  V: JNecoWebView;
  N, I: Integer;
begin
  if FCmd = 'ruler' then
  begin
    V := NewView(1);
    PlaceViews;
    V.setFilterOn(False);
    V.loadHtml(StringToJString(CRuler), StringToJString('https://neco.local/'));
    Status('Régua: os 4 cantos e a borda vermelha têm que aparecer inteiros.');
  end
  else if FCmd = 'timer' then
  begin
    V := NewView(1);
    PlaceViews;
    V.loadHtml(StringToJString(CTimer), StringToJString('https://neco.local/'));
    Status('Contador: vá para o fundo e volte.');
  end
  else if FCmd = 'audio' then
  begin
    V := NewView(1);
    PlaceViews;
    V.loadHtml(StringToJString(CAudio), StringToJString('https://neco.local/'));
    Status('Toque para tocar; depois vá para o fundo.');
  end
  else if FCmd = 'dark' then
  begin
    TJNecoWebView.JavaClass.setDarkTheme(True);
    V := NewView(1);
    PlaceViews;
    V.setDarkMode(True);
    V.loadHtml(StringToJString(CDark), StringToJString('https://neco.local/'));
    Status('Modo escuro ligado na página.');
  end
  else if FCmd = 'pages' then
  begin
    SetLength(FUrls, Length(CPages));
    for I := 0 to High(CPages) do
      FUrls[I] := CPages[I];
    NewView(1);
    PlaceViews;
    TJNecoWebView.JavaClass.takeFilterStats;
    FIndex := -1;
    NextPage;
  end
  else if FCmd.StartsWith('tabs:') then
  begin
    N := StrToIntDef(FCmd.Substring(5), 1);
    if N > Length(CTabsUrls) then
      N := Length(CTabsUrls);
    FTabsPending := N;
    for I := 0 to N - 1 do
      NewView(I + 1);
    PlaceViews;
    for I := 0 to N - 1 do
      FViews[I].loadUrl(StringToJString(CTabsUrls[I]));
    Status(Format('%d abas vivas', [N]));
  end
  else if FCmd.StartsWith('url:') then
  begin
    V := NewView(1);
    PlaceViews;
    V.loadUrl(StringToJString(FCmd.Substring(4)));
    Status(FCmd.Substring(4));
  end;
end;

procedure TFormProbe.NextPage;
begin
  Inc(FIndex);
  if FIndex > High(FUrls) then
  begin
    Log(Format('RESUMO paginas=%d ok=%d timeout=%d requisicoes=%d bloqueadas=%d ' +
      'maior_ms_filtro=%.2f threads_filtro=%d', [Length(FUrls), FPagesOk, FPagesTimeout, FTotCalls,
      FTotBlocked, FMaxMs, FFilterThreads]));
    Status(Format('Fim: %d páginas, %d ok, %d bloqueadas de %d requisições', [Length(FUrls),
      FPagesOk, FTotBlocked, FTotCalls]));
    Exit;
  end;
  FPageStartMs := FClock.ElapsedMilliseconds;
  FFinishedMs := 0;
  Status(Format('%d/%d %s', [FIndex + 1, Length(FUrls), FUrls[FIndex]]));
  FViews[0].loadUrl(StringToJString(FUrls[FIndex]));
end;

procedure TFormProbe.Tick(Sender: TObject);
var
  Now: Int64;
  P: TArray<string>;
  Ms, MaxMs: Double;
  Calls, Blocked, Errs: Integer;
begin
  if (FCmd <> 'pages') or (FIndex < 0) or (FIndex > High(FUrls)) then
    Exit;
  Now := FClock.ElapsedMilliseconds;
  // Terminou e esperou 2 s (requisições depois do onPageFinished), ou passou de 25 s.
  if ((FFinishedMs > 0) and (Now - FFinishedMs >= 2000)) or (Now - FPageStartMs > 25000) then
  begin
    P := JStringToString(TJNecoWebView.JavaClass.takeFilterStats).Split([';']);
    Calls := StrToIntDef(P[0], 0);
    Blocked := StrToIntDef(P[1], 0);
    Ms := StrToFloatDef(P[2], 0, TFormatSettings.Invariant);
    MaxMs := StrToFloatDef(P[3], 0, TFormatSettings.Invariant);
    Errs := StrToIntDef(P[4], 0);
    Inc(FTotCalls, Calls);
    Inc(FTotBlocked, Blocked);
    if MaxMs > FMaxMs then
      FMaxMs := MaxMs;
    if FFinishedMs > 0 then
      Inc(FPagesOk)
    else
    begin
      Inc(FPagesTimeout);
      FViews[0].stop;
    end;
    Log(Format('PAGE %d %s carga_ms=%d requisicoes=%d bloqueadas=%d filtro_total_ms=%.1f ' +
      'filtro_maior_ms=%.2f erros=%d', [FIndex + 1, FUrls[FIndex], Now - FPageStartMs, Calls,
      Blocked, Ms, MaxMs, Errs]));
    NextPage;
  end;
end;

procedure TFormProbe.Event(AId, AKind: Integer; const AText: string; AValue: Integer);
begin
  case AKind of
    NWV_PAGE_FINISHED:
      begin
        if (FCmd = 'pages') and (FFinishedMs = 0) and (AText <> 'about:blank') then
          FFinishedMs := FClock.ElapsedMilliseconds;
        if FTabsPending > 0 then
        begin
          Dec(FTabsPending);
          Log(Format('aba %d carregou %s', [AId, AText]));
          if FTabsPending = 0 then
            Log('TODAS AS ABAS CARREGARAM');
        end;
      end;
    NWV_ERROR:
      Log(Format('erro aba %d: %d %s', [AId, AValue, AText]));
    NWV_CONSOLE:
      // Nas 50 páginas o console dos sites enche o logcat e apaga o começo do teste.
      if FCmd <> 'pages' then
        Log(Format('console aba %d: %s', [AId, AText]));
    NWV_READY:
      Log(Format('aba %d pronta', [AId]));
    NWV_KEYBOARD:
      Log(Format('teclado aba %d: %d px', [AId, AValue]));
  end;
end;

function TFormProbe.AppEvent(AAppEvent: TApplicationEvent; AContext: TObject): Boolean;
var
  V: JNecoWebView;
begin
  Result := True;
  case AAppEvent of
    TApplicationEvent.EnteredBackground:
      begin
        Log(Format('app foi para o fundo: pausando (pagina %d; o que vier depois no teste das ' +
          'paginas nao vale)', [FIndex + 1]));
        for V in FViews do
        begin
          V.evaluate(StringToJString('typeof rel=="function"&&rel()'));
          V.pauseMedia;
          V.pause;
        end;
        TJNecoWebView.JavaClass.pauseAll;
      end;
    TApplicationEvent.BecameActive:
      begin
        Log('app voltou: retomando');
        TJNecoWebView.JavaClass.resumeAll;
        for V in FViews do
        begin
          V.resume;
          V.evaluate(StringToJString('typeof rel=="function"&&rel()'));
        end;
      end;
  end;
end;

initialization
  GThreads := TThreadList<TThreadID>.Create;

finalization
  GThreads.Free;

end.
