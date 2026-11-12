unit Neco.Engine.AndroidWebView;

{ Motor do Android: o INecoEngine sobre o WebView do sistema, pela ponte Java
  (Neco.Engine.AndroidBridge, java\...\NecoWebView.java).

  Threads: a thread principal do Delphi é a thread de interface do Android, e todos os eventos
  chegam nela, menos o filtro do bloqueador (shouldBlock), que vem das threads de rede do
  WebView. Por isso:
  - o RequestFilter roda fora da thread principal (a TNecoTab conta os bloqueios de forma
    segura entre threads);
  - depois do Close nenhum filtro desta aba está rodando: o Close espera os que estão em voo;
  - o objeto que recebe as chamadas do Java (TNecoAWListener) só é liberado no fim do app,
    porque uma chamada pode já ter passado pela checagem do Java quando a aba fecha.

  Downloads vão para o DownloadManager do sistema (pasta Downloads e notificação do Android);
  o progresso vem de consultas a cada meio segundo.

  App no fundo: os timers de JavaScript param e a mídia de todas as páginas pausa (o onPause
  do WebView não para o som). Ao voltar, nada recomeça sozinho. }

interface

{$IFDEF ANDROID}

uses
  Neco.Engine.Intf;

/// Configura os WebViews que ainda vão ser criados. ABackground: $AARRGGBB.
procedure NecoAWSetup(ABackground: Cardinal);
function NecoAWCreateEngine: INecoEngine;
/// Fecha todos os motores (fim do app).
procedure NecoAWShutdown;
/// Memória do próprio app. O processo das páginas é isolado pelo Android e não dá para
/// medir de dentro do app: Pages fica zero e Tabs vazio.
procedure NecoAWQueryMemory(const ACallback: TNecoMemoryCallback);

{$ENDIF}

implementation

{$IFDEF ANDROID}

uses
  System.SysUtils, System.Classes, System.Types, System.UITypes, System.SyncObjs,
  System.Generics.Collections, System.NetEncoding, System.Messaging, System.Net.URLClient,
  FMX.Types, FMX.Platform, FMX.KeyMapping,
  Androidapi.JNIBridge, Androidapi.JNI.JavaTypes, Androidapi.JNI.App, Androidapi.Helpers,
  Neco.Engine.AndroidBridge;

type
  TNecoAWEngine = class;

  /// Recebe as chamadas do Java. Vive até o fim do app (ver o cabeçalho).
  TNecoAWListener = class(TJavaLocal, JNecoWebListener)
  private
    FLock: TCriticalSection;
    FEngine: TNecoAWEngine;
    FFilter: TNecoRequestFilter;
    FInFlight: Integer;
  public
    constructor Create(AEngine: TNecoAWEngine);
    destructor Destroy; override;
    /// Solta o motor: depois disto nenhuma chamada chega a ele, e nenhum filtro está rodando.
    procedure Detach;
    procedure SetFilter(const AFilter: TNecoRequestFilter);
    function shouldBlock(id: Integer; url: JString): Boolean; cdecl;
    procedure onEvent(id: Integer; kind: Integer; text: JString; value: Integer); cdecl;
    function onKey(id: Integer; keyCode: Integer; meta: Integer): Boolean; cdecl;
  end;

  TNecoAWEngine = class(TNecoEngineBase, INecoEngine)
  private
    FView: JNecoWebView;
    FListener: TNecoAWListener;
    FReady: Boolean;
    FClosed: Boolean;
    FNavigating: Boolean;
    FNavError: TNecoNavError;
    FDark: Boolean;
    // Site do ícone que a aba mostra ('' = nenhum).
    FIconHost: string;
    procedure Event(AKind: Integer; const AText: string; AValue: Integer);
    function Key(AKeyCode, AMeta: Integer): Boolean;
    procedure FireReady;
    procedure Download(const AText: string; AFailed: Boolean);
  public
    constructor Create;
    destructor Destroy; override;
    // INecoEngine
    procedure Navigate(const AUrl: string);
    procedure GoBack;
    procedure GoForward;
    procedure Reload;
    procedure Stop;
    function CanGoBack: Boolean;
    function CanGoForward: Boolean;
    function IsReady: Boolean;
    function IsLoading: Boolean;
    function GetUrl: string;
    function GetTitle: string;
    procedure SetBounds(const ARect: TRect);
    procedure SetVisible(AVisible: Boolean);
    procedure Focus;
    procedure Blur;
    procedure ExecuteScript(const AScript: string);
    procedure SetDarkMode(ADark: Boolean);
    procedure SetAutofill(AForms, APasswords: Boolean);
    procedure OpenTaskManager;
    procedure Close;
    procedure SetParentWindow(AWnd: NativeUInt);
    procedure CapturePreview(AMaxWidth: Integer; const ADone: TNecoCaptureProc);
    procedure DownloadUrl(const AUrl: string);
    procedure SetRequestFilter(const AValue: TNecoRequestFilter);
    procedure PauseForBackground;
    procedure ResumeFromBackground;
  end;

  TNecoAWDownload = class(TInterfacedObject, INecoDownload)
  private
    FId: Int64;
    FUrl: string;
    FPath: string;
    FReceived: Int64;
    FTotal: Int64;
    FState: TNecoDownloadState;
    FOnChanged: TNotifyEvent;
  public
    constructor Create(AId: Int64; const AUrl, AName: string; AFailed: Boolean);
    /// Consulta o DownloadManager. True = terminou (não precisa consultar mais).
    function Poll: Boolean;
    function GetUrl: string;
    function GetFilePath: string;
    function GetReceived: Int64;
    function GetTotal: Int64;
    function GetState: TNecoDownloadState;
    function GetOnChanged: TNotifyEvent;
    procedure SetOnChanged(const AValue: TNotifyEvent);
    procedure Cancel;
  end;

  /// Consulta os downloads em andamento a cada meio segundo, na thread principal.
  TNecoAWPoller = class
  private
    FTimer: TTimer;
    FActive: TList<INecoDownload>;
    procedure Tick(Sender: TObject);
  public
    constructor Create;
    destructor Destroy; override;
    procedure Add(const ADownload: INecoDownload);
  end;

var
  GEngines: TList<TNecoAWEngine>;
  // Referência de interface: o TJavaLocal conta referências e sumiria sem ela.
  GRetired: TList<JNecoWebListener>;
  GNextId: Integer;
  GPoller: TNecoAWPoller;
  GKeys: TKeyMapping;
  GAppEventsId: TMessageSubscriptionId;
  GBackground: Boolean;

function HostOf(const AUrl: string): string;
begin
  try
    Result := TURI.Create(AUrl).Host;
  except
    Result := '';
  end;
end;

{ Erros }

function NavErrorFrom(ACode: Integer; const AText: string): TNecoNavError;
const
  // Códigos do WebViewClient (ERROR_*).
  CHostLookup = -2;
  CConnect = -6;
  CTimeout = -8;
  CFailedSslHandshake = -11;
var
  T: string;
begin
  T := AText.ToUpper;
  if T.Contains('INTERNET_DISCONNECTED') or T.Contains('NETWORK_CHANGED') or
    T.Contains('ADDRESS_UNREACHABLE') then
    Result := neOffline
  else if T.Contains('TIMED_OUT') or (ACode = CTimeout) then
    Result := neTimeout
  else if T.Contains('NAME_NOT_RESOLVED') or (ACode = CHostLookup) then
    Result := neNotFound
  else if T.Contains('CONNECTION_REFUSED') or T.Contains('CONNECTION_RESET') or (ACode = CConnect) then
    Result := neRefused
  else if (ACode = NWV_ERROR_SSL) or (ACode = CFailedSslHandshake) or T.Contains('CERT') then
    Result := neCertificate
  else if T.Contains('ABORTED') then
    Result := neCanceled
  else
    Result := neOther;
end;

{ TNecoAWListener }

constructor TNecoAWListener.Create(AEngine: TNecoAWEngine);
begin
  inherited Create;
  FLock := TCriticalSection.Create;
  FEngine := AEngine;
end;

destructor TNecoAWListener.Destroy;
begin
  FLock.Free;
  inherited;
end;

procedure TNecoAWListener.Detach;
begin
  FLock.Enter;
  try
    FEngine := nil;
    FFilter := nil;
  finally
    FLock.Leave;
  end;
  // Os filtros que já entraram terminam em microssegundos.
  while AtomicCmpExchange(FInFlight, 0, 0) <> 0 do
    TThread.Yield;
end;

procedure TNecoAWListener.SetFilter(const AFilter: TNecoRequestFilter);
begin
  FLock.Enter;
  try
    if FEngine <> nil then
      FFilter := AFilter;
  finally
    FLock.Leave;
  end;
end;

function TNecoAWListener.shouldBlock(id: Integer; url: JString): Boolean;
var
  F: TNecoRequestFilter;
begin
  // Thread de rede do WebView. Nenhuma exceção volta ao Java.
  Result := False;
  FLock.Enter;
  try
    F := FFilter;
    if not Assigned(F) then
      Exit;
    AtomicIncrement(FInFlight);
  finally
    FLock.Leave;
  end;
  try
    try
      Result := F(JStringToString(url));
    except
      Result := False;
    end;
  finally
    AtomicDecrement(FInFlight);
  end;
end;

procedure TNecoAWListener.onEvent(id: Integer; kind: Integer; text: JString; value: Integer);
begin
  if FEngine = nil then
    Exit;
  try
    FEngine.Event(kind, JStringToString(text), value);
  except
    on E: Exception do
      NecoAndroidLog('onEvent ' + IntToStr(kind) + ': ' + E.Message);
  end;
end;

function TNecoAWListener.onKey(id: Integer; keyCode: Integer; meta: Integer): Boolean;
begin
  Result := False;
  if FEngine = nil then
    Exit;
  try
    Result := FEngine.Key(keyCode, meta);
  except
    Result := False;
  end;
end;

{ TNecoAWEngine }

constructor TNecoAWEngine.Create;
var
  L: JNecoWebListener;
begin
  inherited Create;
  Inc(GNextId);
  FListener := TNecoAWListener.Create(Self);
  L := FListener;
  GRetired.Add(L);
  GEngines.Add(Self);
  // A criação do WebView roda aqui mesmo (thread de interface): o EV_READY chega antes do
  // FView ser atribuído, e o OnReady sai pela fila (FireReady).
  FView := TJNecoWebView.JavaClass.init(TAndroidHelper.Activity, GNextId, L);
end;

destructor TNecoAWEngine.Destroy;
begin
  Close;
  inherited;
end;

procedure TNecoAWEngine.FireReady;
var
  Me: INecoEngine;
begin
  // A referência mantém o motor vivo até a fila rodar.
  Me := Self;
  TThread.ForceQueue(nil,
    procedure
    begin
      if not FClosed and Assigned(FOnReady) then
        FOnReady(Self);
      Me := nil;
    end);
end;

procedure TNecoAWEngine.Event(AKind: Integer; const AText: string; AValue: Integer);
var
  Cancel: Boolean;
  Err: TNecoNavError;
  P: TArray<string>;
begin
  if FClosed then
    Exit;
  case AKind of
    NWV_READY:
      begin
        FReady := True;
        FireReady;
      end;
    NWV_PAGE_STARTED:
      begin
        // O WebView só avisa ícone novo; site sem ícone não avisa nada. Mudou de site: o
        // ícone do anterior sai (o WebView2 avisa essa troca sozinho).
        if (FIconHost <> '') and not SameText(HostOf(AText), FIconHost) then
        begin
          FIconHost := '';
          if Assigned(FOnFavicon) then
            FOnFavicon(Self, nil);
        end;
        // O Android não deixa cancelar aqui: o cancelamento vira um Stop.
        FNavigating := True;
        FNavError := neNone;
        Cancel := False;
        if Assigned(FOnNavigationStarting) then
          FOnNavigationStarting(Self, AText, Cancel);
        if Cancel and (FView <> nil) then
          FView.stop;
      end;
    NWV_PAGE_FINISHED:
      begin
        if Assigned(FOnHistoryChanged) then
          FOnHistoryChanged(Self);
        // O Android pode avisar o fim mais de uma vez por navegação: só a primeira conta.
        if FNavigating then
        begin
          FNavigating := False;
          Err := FNavError;
          if Assigned(FOnNavigationCompleted) then
            FOnNavigationCompleted(Self, Err = neNone, Err);
        end;
      end;
    NWV_TITLE:
      if Assigned(FOnTitleChanged) then
        FOnTitleChanged(Self);
    NWV_URL:
      begin
        if Assigned(FOnUrlChanged) then
          FOnUrlChanged(Self, AText);
        if Assigned(FOnHistoryChanged) then
          FOnHistoryChanged(Self);
      end;
    NWV_ERROR:
      FNavError := NavErrorFrom(AValue, AText);
    NWV_NEW_WINDOW:
      if Assigned(FOnNewWindowRequested) then
        FOnNewWindowRequested(Self, AText);
    NWV_DOWNLOAD:
      Download(AText, AValue <> 0);
    NWV_FULLSCREEN:
      if Assigned(FOnFullScreen) then
        FOnFullScreen(Self, AValue <> 0);
    NWV_FAVICON:
      if AText <> '' then
      begin
        FIconHost := HostOf(GetUrl);
        if Assigned(FOnFavicon) then
          FOnFavicon(Self, TNetEncoding.Base64.DecodeStringToBytes(AText));
      end;
    NWV_FOCUS:
      if Assigned(FOnGotFocus) then
        FOnGotFocus(Self);
    NWV_CONTEXT:
      begin
        // link \n imagem
        P := AText.Split([#10]);
        SetLength(P, 2);
        if Assigned(FOnContextMenu) and ((P[0] <> '') or (P[1] <> '')) then
          FOnContextMenu(Self, P[0], P[1]);
      end;
  end;
end;

function TNecoAWEngine.Key(AKeyCode, AMeta: Integer): Boolean;
const
  // KeyEvent.META_*
  CMetaShift = $1;
  CMetaAlt = $2;
  CMetaCtrl = $1000;
  // KeyEvent.KEYCODE_*
  CKey0 = 7;
  CKey9 = 16;
  CKeyA = 29;
  CKeyZ = 54;
var
  Vk: Word;
  Kind: TKeyKind;
  Shift: TShiftState;
begin
  Result := False;
  if FClosed or not Assigned(FOnAcceleratorKey) then
    Exit;
  if AKeyCode = NWV_KEYCODE_BACK then
    Vk := vkHardwareBack
  else if (AKeyCode >= CKeyA) and (AKeyCode <= CKeyZ) then
    Vk := Ord('A') + AKeyCode - CKeyA
  else if (AKeyCode >= CKey0) and (AKeyCode <= CKey9) then
    Vk := Ord('0') + AKeyCode - CKey0
  else
  begin
    Vk := GKeys.PlatformKeyToVirtualKey(AKeyCode, Kind);
    if Vk = 0 then
      Exit;
  end;
  Shift := [];
  if AMeta and CMetaShift <> 0 then
    Include(Shift, ssShift);
  if AMeta and CMetaAlt <> 0 then
    Include(Shift, ssAlt);
  if AMeta and CMetaCtrl <> 0 then
    Include(Shift, ssCtrl);
  FOnAcceleratorKey(Self, Vk, Shift, Result);
end;

procedure TNecoAWEngine.Download(const AText: string; AFailed: Boolean);
var
  P: TArray<string>;
  D: TNecoAWDownload;
  I: INecoDownload;
begin
  // id \n url \n nome
  P := AText.Split([#10]);
  if Length(P) < 3 then
    Exit;
  D := TNecoAWDownload.Create(StrToInt64Def(P[0], -1), P[1], P[2], AFailed);
  I := D;
  if not AFailed then
    GPoller.Add(I);
  if Assigned(FOnDownloadStarting) then
    FOnDownloadStarting(Self, I);
end;

procedure TNecoAWEngine.Navigate(const AUrl: string);
begin
  if (FView <> nil) and not FClosed then
    FView.loadUrl(StringToJString(AUrl));
end;

procedure TNecoAWEngine.GoBack;
begin
  if FView <> nil then
    FView.goBack;
end;

procedure TNecoAWEngine.GoForward;
begin
  if FView <> nil then
    FView.goForward;
end;

procedure TNecoAWEngine.Reload;
begin
  if FView <> nil then
    FView.reload;
end;

procedure TNecoAWEngine.Stop;
begin
  if FView <> nil then
    FView.stop;
end;

function TNecoAWEngine.CanGoBack: Boolean;
begin
  Result := (FView <> nil) and FView.canGoBack;
end;

function TNecoAWEngine.CanGoForward: Boolean;
begin
  Result := (FView <> nil) and FView.canGoForward;
end;

function TNecoAWEngine.IsReady: Boolean;
begin
  Result := FReady and not FClosed;
end;

function TNecoAWEngine.IsLoading: Boolean;
begin
  Result := (FView <> nil) and FView.isLoading;
end;

function TNecoAWEngine.GetUrl: string;
begin
  if FView <> nil then
    Result := JStringToString(FView.getUrl)
  else
    Result := '';
end;

function TNecoAWEngine.GetTitle: string;
begin
  if FView <> nil then
    Result := JStringToString(FView.getTitle)
  else
    Result := '';
end;

procedure TNecoAWEngine.SetBounds(const ARect: TRect);
begin
  if FView <> nil then
    FView.setBounds(ARect.Left, ARect.Top, ARect.Width, ARect.Height);
end;

procedure TNecoAWEngine.SetVisible(AVisible: Boolean);
begin
  if FView <> nil then
    FView.setVisible(AVisible);
end;

procedure TNecoAWEngine.Focus;
begin
  if FView <> nil then
    FView.focus;
end;

procedure TNecoAWEngine.Blur;
begin
  if FView <> nil then
    FView.blur;
end;

procedure TNecoAWEngine.ExecuteScript(const AScript: string);
begin
  if FView <> nil then
    FView.evaluate(StringToJString(AScript));
end;

procedure TNecoAWEngine.SetDarkMode(ADark: Boolean);
begin
  FDark := ADark;
  if FView <> nil then
    FView.setDarkMode(ADark);
end;

procedure TNecoAWEngine.SetAutofill(AForms, APasswords: Boolean);
begin
  // O preenchimento do Android é um só (formulários e senhas juntos).
  if FView <> nil then
    FView.setAutofill(AForms or APasswords);
end;

procedure TNecoAWEngine.OpenTaskManager;
begin
  // O WebView do Android não tem gerenciador de tarefas.
end;

procedure TNecoAWEngine.SetParentWindow(AWnd: NativeUInt);
begin
  // Uma tela só no Android.
end;

procedure TNecoAWEngine.CapturePreview(AMaxWidth: Integer; const ADone: TNecoCaptureProc);
var
  S: string;
  B: TBytes;
begin
  // O Java desenha na hora (esta é a thread de interface): a foto volta já aqui.
  B := nil;
  if (FView <> nil) and not FClosed then
  begin
    S := JStringToString(FView.capture(AMaxWidth));
    if S <> '' then
      B := TNetEncoding.Base64.DecodeStringToBytes(S);
  end;
  if Assigned(ADone) then
    ADone(B);
end;

procedure TNecoAWEngine.DownloadUrl(const AUrl: string);
begin
  if (FView <> nil) and not FClosed then
    FView.download(StringToJString(AUrl));
end;

procedure TNecoAWEngine.SetRequestFilter(const AValue: TNecoRequestFilter);
begin
  inherited SetRequestFilter(AValue);
  FListener.SetFilter(AValue);
end;

procedure TNecoAWEngine.PauseForBackground;
begin
  if FView = nil then
    Exit;
  FView.pauseMedia;
  FView.pause;
end;

procedure TNecoAWEngine.ResumeFromBackground;
begin
  if FView <> nil then
    FView.resume;
end;

procedure TNecoAWEngine.Close;
begin
  if FClosed then
    Exit;
  FClosed := True;
  FListener.Detach;
  ClearEvents;
  if FView <> nil then
    FView.destroy;
  FView := nil;
  if GEngines <> nil then
    GEngines.Remove(Self);
end;

{ TNecoAWDownload }

constructor TNecoAWDownload.Create(AId: Int64; const AUrl, AName: string; AFailed: Boolean);
begin
  inherited Create;
  FId := AId;
  FUrl := AUrl;
  FPath := AName;
  if AFailed then
    FState := ndsInterrupted
  else
    FState := ndsInProgress;
end;

function TNecoAWDownload.Poll: Boolean;
const
  // DownloadManager.STATUS_*
  CSuccessful = 8;
  CFailed = 16;
var
  P: TArray<string>;
  St: Integer;
  Got, Tot: Int64;
  Local: string;
  Old: TNecoDownloadState;
  Changed: Boolean;
  U: TURI;
begin
  if FState <> ndsInProgress then
    Exit(True);
  // status;recebidos;total;endereço local (o endereço pode ter ';').
  P := JStringToString(TJNecoWebView.JavaClass.queryDownload(FId)).Split([';'], 4);
  if Length(P) < 3 then
    Exit(False);
  St := StrToIntDef(P[0], 0);
  Got := StrToInt64Def(P[1], 0);
  Tot := StrToInt64Def(P[2], 0);
  if Length(P) > 3 then
    Local := P[3]
  else
    Local := '';
  Old := FState;
  if St = CSuccessful then
    FState := ndsCompleted
  else if (St = CFailed) or (St = 0) then
    FState := ndsInterrupted;
  if Local.StartsWith('file://', True) then
  begin
    U := TURI.Create(Local);
    Local := TNetEncoding.URL.Decode(U.Path);
  end;
  Changed := (Got <> FReceived) or (Tot <> FTotal) or (FState <> Old) or
    ((Local <> '') and (Local <> FPath));
  FReceived := Got;
  FTotal := Tot;
  if Local <> '' then
    FPath := Local;
  if Changed and Assigned(FOnChanged) then
    FOnChanged(Self);
  Result := FState <> ndsInProgress;
end;

function TNecoAWDownload.GetUrl: string;
begin
  Result := FUrl;
end;

function TNecoAWDownload.GetFilePath: string;
begin
  Result := FPath;
end;

function TNecoAWDownload.GetReceived: Int64;
begin
  Result := FReceived;
end;

function TNecoAWDownload.GetTotal: Int64;
begin
  Result := FTotal;
end;

function TNecoAWDownload.GetState: TNecoDownloadState;
begin
  Result := FState;
end;

function TNecoAWDownload.GetOnChanged: TNotifyEvent;
begin
  Result := FOnChanged;
end;

procedure TNecoAWDownload.SetOnChanged(const AValue: TNotifyEvent);
begin
  FOnChanged := AValue;
end;

procedure TNecoAWDownload.Cancel;
begin
  if FState <> ndsInProgress then
    Exit;
  if FId >= 0 then
    TJNecoWebView.JavaClass.cancelDownload(FId);
  FState := ndsInterrupted;
  if Assigned(FOnChanged) then
    FOnChanged(Self);
end;

{ TNecoAWPoller }

constructor TNecoAWPoller.Create;
begin
  inherited Create;
  FActive := TList<INecoDownload>.Create;
  FTimer := TTimer.Create(nil);
  FTimer.Interval := 500;
  FTimer.Enabled := False;
  FTimer.OnTimer := Tick;
end;

destructor TNecoAWPoller.Destroy;
begin
  FTimer.Free;
  FActive.Free;
  inherited;
end;

procedure TNecoAWPoller.Add(const ADownload: INecoDownload);
begin
  FActive.Add(ADownload);
  FTimer.Enabled := True;
end;

procedure TNecoAWPoller.Tick(Sender: TObject);
var
  I: Integer;
begin
  for I := FActive.Count - 1 downto 0 do
    if (FActive[I] as TNecoAWDownload).Poll then
      FActive.Delete(I);
  FTimer.Enabled := FActive.Count > 0;
end;

{ App no fundo }

procedure AppEvent(const Sender: TObject; const M: TMessage);
var
  E: TNecoAWEngine;
begin
  case TApplicationEventMessage(M).Value.Event of
    TApplicationEvent.EnteredBackground:
      if not GBackground then
      begin
        GBackground := True;
        for E in GEngines do
          E.PauseForBackground;
        TJNecoWebView.JavaClass.pauseAll;
      end;
    TApplicationEvent.BecameActive:
      if GBackground then
      begin
        GBackground := False;
        TJNecoWebView.JavaClass.resumeAll;
        for E in GEngines do
          E.ResumeFromBackground;
      end;
  end;
end;

{ API da unit }

procedure NecoAWSetup(ABackground: Cardinal);
begin
  TJNecoWebView.JavaClass.setBackground(Integer(ABackground));
end;

function NecoAWCreateEngine: INecoEngine;
begin
  Result := TNecoAWEngine.Create;
end;

procedure NecoAWShutdown;
begin
  while GEngines.Count > 0 do
    GEngines[GEngines.Count - 1].Close;
end;

procedure NecoAWQueryMemory(const ACallback: TNecoMemoryCallback);
var
  R: TNecoMemoryReport;
begin
  R := Default(TNecoMemoryReport);
  R.App := UInt64(TJNecoWebView.JavaClass.appPss);
  R.Processes := 1;
  TThread.ForceQueue(nil,
    procedure
    begin
      ACallback(R);
    end);
end;

initialization
  GEngines := TList<TNecoAWEngine>.Create;
  GRetired := TList<JNecoWebListener>.Create;
  GPoller := TNecoAWPoller.Create;
  GKeys := TKeyMapping.Create;
  GAppEventsId := TMessageManager.DefaultManager.SubscribeToMessage(TApplicationEventMessage, AppEvent);

finalization
  TMessageManager.DefaultManager.Unsubscribe(TApplicationEventMessage, GAppEventsId);
  GKeys.Free;
  GPoller.Free;
  // Os listeners ficam com o Java até o processo acabar (ver o cabeçalho).
  GRetired.Free;
  GEngines.Free;
{$ENDIF}

end.
