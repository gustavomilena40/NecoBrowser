unit Neco.UI.MobileMain;

{ Tela do NecoBrowser no celular (fase 2). Montada em código, como a do Windows
  (Neco.UI.Main), com as mesmas peças: TNecoTab, painéis, tema, a Neco e o TNecoApp.

  Disposição: endereço em cima (cadeado, campo, estrela e recarregar), a página no meio e,
  embaixo, voltar, avançar, a Neco, o botão de abas (com a contagem) e o menu.

  Espaço aéreo: a página é um View nativo do Android por cima do FMX, e nada do FMX
  desenha sobre ela. Por isso tudo o que cobre a página a esconde primeiro (UpdatePage):
  - sugestões da barra: tomam a área da página enquanto se digita;
  - menu e menu do toque longo: folhas que sobem de baixo; no lugar da página fica a foto
    dela (CapturePreview), escurecida;
  - grade de abas e painéis: tela inteira.

  Botão voltar do Android: fecha o que estiver aberto; senão volta na página; senão manda o
  app para o fundo, como o Chrome (HandleBack). Ele chega pelo form (KeyUp) ou, com a página
  em foco, pelo motor (OnKey da aba). }

interface

uses
  System.SysUtils, System.Types, System.UITypes, System.Classes, System.Generics.Collections,
  FMX.Types, FMX.Controls, FMX.Forms, FMX.Graphics, FMX.Objects, FMX.Layouts, FMX.StdCtrls,
  FMX.Edit,
  Neco.Core.Settings, Neco.Core.Blocklist, Neco.Core.Bookmarks, Neco.Core.History,
  Neco.Engine.Intf, Neco.UI.Theme, Neco.UI.Tab, Neco.Mascot.Acts, Neco.Mascot.Character,
  Neco.Mascot.Stage, Neco.UI.SidePanel,
  Neco.UI.Downloads, Neco.UI.Bookmarks, Neco.UI.Settings, Neco.UI.ErrorView, Neco.UI.History,
  Neco.UI.Shortcuts, Neco.UI.App;

type
  /// O que está por cima da página.
  TNecoOverlay = (noNone, noSuggest, noMenu, noContext, noTabs, noPanel);

  TFormMobile = class(TForm, INecoWindow)
  private
    // Emprestados do app (Neco.UI.App): quem cria, grava e libera é o NecoApp.
    FSettings: TNecoSettings;
    FBlocklist: TNecoBlocklist;
    FBookmarks: TNecoBookmarks;
    FHistory: TNecoHistory;
    FTabs: TObjectList<TNecoTab>;
    FActive: TNecoTab;
    FStarted: Boolean;
    FShuttingDown: Boolean;
    FOverlay: TNecoOverlay;
    // A página ativa está na tela (então dá para tirar a foto dela).
    FPageShown: Boolean;
    FFullVideo: Boolean;
    FScreenScale: Single;

    // barra de cima
    FTopBar: TRectangle;
    FAddressBox: TRectangle;
    FAddressIcon: TPath;
    FAddress: TEdit;
    FBtnStar: TNecoIconButton;
    FBtnReload: TNecoIconButton;
    FProgressTrack: TLayout;
    FProgress: TRectangle;
    FProgressTimer: TTimer;

    // página
    FBody: TLayout;
    FPageArea: TLayout;
    FSnapshot: TRectangle; // desenha a foto da página ativa (FActive.Preview)
    FErrorView: TNecoErrorView;
    FSuggestList: TVertScrollBox;
    FSuggestItems: TArray<TNecoSuggestion>;
    FSuggestFilling: Boolean;

    // barra de baixo
    FBottomBar: TRectangle;
    FBtnBack, FBtnForward, FBtnTabs, FBtnMenu: TNecoIconButton;
    FTabsBox: TRectangle;
    FTabsCount: TLabel;
    FShieldBadge: TRectangle;
    FShieldBadgeText: TLabel;
    FStage: TNecoStage;

    // folha de baixo (menu e menu do toque longo) sobre a foto escurecida
    FDim: TRectangle;
    FSheet: TRectangle;
    FSheetList: TVertScrollBox;
    FSheetY: Single; // altura das linhas já postas na folha
    FContextLink, FContextImage: string;

    // grade de abas
    FGrid: TRectangle;
    FGridTitle: TLabel;
    FBtnGridNew, FBtnGridClose: TNecoIconButton;
    FGridScroll: TVertScrollBox;
    FGridCards: TList<TRectangle>;
    FDragCard: TRectangle;
    FDragDown: Boolean;
    FDragging: Boolean;
    FDragStart: TPointF;
    FDragBaseX: Single;

    // painéis em tela cheia
    FPanelHost: TRectangle;
    FPanel: TNecoSidePanel;
    FPanelDownloads: TNecoDownloadsPanel;
    FPanelBookmarks: TNecoBookmarksPanel;
    FPanelSettings: TNecoSettingsPanel;
    FPanelHistory: TNecoHistoryPanel;
    FPanelShortcuts: TNecoShortcutsPanel;

    procedure BuildUI;
    procedure BuildTopBar;
    procedure BuildBottomBar;
    procedure BuildGrid;
    procedure BuildPanels;
    procedure ApplyTheme;
    procedure StartApp;
    procedure FormShown(Sender: TObject);
    procedure FormResized(Sender: TObject);
    procedure FormClosing(Sender: TObject; var Action: TCloseAction);
    procedure AppException(Sender: TObject; E: Exception);
    procedure LayoutBottomBar;
    procedure LayoutEngine;
    function ScreenScale: Single;

    // abas
    function NewTab(const AUrl: string; AActivate: Boolean = True; AIndex: Integer = -1;
      ALazy: Boolean = False): TNecoTab;
    procedure ActivateTab(ATab: TNecoTab);
    procedure CloseTab(ATab: TNecoTab);
    procedure SwitchTab(ADelta: Integer);
    procedure RestoreSession;
    procedure TabChanged(Sender: TObject; AChange: TNecoTabChange);
    procedure TabNewWindow(Sender: TObject; const AUrl: string);
    procedure TabDownload(Sender: TObject; const ADownload: INecoDownload);
    procedure TabKey(Sender: TObject; AKey: Word; AShift: TShiftState; var AHandled: Boolean);
    procedure TabPageFocus(Sender: TObject);
    procedure TabNavigated(Sender: TObject; const AUrl: string);
    procedure TabFullScreen(Sender: TObject; AValue: Boolean);
    procedure TabContextMenu(Sender: TObject; const ALinkUrl, AImageUrl: string);
    procedure StoreFavicon(ATab: TNecoTab);

    // a página e o que fica por cima dela
    /// Tira a foto da página ativa (só se ela está na tela).
    procedure CaptureActive;
    /// Mostra a página ativa, a página de erro ou a foto, conforme FOverlay.
    procedure UpdatePage;
    procedure SetOverlay(AOverlay: TNecoOverlay);
    procedure SnapshotPaint(Sender: TObject; Canvas: TCanvas; const ARect: TRectF);

    // estado da tela
    procedure UpdateNavButtons;
    procedure UpdateAddress;
    procedure UpdateProgress;
    procedure UpdateStar;
    procedure UpdateShield;
    procedure UpdateTabsCount;
    procedure ProgressTick(Sender: TObject);

    // barra de endereço e sugestões
    procedure AddressStyled(Sender: TObject);
    procedure AddressEnter(Sender: TObject);
    procedure AddressExit(Sender: TObject);
    procedure AddressTyping(Sender: TObject);
    procedure AddressKeyDown(Sender: TObject; var Key: Word; var KeyChar: WideChar; Shift: TShiftState);
    procedure FocusAddress;
    procedure LeaveAddress;
    procedure GoAddress;
    procedure ShowSuggestions;
    procedure SuggestRowClick(Sender: TObject);

    // botões
    procedure BackClick(Sender: TObject);
    procedure ForwardClick(Sender: TObject);
    procedure ReloadClick(Sender: TObject);
    procedure StarClick(Sender: TObject);
    procedure TabsClick(Sender: TObject);
    procedure MenuClick(Sender: TObject);
    procedure BottomBarTap(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Single);
    procedure ErrorRetry(Sender: TObject);

    // folha de baixo
    function SheetBounds: TRectF;
    procedure OpenSheet;
    procedure CloseSheet;
    procedure ClearSheet;
    procedure AddSheetTitle(const AText: string);
    procedure AddSheetRow(ATag: Integer; const AIcon, AText, ARight: string; AIconColor: TAlphaColor);
    procedure SheetRowClick(Sender: TObject);
    procedure DimClick(Sender: TObject);
    procedure ShowMenu;
    procedure ShowContextMenu(const ALinkUrl, AImageUrl: string);
    procedure DoSheetAction(AAction: Integer);

    // grade de abas
    procedure ShowTabs;
    procedure HideTabs;
    procedure RebuildGrid;
    procedure LayoutGrid;
    procedure RefreshCard(ATab: TNecoTab);
    function CardOf(ATab: TNecoTab): TRectangle;
    procedure CardPaint(Sender: TObject; Canvas: TCanvas; const ARect: TRectF);
    procedure CardMouseDown(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Single);
    procedure CardMouseMove(Sender: TObject; Shift: TShiftState; X, Y: Single);
    procedure CardMouseUp(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Single);
    procedure CardCloseClick(Sender: TObject);
    procedure GridNewClick(Sender: TObject);
    procedure GridCloseClick(Sender: TObject);

    // painéis
    procedure ShowPanel(APanel: TNecoSidePanel);
    procedure PanelCloseRequest(Sender: TObject);
    procedure DownloadFinished(Sender: TObject; ASuccess: Boolean);
    procedure BookmarkOpen(Sender: TObject; const AUrl: string; ANewTab: Boolean);
    procedure BookmarkDelete(Sender: TObject; const AUrl: string);
    procedure BookmarkRename(Sender: TObject; const AUrl, ATitle: string);
    procedure HistoryClear(Sender: TObject);
    procedure SettingsChanged(Sender: TObject; AChange: TNecoSettingsChange);
    procedure ToggleBookmark;

    // voltar e teclado físico
    procedure HandleBack;
    /// Atalho do teclado físico. Executa depois (pode vir de dentro do motor).
    function HandleShortcut(AKey: Word; AShift: TShiftState): Boolean;

    // INecoWindow: avisos do app
    procedure AppSettingsChanged(AChange: TNecoSettingsChange);
    procedure AppBookmarksChanged;
    procedure AppFaviconsChanged;
    procedure AppHistoryChanged;
    procedure AppUpdateChanged(ANew: Boolean);
    procedure AppMemoryReport(const AReport: TNecoMemoryReport);
    function AppIsMinimized: Boolean;
    function AppSessionWindow(out AWin: TNecoSessionWindow): Boolean;
    procedure AppClose;
    procedure AppOpenUrl(const AUrl: string);
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    procedure KeyDown(var Key: Word; var KeyChar: WideChar; Shift: TShiftState); override;
    procedure KeyUp(var Key: Word; var KeyChar: WideChar; Shift: TShiftState); override;
  end;

var
  FormMobile: TFormMobile;

implementation

uses
  System.Math, System.Rtti, FMX.Platform, FMX.Ani,
  Neco.Core.Url, Neco.Core.Trace, Neco.Core.Favicons, Neco.Engine.Factory
  {$IFDEF ANDROID}, Neco.Engine.AndroidBridge{$ENDIF};

const
  CTopBarHeight = 56;
  CBottomBarHeight = 56;
  CTouchButton = 44;    // alvo de toque mínimo
  CTouchIcon = 22;
  CSheetRowHeight = 52;
  CSheetMaxWidth = 560;
  CSuggestRowHeight = 56;
  CSuggestMax = 10;
  CCardMinWidth = 160;
  CCardGap = 12;
  CCardHeader = 36;
  // Largura da foto da página em pixels: boa para a grade e para o fundo dos menus.
  CPreviewWidth = 600;
  // Arrastar o cartão para o lado mais do que isto (fração da largura) fecha a aba.
  CSwipeClose = 0.4;

  // Linhas da folha de baixo (Tag).
  CActNewTab = 1;
  CActBlocker = 2;
  CActBookmarks = 3;
  CActHistory = 4;
  CActDownloads = 5;
  CActTheme = 6;
  CActSettings = 7;
  CActShortcuts = 8;
  CActOpenLink = 20;
  CActCopyLink = 21;
  CActSaveImage = 22;
  CActOpenImage = 23;

{ TFormMobile }

constructor TFormMobile.Create(AOwner: TComponent);
begin
  // A tela não tem .fmx: tudo é montado em BuildUI.
  inherited CreateNew(AOwner);
  NecoTrace('form do celular criando');
  Application.OnException := AppException;
  Caption := 'NecoBrowser';
  FTabs := TObjectList<TNecoTab>.Create(False);
  FGridCards := TList<TRectangle>.Create;
  OnShow := FormShown;
  OnResize := FormResized;
  OnClose := FormClosing;
  // Só as barras e as camadas: o app (dados, lista de bloqueio, motor), os painéis e o
  // tema entram no primeiro OnShow (StartApp), com o form já na tela.
  Fill.Kind := TBrushKind.Solid;
  Fill.Color := Palette.Toolbar;
  try
    BuildUI;
  except
    // No Android o form nasce dentro do laço do Android e a falha só fecha o processo:
    // a causa fica no logcat.
    on E: Exception do
    begin
      NecoTrace('falha ao montar a tela: ' + E.ClassName + ': ' + E.Message);
      raise;
    end;
  end;
end;

destructor TFormMobile.Destroy;
var
  T: TNecoTab;
begin
  // Normalmente o FormClosing já fechou tudo; sobra o caso de o app terminar sem ele.
  if FTabs <> nil then
  begin
    for T in FTabs do
      T.Free;
    FreeAndNil(FTabs);
  end;
  FreeAndNil(FGridCards);
  inherited;
end;

procedure TFormMobile.AppException(Sender: TObject; E: Exception);
begin
  // Sem janela de erro no celular: a exceção vai para o logcat e o app segue.
  NecoTrace('excecao: ' + E.ClassName + ': ' + E.Message);
end;

function TFormMobile.ScreenScale: Single;
var
  S: IFMXScreenService;
begin
  if FScreenScale = 0 then
  begin
    FScreenScale := 1;
    if TPlatformServices.Current.SupportsPlatformService(IFMXScreenService, S) then
      FScreenScale := S.GetScreenScale;
  end;
  Result := FScreenScale;
end;

procedure TFormMobile.StartApp;
begin
  // O app nasce com o form na tela: no Android o Application.Run do .dpr volta na hora
  // (o laço é o do próprio Android), então nada do app pode depender da ordem do .dpr.
  if NecoApp = nil then
    NecoApp := TNecoApp.Create;
  FSettings := NecoApp.Settings;
  FBlocklist := NecoApp.Blocklist;
  FBookmarks := NecoApp.Bookmarks;
  FHistory := NecoApp.History;
  BuildPanels;
  ApplyTheme;
  NecoApp.RegisterWindow(Self);
  NecoApp.WindowActivated(Self);
end;

procedure TFormMobile.FormShown(Sender: TObject);
begin
  if FStarted then
    Exit;
  FStarted := True;
  NecoTrace('form do celular visivel');
  try
    StartApp;
  except
    on E: Exception do
    begin
      NecoTrace('falha ao iniciar o app: ' + E.ClassName + ': ' + E.Message);
      raise;
    end;
  end;
  // Os WebViews entram no layout do form, que só existe com o form na tela: depois.
  TThread.ForceQueue(nil,
    procedure
    begin
      if FShuttingDown then
        Exit;
      RestoreSession;
      if FTabs.Count = 0 then
        NewTab(FSettings.HomeUrl);
    end);
end;

procedure TFormMobile.RestoreSession;
var
  Ws: TArray<TNecoSessionWindow>;
  W: TNecoSessionWindow;
  I: Integer;
begin
  if not FSettings.RestoreSession or not FSettings.LoadSessionWindows(Ws) then
    Exit;
  // No celular é uma janela só: as abas de todas as janelas gravadas vêm para ela.
  for W in Ws do
    for I := 0 to High(W.Urls) do
      NewTab(W.Urls[I], False, -1, True);
  if FTabs.Count > 0 then
    ActivateTab(FTabs[EnsureRange(Ws[0].Active, 0, FTabs.Count - 1)]);
  NecoTrace(Format('sessao restaurada: %d abas', [FTabs.Count]));
end;

procedure TFormMobile.FormClosing(Sender: TObject; var Action: TCloseAction);
var
  T: TNecoTab;
begin
  if FShuttingDown then
    Exit;
  FShuttingDown := True;
  FStage.Stop;
  FProgressTimer.Enabled := False;
  // Fechou antes de aparecer: o app nem chegou a nascer.
  if FSettings = nil then
    Exit;
  if NecoApp.IsLastWindow(Self) then
    NecoApp.BeginShutdown;
  FPanelDownloads.Shutdown;
  for T in FTabs do
    T.Close;
  FActive := nil;
  for T in FTabs do
    T.Free;
  FTabs.Clear;
  NecoApp.UnregisterWindow(Self);
  FSettings := nil;
  FBlocklist := nil;
  FBookmarks := nil;
  FHistory := nil;
end;

{ Montagem da tela }

procedure TFormMobile.BuildUI;
begin
  BuildTopBar;
  BuildBottomBar;

  FBody := TLayout.Create(Self);
  FBody.Parent := Self;
  FBody.Align := TAlignLayout.Client;

  FPageArea := TLayout.Create(Self);
  FPageArea.Parent := FBody;
  FPageArea.Align := TAlignLayout.Client;
  // Nada da página de erro (ou da foto) passa por cima das barras.
  FPageArea.ClipChildren := True;

  // Foto da página: fica no lugar dela enquanto um menu está aberto.
  FSnapshot := TRectangle.Create(Self);
  FSnapshot.Parent := FPageArea;
  FSnapshot.Align := TAlignLayout.Contents;
  FSnapshot.Stroke.Kind := TBrushKind.None;
  FSnapshot.HitTest := False;
  FSnapshot.OnPaint := SnapshotPaint;
  FSnapshot.Visible := False;

  FErrorView := TNecoErrorView.Create(Self);
  FErrorView.Parent := FPageArea;
  FErrorView.Align := TAlignLayout.Contents;
  FErrorView.Visible := False;
  FErrorView.OnRetry := ErrorRetry;

  // Sugestões: a área inteira da página enquanto se digita (como no Chrome do celular).
  FSuggestList := TVertScrollBox.Create(Self);
  FSuggestList.Parent := FBody;
  FSuggestList.Align := TAlignLayout.Contents;
  FSuggestList.Visible := False;
  FSuggestList.ShowScrollBars := False;

  // Fundo escurecido e a folha que sobe de baixo (por cima de tudo, menos da grade e painéis).
  FDim := TRectangle.Create(Self);
  FDim.Parent := Self;
  FDim.Align := TAlignLayout.Contents;
  FDim.Stroke.Kind := TBrushKind.None;
  FDim.Fill.Color := $73000000;
  FDim.Visible := False;
  FDim.OnClick := DimClick;

  FSheet := TRectangle.Create(Self);
  FSheet.Parent := Self;
  FSheet.Stroke.Kind := TBrushKind.None;
  FSheet.XRadius := 16;
  FSheet.YRadius := 16;
  FSheet.Corners := [TCorner.TopLeft, TCorner.TopRight];
  FSheet.Visible := False;
  FSheet.HitTest := True; // toque na folha (fora das linhas) não fecha
  // As linhas ficam numa lista rolável: com o celular deitado a folha não cabe inteira.
  FSheetList := TVertScrollBox.Create(Self);
  FSheetList.Parent := FSheet;
  FSheetList.Align := TAlignLayout.Client;
  FSheetList.Margins.Rect := TRectF.Create(8, 12, 8, 12);
  FSheetList.ShowScrollBars := False;

  BuildGrid;
  // Os painéis precisam dos dados do app: nascem em StartApp.
end;

procedure TFormMobile.BuildTopBar;
begin
  FTopBar := TRectangle.Create(Self);
  FTopBar.Parent := Self;
  FTopBar.Align := TAlignLayout.Top;
  FTopBar.Height := CTopBarHeight;
  FTopBar.Stroke.Kind := TBrushKind.None;

  FProgressTrack := TLayout.Create(Self);
  FProgressTrack.Parent := FTopBar;
  FProgressTrack.Align := TAlignLayout.Bottom;
  FProgressTrack.Height := 2;
  FProgress := TRectangle.Create(Self);
  FProgress.Parent := FProgressTrack;
  FProgress.Align := TAlignLayout.Left;
  FProgress.Stroke.Kind := TBrushKind.None;
  FProgress.HitTest := False;
  FProgress.Width := 0;
  FProgress.Visible := False;
  FProgressTimer := TTimer.Create(Self);
  FProgressTimer.Enabled := False;
  FProgressTimer.Interval := 120;
  FProgressTimer.OnTimer := ProgressTick;

  FBtnReload := NecoNewButton(Self, FTopBar, ICO_RECARREGAR, '', ReloadClick);
  FBtnReload.Align := TAlignLayout.Right;
  FBtnReload.Width := CTouchButton;
  FBtnReload.IconSize := CTouchIcon;
  FBtnReload.Margins.Rect := TRectF.Create(0, 4, 6, 4);
  FBtnReload.XRadius := CTouchButton / 2;
  FBtnReload.YRadius := CTouchButton / 2;

  FAddressBox := TRectangle.Create(Self);
  FAddressBox.Parent := FTopBar;
  FAddressBox.Align := TAlignLayout.Client;
  FAddressBox.Margins.Rect := TRectF.Create(10, 8, 4, 8);
  FAddressBox.XRadius := 20;
  FAddressBox.YRadius := 20;
  FAddressBox.Stroke.Thickness := 1;
  FAddressBox.HitTest := False;

  FAddressIcon := TPath.Create(Self);
  FAddressIcon.Parent := FAddressBox;
  FAddressIcon.Align := TAlignLayout.Left;
  FAddressIcon.Width := 16;
  FAddressIcon.Margins.Rect := TRectF.Create(14, 12, 8, 12);
  FAddressIcon.WrapMode := TPathWrapMode.Fit;
  FAddressIcon.Stroke.Thickness := 1.8;
  FAddressIcon.Stroke.Cap := TStrokeCap.Round;
  FAddressIcon.Stroke.Join := TStrokeJoin.Round;
  FAddressIcon.Fill.Kind := TBrushKind.None;
  FAddressIcon.HitTest := False;
  FAddressIcon.Data.Data := ICO_GLOBO;

  FBtnStar := NecoNewButton(Self, FAddressBox, ICO_ESTRELA, '', StarClick);
  FBtnStar.Align := TAlignLayout.Right;
  FBtnStar.Width := 36;
  FBtnStar.XRadius := 18;
  FBtnStar.YRadius := 18;
  FBtnStar.IconSize := 18;
  FBtnStar.Margins.Rect := TRectF.Create(0, 2, 2, 2);

  FAddress := TEdit.Create(Self);
  FAddress.Parent := FAddressBox;
  FAddress.Align := TAlignLayout.Client;
  FAddress.Margins.Right := 4;
  FAddress.StyleLookup := 'transparentedit';
  FAddress.StyledSettings := [];
  FAddress.TextSettings.Font.Size := 15;
  FAddress.TextPrompt := 'Pesquise ou digite um endereço';
  FAddress.KeyboardType := TVirtualKeyboardType.URL;
  FAddress.ReturnKeyType := TReturnKeyType.Go;
  FAddress.KillFocusByReturn := False;
  FAddress.OnKeyDown := AddressKeyDown;
  FAddress.OnEnter := AddressEnter;
  FAddress.OnExit := AddressExit;
  FAddress.OnChangeTracking := AddressTyping;
  FAddress.OnApplyStyleLookup := AddressStyled;
end;

procedure TFormMobile.AddressStyled(Sender: TObject);
var
  O: TFmxObject;
  N: string;
begin
  // O estilo de campo do Android desenha um traço embaixo do texto: a caixa arredondada
  // da barra já faz esse papel.
  for N in ['background', 'focused', 'focus', 'underline'] do
  begin
    O := FAddress.FindStyleResource(N);
    if O is TControl then
      TControl(O).Opacity := 0;
  end;
end;

procedure TFormMobile.BuildBottomBar;
begin
  FBottomBar := TRectangle.Create(Self);
  FBottomBar.Parent := Self;
  FBottomBar.Align := TAlignLayout.Bottom;
  FBottomBar.Height := CBottomBarHeight;
  FBottomBar.Stroke.Kind := TBrushKind.None;
  FBottomBar.HitTest := True;
  FBottomBar.OnMouseDown := BottomBarTap;

  // A Neco fica no meio (o vão entre avançar e abas). Não recebe toque: a barra confere.
  FStage := TNecoStage.Create(Self);
  FStage.Parent := FBottomBar;
  FStage.Align := TAlignLayout.Contents;
  FStage.Margins.Bottom := 4;

  FBtnBack := NecoNewButton(Self, FBottomBar, ICO_VOLTAR, '', BackClick);
  FBtnForward := NecoNewButton(Self, FBottomBar, ICO_SETA, '', ForwardClick);
  FBtnTabs := NecoNewButton(Self, FBottomBar, '', '', TabsClick);
  FBtnMenu := NecoNewButton(Self, FBottomBar, ICO_MENU, '', MenuClick);
  FBtnMenu.Icon.Stroke.Thickness := 3;

  // Botão de abas: quadrado arredondado com a contagem dentro, como no Chrome.
  FTabsBox := TRectangle.Create(Self);
  FTabsBox.Parent := FBtnTabs;
  FTabsBox.Align := TAlignLayout.Center;
  FTabsBox.Width := 22;
  FTabsBox.Height := 22;
  FTabsBox.XRadius := 5;
  FTabsBox.YRadius := 5;
  FTabsBox.Stroke.Thickness := 2;
  FTabsBox.Fill.Kind := TBrushKind.None;
  FTabsBox.HitTest := False;
  FTabsCount := NecoNewLabel(Self, FTabsBox, '1', 11);
  FTabsCount.Align := TAlignLayout.Client;
  FTabsCount.TextSettings.HorzAlign := TTextAlign.Center;
  FTabsCount.TextSettings.Font.Style := [TFontStyle.fsBold];
  FTabsCount.TextSettings.Trimming := TTextTrimming.None;

  // Selo com o número de bloqueados, no canto do menu (como no Windows).
  FShieldBadge := TRectangle.Create(Self);
  FShieldBadge.Parent := FBtnMenu;
  FShieldBadge.HitTest := False;
  FShieldBadge.Stroke.Kind := TBrushKind.None;
  FShieldBadge.XRadius := 7;
  FShieldBadge.YRadius := 7;
  FShieldBadge.Visible := False;
  FShieldBadgeText := NecoNewLabel(Self, FShieldBadge, '', 9.5);
  FShieldBadgeText.Align := TAlignLayout.Client;
  FShieldBadgeText.TextSettings.HorzAlign := TTextAlign.Center;
  FShieldBadgeText.TextSettings.Font.Style := [TFontStyle.fsBold];
  FShieldBadgeText.TextSettings.Trimming := TTextTrimming.None;

  for var B in [FBtnBack, FBtnForward, FBtnTabs, FBtnMenu] do
  begin
    B.Width := CTouchButton;
    B.Height := CTouchButton;
    B.XRadius := CTouchButton / 2;
    B.YRadius := CTouchButton / 2;
    B.IconSize := CTouchIcon;
  end;
end;

procedure TFormMobile.LayoutBottomBar;
var
  Slot: Single;
  Y: Single;

  procedure Put(AButton: TControl; AIndex: Integer);
  begin
    AButton.SetBounds(Slot * AIndex + (Slot - CTouchButton) / 2, Y, CTouchButton, CTouchButton);
  end;

begin
  // Cinco vagas iguais: voltar, avançar, (a Neco), abas e menu.
  Slot := FBottomBar.Width / 5;
  Y := (FBottomBar.Height - CTouchButton) / 2;
  Put(FBtnBack, 0);
  Put(FBtnForward, 1);
  Put(FBtnTabs, 3);
  Put(FBtnMenu, 4);
  FStage.SeatX := FBottomBar.Width / 2;
end;

procedure TFormMobile.BuildGrid;
var
  Header: TLayout;
begin
  FGrid := TRectangle.Create(Self);
  FGrid.Parent := Self;
  FGrid.Align := TAlignLayout.Contents;
  FGrid.Stroke.Kind := TBrushKind.None;
  FGrid.Visible := False;

  Header := TLayout.Create(Self);
  Header.Parent := FGrid;
  Header.Align := TAlignLayout.Top;
  Header.Height := CTopBarHeight;
  Header.Padding.Rect := TRectF.Create(16, 6, 6, 6);

  FBtnGridClose := NecoNewButton(Self, Header, ICO_FECHAR, '', GridCloseClick);
  FBtnGridClose.Align := TAlignLayout.Right;
  FBtnGridNew := NecoNewButton(Self, Header, ICO_MAIS, '', GridNewClick);
  FBtnGridNew.Align := TAlignLayout.Right;
  FBtnGridNew.Margins.Right := 4;
  for var B in [FBtnGridClose, FBtnGridNew] do
  begin
    B.Width := CTouchButton;
    B.XRadius := CTouchButton / 2;
    B.YRadius := CTouchButton / 2;
    B.IconSize := CTouchIcon;
  end;
  // Align=Right entre irmãos ordena pelo X: o X fica na ponta.
  FBtnGridClose.Position.X := 1000;

  FGridTitle := NecoNewLabel(Self, Header, '', 17);
  FGridTitle.Align := TAlignLayout.Client;
  FGridTitle.TextSettings.Font.Style := [TFontStyle.fsBold];

  FGridScroll := TVertScrollBox.Create(Self);
  FGridScroll.Parent := FGrid;
  FGridScroll.Align := TAlignLayout.Client;
  FGridScroll.ShowScrollBars := False;
end;

procedure TFormMobile.BuildPanels;

  procedure Prepare(APanel: TNecoSidePanel);
  begin
    APanel.Parent := FPanelHost;
    APanel.Align := TAlignLayout.Client;
    APanel.Visible := False;
    APanel.OnCloseRequest := PanelCloseRequest;
  end;

begin
  // Os painéis do Windows, em tela cheia: o mesmo código, só que ocupando tudo.
  FPanelHost := TRectangle.Create(Self);
  FPanelHost.Parent := Self;
  FPanelHost.Align := TAlignLayout.Contents;
  FPanelHost.Stroke.Kind := TBrushKind.None;
  FPanelHost.Visible := False;

  FPanelDownloads := TNecoDownloadsPanel.Create(Self);
  Prepare(FPanelDownloads);
  FPanelDownloads.OnFinished := DownloadFinished;

  FPanelBookmarks := TNecoBookmarksPanel.Create(Self);
  Prepare(FPanelBookmarks);
  FPanelBookmarks.Bookmarks := FBookmarks;
  FPanelBookmarks.FaviconDir := NecoApp.FaviconDir;
  FPanelBookmarks.OnOpen := BookmarkOpen;
  FPanelBookmarks.OnDelete := BookmarkDelete;
  FPanelBookmarks.OnRename := BookmarkRename;
  FPanelBookmarks.Rebuild;

  FPanelSettings := TNecoSettingsPanel.CreateFor(Self, FSettings, FBlocklist.Count);
  Prepare(FPanelSettings);
  FPanelSettings.OnChanged := SettingsChanged;

  FPanelHistory := TNecoHistoryPanel.Create(Self);
  Prepare(FPanelHistory);
  FPanelHistory.History := FHistory;
  FPanelHistory.OnOpen := BookmarkOpen;
  FPanelHistory.OnClear := HistoryClear;

  FPanelShortcuts := TNecoShortcutsPanel.Create(Self);
  Prepare(FPanelShortcuts);
end;

procedure TFormMobile.ApplyTheme;
begin
  Fill.Kind := TBrushKind.Solid;
  Fill.Color := Palette.Toolbar;
  // A barra de status do sistema com a cor da barra de cima.
  SystemStatusBar.BackgroundColor := Palette.Toolbar;
  FTopBar.Fill.Color := Palette.Toolbar;
  FAddressBox.Fill.Color := Palette.Field;
  if FAddress.IsFocused then
    FAddressBox.Stroke.Color := Palette.Focus
  else
    FAddressBox.Stroke.Color := Palette.FieldBorder;
  FAddressIcon.Stroke.Color := Palette.TextMuted;
  FAddress.TextSettings.FontColor := Palette.Text;
  FProgress.Fill.Color := Palette.Accent;
  FBtnReload.Restyle;
  FBottomBar.Fill.Color := Palette.Toolbar;
  FBtnBack.Restyle;
  FBtnForward.Restyle;
  FBtnTabs.Restyle;
  FBtnMenu.Restyle;
  FTabsBox.Stroke.Color := Palette.Text;
  FTabsCount.TextSettings.FontColor := Palette.Text;
  FSnapshot.Fill.Color := Palette.Window;
  FErrorView.Restyle;
  FSuggestList.Repaint;
  FSheet.Fill.Color := Palette.Toolbar;
  FGrid.Fill.Color := Palette.Window;
  FGridTitle.TextSettings.FontColor := Palette.Text;
  FBtnGridNew.Restyle;
  FBtnGridClose.Restyle;
  FPanelHost.Fill.Color := Palette.Panel;
  FPanelDownloads.Restyle;
  FPanelBookmarks.Restyle;
  FPanelSettings.Restyle;
  FPanelHistory.Restyle;
  if FPanelHistory.Visible then
    FPanelHistory.Rebuild; // as linhas pegam a cor na montagem
  FPanelShortcuts.Restyle;
  UpdateStar;
  UpdateShield;
  if FGrid.Visible then
    RebuildGrid;
  if FSuggestList.Visible then
    ShowSuggestions;
end;

procedure TFormMobile.FormResized(Sender: TObject);
begin
  // Abrir e girar a tela. O OnResized dos controles alinhados não dispara no Android:
  // tudo que depende do tamanho é refeito aqui, depois do realinhamento.
  LayoutBottomBar;
  TThread.ForceQueue(nil,
    procedure
    begin
      if FShuttingDown then
        Exit;
      LayoutBottomBar;
      LayoutEngine;
      // O Resize de um controle com Align=Contents nem sempre vem no Android.
      FErrorView.FitColumn;
      if FGrid.Visible then
        LayoutGrid;
      if FSheet.Visible then
      begin
        FSheet.StopPropertyAnimation('Position.Y');
        FSheet.BoundsRect := SheetBounds;
      end;
    end);
end;

procedure TFormMobile.LayoutEngine;
var
  R: TRectF;
  S: Single;
begin
  if (FActive = nil) or (FActive.Engine = nil) then
    Exit;
  // Coordenada lógica do FMX -> pixel físico do layout do form.
  R := FPageArea.AbsoluteRect;
  S := ScreenScale;
  FActive.Engine.SetBounds(TRect.Create(Round(R.Left * S), Round(R.Top * S),
    Round(R.Right * S), Round(R.Bottom * S)));
end;

{ Abas }

function TFormMobile.NewTab(const AUrl: string; AActivate: Boolean; AIndex: Integer;
  ALazy: Boolean): TNecoTab;
begin
  Result := TNecoTab.Create(Self, FBlocklist, NecoApp.BlockerOn);
  Result.OnChanged := TabChanged;
  Result.OnNewWindow := TabNewWindow;
  Result.OnDownload := TabDownload;
  Result.OnKey := TabKey;
  Result.OnPageFocus := TabPageFocus;
  Result.OnNavigated := TabNavigated;
  Result.OnFullScreen := TabFullScreen;
  Result.OnContextMenu := TabContextMenu;
  if ALazy then
    Result.SetLazy(AUrl);
  Result.Engine.SetDarkMode(CurrentTheme = ntDark);
  Result.Engine.SetAutofill(FSettings.FormAutofill, FSettings.SavePasswords);
  Result.Engine.SetVisible(False);
  if (AIndex >= 0) and (AIndex < FTabs.Count) then
    FTabs.Insert(AIndex, Result)
  else
    FTabs.Add(Result);
  UpdateTabsCount;
  if AActivate or ((FActive = nil) and not ALazy) then
    ActivateTab(Result);
  if not ALazy then
    Result.Navigate(AUrl);
  if FGrid.Visible then
    RebuildGrid;
end;

procedure TFormMobile.ActivateTab(ATab: TNecoTab);
begin
  if (ATab = FActive) and (ATab <> nil) then
  begin
    UpdatePage;
    Exit;
  end;
  // A foto da que sai fica para a grade de abas.
  CaptureActive;
  if FFullVideo and (FActive <> nil) then
    FActive.Engine.ExecuteScript('document.exitFullscreen&&document.exitFullscreen()');
  FFullVideo := False;
  if FActive <> nil then
    FActive.Engine.SetVisible(False);
  FPageShown := False;
  FActive := ATab;
  if (ATab <> nil) and ATab.IsLazy then
    ATab.LoadLazy;
  FStage.Loading := (ATab <> nil) and ATab.Loading;
  UpdatePage;
  UpdateNavButtons;
  UpdateAddress;
  UpdateProgress;
  UpdateShield;
  UpdateStar;
end;

procedure TFormMobile.CloseTab(ATab: TNecoTab);
var
  I: Integer;
begin
  I := FTabs.IndexOf(ATab);
  if I < 0 then
    Exit;
  if not FShuttingDown then
    NecoApp.AddClosedTab(ATab.Url);
  ATab.Close;
  FTabs.Delete(I);
  if FActive = ATab then
  begin
    FActive := nil;
    FPageShown := False;
    if FTabs.Count > 0 then
      ActivateTab(FTabs[Min(I, FTabs.Count - 1)]);
  end;
  ATab.Free;
  UpdateTabsCount;
  // A última aba fechada: abre a página inicial (como no Windows).
  if FTabs.Count = 0 then
    NewTab(FSettings.HomeUrl);
end;

procedure TFormMobile.SwitchTab(ADelta: Integer);
var
  I: Integer;
begin
  if FTabs.Count < 2 then
    Exit;
  I := (FTabs.IndexOf(FActive) + ADelta + FTabs.Count) mod FTabs.Count;
  ActivateTab(FTabs[I]);
end;

procedure TFormMobile.TabChanged(Sender: TObject; AChange: TNecoTabChange);
var
  T: TNecoTab;
begin
  T := TNecoTab(Sender);
  if AChange = tcFavicon then
    StoreFavicon(T);
  if (AChange = tcTitle) and (T.Title <> '') then
    FHistory.UpdateTitle(T.Url, T.Title);
  if FGrid.Visible and (AChange in [tcTitle, tcFavicon, tcUrl]) then
    RefreshCard(T);
  if T <> FActive then
    Exit;
  case AChange of
    tcUrl:
      begin
        UpdateAddress;
        UpdateStar;
      end;
    tcLoading:
      begin
        UpdateProgress;
        UpdateNavButtons;
        FStage.Loading := T.Loading;
        if not T.Loading and (T.BlockedCount > 0) then
          FStage.Celebrate;
      end;
    tcHistory:
      UpdateNavButtons;
    tcBlocked:
      UpdateShield;
    tcError:
      begin
        UpdateProgress;
        UpdatePage;
      end;
  end;
end;

procedure TFormMobile.TabNewWindow(Sender: TObject; const AUrl: string);
var
  Opener: TNecoTab;
begin
  // Pop-up e target=_blank: aba nova logo depois da que pediu. Vem de dentro do motor.
  Opener := TNecoTab(Sender);
  TThread.ForceQueue(nil,
    procedure
    var
      I: Integer;
    begin
      if FShuttingDown then
        Exit;
      I := FTabs.IndexOf(Opener);
      if I >= 0 then
        NewTab(AUrl, True, I + 1)
      else
        NewTab(AUrl);
    end);
end;

procedure TFormMobile.TabDownload(Sender: TObject; const ADownload: INecoDownload);
begin
  // O Android já mostra a notificação; o painel guarda a lista e o aviso confirma.
  FPanelDownloads.Add(ADownload);
  {$IFDEF ANDROID}
  if ADownload.State = ndsInterrupted then
    NecoAndroidToast('Não deu para baixar este arquivo')
  else
    NecoAndroidToast('Baixando: ' + ExtractFileName(ADownload.FilePath));
  {$ENDIF}
end;

procedure TFormMobile.TabKey(Sender: TObject; AKey: Word; AShift: TShiftState; var AHandled: Boolean);
begin
  // Vem de dentro do motor: a ação roda depois.
  if AKey = vkHardwareBack then
  begin
    AHandled := True;
    TThread.ForceQueue(nil,
      procedure
      begin
        if not FShuttingDown then
          HandleBack;
      end);
    Exit;
  end;
  AHandled := HandleShortcut(AKey, AShift);
end;

procedure TFormMobile.TabPageFocus(Sender: TObject);
begin
  // Toque na página: a barra de endereço perde o foco.
  if FAddress.IsFocused then
    FAddress.ResetFocus;
end;

procedure TFormMobile.TabNavigated(Sender: TObject; const AUrl: string);
begin
  FHistory.Add(AUrl, TNecoTab(Sender).Title);
  NecoApp.HistoryChanged;
end;

procedure TFormMobile.TabFullScreen(Sender: TObject; AValue: Boolean);
begin
  // O Java põe o vídeo por cima de tudo e esconde as barras; aqui só o estado (voltar).
  if Sender = FActive then
    FFullVideo := AValue;
end;

procedure TFormMobile.TabContextMenu(Sender: TObject; const ALinkUrl, AImageUrl: string);
var
  L, I: string;
begin
  if Sender <> FActive then
    Exit;
  L := ALinkUrl;
  I := AImageUrl;
  // Vem de dentro do motor (toque longo): o menu abre depois.
  TThread.ForceQueue(nil,
    procedure
    begin
      if not FShuttingDown then
        ShowContextMenu(L, I);
    end);
end;

procedure TFormMobile.StoreFavicon(ATab: TNecoTab);
var
  H: string;
  I: Integer;
  Found: Boolean;
begin
  // Como no Windows: guarda só o ícone de sites que estão nos favoritos.
  if (Length(ATab.Favicon) = 0) or (ATab.Url = '') then
    Exit;
  H := NecoExtractHost(ATab.Url);
  Found := False;
  for I := 0 to FBookmarks.Count - 1 do
    if NecoExtractHost(FBookmarks[I].Url) = H then
    begin
      Found := True;
      Break;
    end;
  if not Found then
    Exit;
  try
    if not NecoSaveFavicon(NecoApp.FaviconDir, ATab.Url, ATab.Favicon) then
      Exit;
  except
    Exit;
  end;
  TThread.ForceQueue(nil,
    procedure
    begin
      if not FShuttingDown then
        NecoApp.FaviconsChanged;
    end);
end;

{ A página e o que fica por cima dela }

procedure TFormMobile.CaptureActive;
var
  T: TNecoTab;
  Shot: TBitmap;
begin
  T := FActive;
  if T = nil then
    Exit;
  if T.HasErrorPage then
  begin
    // A página de erro é a da Neco (FMX), não a do motor: a foto sai dela. Sem isso a aba
    // ficaria com a foto da página anterior.
    if FErrorView.Visible and (FErrorView.Width > 0) then
    begin
      Shot := FErrorView.MakeScreenshot;
      try
        T.Preview.Free;
        T.Preview := Shot.CreateThumbnail(CPreviewWidth,
          Round(CPreviewWidth * Shot.Height / Max(1, Shot.Width)));
      finally
        Shot.Free;
      end;
    end;
    Exit;
  end;
  if not FPageShown then
    Exit;
  T.Engine.CapturePreview(CPreviewWidth,
    procedure(const AJpeg: TBytes)
    var
      S: TBytesStream;
      B: TBitmap;
    begin
      if (Length(AJpeg) = 0) or (FTabs = nil) or (FTabs.IndexOf(T) < 0) then
        Exit;
      B := TBitmap.Create;
      S := TBytesStream.Create(AJpeg);
      try
        try
          B.LoadFromStream(S);
          T.Preview.Free;
          T.Preview := B;
          B := nil;
        except
          // Foto que não abre: a grade mostra o ícone no lugar.
        end;
      finally
        S.Free;
        B.Free;
      end;
    end);
end;

procedure TFormMobile.UpdatePage;
var
  Err, Show: Boolean;
  T: TNecoTab;
begin
  Err := (FActive <> nil) and FActive.HasErrorPage;
  if Err then
  begin
    FErrorView.Prepare(FActive.NavError, FActive.AttemptUrl, FActive.Error);
    FErrorView.FitColumn;
  end;
  FErrorView.Visible := Err and (FOverlay in [noNone, noMenu, noContext]);
  // A página nativa só aparece sem nada por cima (espaço aéreo).
  Show := (FActive <> nil) and not Err and (FOverlay = noNone) and not FShuttingDown;
  // Menu aberto: no lugar da página, a foto dela (sob o fundo escurecido).
  FSnapshot.Visible := (FOverlay in [noMenu, noContext]) and not Err and (FActive <> nil);
  if FSnapshot.Visible then
    FSnapshot.Repaint;
  for T in FTabs do
    if T <> FActive then
      T.Engine.SetVisible(False);
  if FActive <> nil then
  begin
    if Show then
      LayoutEngine;
    FActive.Engine.SetVisible(Show);
  end;
  FPageShown := Show;
end;

procedure TFormMobile.SetOverlay(AOverlay: TNecoOverlay);
begin
  if AOverlay = FOverlay then
    Exit;
  // Saindo da página: a foto dela vai para o lugar (menus) e para a grade de abas.
  if FOverlay = noNone then
    CaptureActive;
  FOverlay := AOverlay;
  UpdatePage;
end;

procedure TFormMobile.SnapshotPaint(Sender: TObject; Canvas: TCanvas; const ARect: TRectF);
var
  B: TBitmap;
  Src, Dst: TRectF;
begin
  if (FActive = nil) or (FActive.Preview = nil) then
    Exit;
  B := FActive.Preview;
  // A foto tem a proporção da área da página: estica para a largura, a partir do topo.
  Src := TRectF.Create(0, 0, B.Width, B.Height);
  Dst := TRectF.Create(ARect.Left, ARect.Top, ARect.Right,
    ARect.Top + ARect.Width * B.Height / Max(1, B.Width));
  Canvas.DrawBitmap(B, Src, Dst, 1);
end;

{ Estado da tela }

procedure TFormMobile.UpdateNavButtons;
var
  E: INecoEngine;
begin
  if FActive <> nil then
    E := FActive.Engine;
  // Voltar fica sempre ativo: sem página anterior, ele manda o app para o fundo.
  FBtnForward.Enabled := (E <> nil) and E.CanGoForward;
  if (FActive <> nil) and FActive.Loading then
    FBtnReload.IconData := ICO_FECHAR
  else
    FBtnReload.IconData := ICO_RECARREGAR;
end;

procedure TFormMobile.UpdateAddress;
var
  U: string;
begin
  if FActive <> nil then
    U := FActive.Url;
  if U.StartsWith('https://', True) then
    FAddressIcon.Data.Data := ICO_CADEADO
  else
    FAddressIcon.Data.Data := ICO_GLOBO;
  // Não atropela o que a pessoa está digitando.
  if FAddress.IsFocused then
    Exit;
  if SameText(U, 'about:blank') then
    U := ''
  else if U.StartsWith('https://', True) then
    // O cadeado já diz que é https: a barra estreita mostra o resto.
    U := U.Substring(8);
  FSuggestFilling := True;
  try
    FAddress.Text := U;
  finally
    FSuggestFilling := False;
  end;
end;

procedure TFormMobile.UpdateProgress;
begin
  if (FActive <> nil) and FActive.Loading then
  begin
    if not FProgress.Visible then
    begin
      FProgress.Width := FProgressTrack.Width * 0.15;
      FProgress.Visible := True;
    end;
    FProgressTimer.Enabled := True;
  end
  else if FProgress.Visible then
  begin
    FProgress.Width := FProgressTrack.Width;
    FProgressTimer.Enabled := True;
  end;
end;

procedure TFormMobile.ProgressTick(Sender: TObject);
begin
  if (FActive <> nil) and FActive.Loading then
    FProgress.Width := Min(FProgressTrack.Width * 0.85,
      FProgress.Width + (FProgressTrack.Width * 0.85 - FProgress.Width) * 0.08)
  else
  begin
    FProgress.Visible := False;
    FProgressTimer.Enabled := False;
  end;
end;

procedure TFormMobile.UpdateStar;
var
  IsOn: Boolean;
begin
  if FBtnStar = nil then
    Exit;
  IsOn := (FActive <> nil) and (FActive.Url <> '') and FBookmarks.Contains(FActive.Url);
  FBtnStar.Filled := IsOn;
  if IsOn then
    FBtnStar.IconColor := Palette.Star
  else
    FBtnStar.IconColor := Palette.TextMuted;
end;

procedure TFormMobile.UpdateShield;
var
  N: Integer;
  S: string;
begin
  if FShieldBadge = nil then
    Exit;
  N := 0;
  if (FActive <> nil) and NecoApp.BlockerOn then
    N := FActive.BlockedCount;
  FShieldBadge.Visible := N > 0;
  if N = 0 then
    Exit;
  if N > 99 then
    S := '99+'
  else
    S := IntToStr(N);
  FShieldBadge.Fill.Color := Palette.Shield;
  FShieldBadgeText.TextSettings.FontColor := Palette.Window;
  FShieldBadgeText.Text := S;
  FShieldBadge.SetBounds(CTouchButton - 6 - (7 + 6 * Length(S)), 3, 7 + 6 * Length(S), 15);
end;

procedure TFormMobile.UpdateTabsCount;
begin
  if FTabs.Count > 99 then
    FTabsCount.Text := ':D'
  else
    FTabsCount.Text := IntToStr(FTabs.Count);
  if FGridTitle <> nil then
    if FTabs.Count = 1 then
      FGridTitle.Text := '1 aba'
    else
      FGridTitle.Text := Format('%d abas', [FTabs.Count]);
end;

{ Barra de endereço e sugestões }

procedure TFormMobile.AddressEnter(Sender: TObject);
var
  U: string;
begin
  FAddressBox.Stroke.Color := Palette.Focus;
  // Editando: o endereço inteiro, todo selecionado (digitar já substitui).
  if FActive <> nil then
    U := FActive.Url;
  if SameText(U, 'about:blank') then
    U := '';
  FSuggestFilling := True;
  try
    FAddress.Text := U;
  finally
    FSuggestFilling := False;
  end;
  TThread.ForceQueue(nil,
    procedure
    begin
      if (FAddress <> nil) and FAddress.IsFocused then
        FAddress.SelectAll;
    end);
  CloseSheet;
  SetOverlay(noSuggest);
  ShowSuggestions;
end;

procedure TFormMobile.AddressExit(Sender: TObject);
begin
  FAddressBox.Stroke.Color := Palette.FieldBorder;
  FSuggestList.Visible := False;
  if FOverlay = noSuggest then
    SetOverlay(noNone);
  UpdateAddress;
end;

procedure TFormMobile.AddressTyping(Sender: TObject);
begin
  if FSuggestFilling or FShuttingDown or not FAddress.IsFocused then
    Exit;
  ShowSuggestions;
end;

procedure TFormMobile.AddressKeyDown(Sender: TObject; var Key: Word; var KeyChar: WideChar;
  Shift: TShiftState);
begin
  if Key = vkReturn then
  begin
    Key := 0;
    GoAddress;
  end
  else if Key = vkEscape then
  begin
    Key := 0;
    LeaveAddress;
  end;
end;

procedure TFormMobile.FocusAddress;
begin
  if FActive <> nil then
    FActive.Engine.Blur;
  FAddress.SetFocus;
end;

procedure TFormMobile.LeaveAddress;
begin
  if FAddress.IsFocused then
    FAddress.ResetFocus;
  // O OnExit não vem em todo caminho do Android: garante a página de volta.
  FSuggestList.Visible := False;
  if FOverlay = noSuggest then
    SetOverlay(noNone);
  UpdateAddress;
end;

procedure TFormMobile.GoAddress;
var
  T, U: string;
begin
  T := Trim(FAddress.Text);
  U := NecoInputToUrl(T, FSettings.SearchEngine);
  if (U = '') or (FActive = nil) then
    Exit;
  if U = NecoSearchUrl(T, FSettings.SearchEngine) then
    FHistory.AddTyped(T);
  FActive.Navigate(U);
  LeaveAddress;
  FActive.Engine.Focus;
end;

procedure TFormMobile.ShowSuggestions;
var
  R: TRectangle;
  Ico: TPath;
  L, D: TLabel;
  S: TNecoSuggestion;
  I: Integer;
begin
  FSuggestItems := FHistory.Suggest(FAddress.Text, CSuggestMax);
  FSuggestList.BeginUpdate;
  try
    FSuggestList.Content.DeleteChildren;
    for I := 0 to High(FSuggestItems) do
    begin
      S := FSuggestItems[I];
      R := TRectangle.Create(FSuggestList);
      R.Parent := FSuggestList;
      R.Align := TAlignLayout.Top;
      R.Position.Y := I * CSuggestRowHeight;
      R.Height := CSuggestRowHeight;
      R.Stroke.Kind := TBrushKind.None;
      R.Fill.Kind := TBrushKind.Solid;
      R.Fill.Color := Palette.Toolbar;
      R.HitTest := True;
      R.Tag := I;
      R.OnClick := SuggestRowClick;

      Ico := TPath.Create(R);
      Ico.Parent := R;
      Ico.HitTest := False;
      Ico.SetBounds(20, (CSuggestRowHeight - 18) / 2, 18, 18);
      Ico.WrapMode := TPathWrapMode.Fit;
      Ico.Fill.Kind := TBrushKind.None;
      Ico.Stroke.Thickness := 1.8;
      Ico.Stroke.Cap := TStrokeCap.Round;
      Ico.Stroke.Join := TStrokeJoin.Round;
      Ico.Stroke.Color := Palette.TextMuted;
      if S.Kind = nskSearch then
        Ico.Data.Data := ICO_LUPA
      else
        Ico.Data.Data := ICO_HISTORICO;

      // Página: título em cima, endereço apagado embaixo. Busca: só o texto.
      if (S.Kind = nskPage) and (S.Detail <> '') then
      begin
        L := NecoNewLabel(R, R, S.Detail, 15);
        L.SetBounds(56, 8, 0, 22);
        D := NecoNewLabel(R, R, S.Text, 12.5, Palette.TextMuted);
        D.SetBounds(56, 30, 0, 18);
        D.Anchors := [TAnchorKind.akLeft, TAnchorKind.akTop, TAnchorKind.akRight];
        D.Width := FSuggestList.Width - 72;
      end
      else
      begin
        L := NecoNewLabel(R, R, S.Text, 15);
        L.SetBounds(56, (CSuggestRowHeight - 22) / 2, 0, 22);
      end;
      L.Width := FSuggestList.Width - 72;
      L.Anchors := [TAnchorKind.akLeft, TAnchorKind.akTop, TAnchorKind.akRight];
    end;
  finally
    FSuggestList.EndUpdate;
  end;
  FSuggestList.Visible := True;
  FSuggestList.BringToFront;
  FSuggestList.ViewportPosition := TPointF.Zero;
end;

procedure TFormMobile.SuggestRowClick(Sender: TObject);
var
  I: Integer;
  T: string;
begin
  I := TControl(Sender).Tag;
  if (I < 0) or (I > High(FSuggestItems)) then
    Exit;
  T := FSuggestItems[I].Text;
  // As linhas são refeitas pela digitação: a navegação roda depois do toque.
  TThread.ForceQueue(nil,
    procedure
    begin
      if FShuttingDown then
        Exit;
      FSuggestFilling := True;
      try
        FAddress.Text := T;
      finally
        FSuggestFilling := False;
      end;
      GoAddress;
    end);
end;

{ Botões }

procedure TFormMobile.BackClick(Sender: TObject);
begin
  HandleBack;
end;

procedure TFormMobile.ForwardClick(Sender: TObject);
begin
  if FActive <> nil then
    FActive.Engine.GoForward;
end;

procedure TFormMobile.ReloadClick(Sender: TObject);
begin
  if FActive = nil then
    Exit;
  if FActive.Loading then
    FActive.Engine.Stop
  else if FActive.HasErrorPage then
    FActive.Retry
  else
    FActive.Engine.Reload;
end;

procedure TFormMobile.StarClick(Sender: TObject);
begin
  ToggleBookmark;
end;

procedure TFormMobile.ToggleBookmark;
var
  U: string;
begin
  if FActive = nil then
    Exit;
  U := FActive.Url;
  if (U = '') or SameText(U, 'about:blank') then
    Exit;
  if Length(FActive.Favicon) > 0 then
    try
      NecoSaveFavicon(NecoApp.FaviconDir, U, FActive.Favicon);
    except
    end;
  if FBookmarks.Toggle(FActive.DisplayTitle, U) then
  begin
    FStage.Perform(naTurn);
    {$IFDEF ANDROID}
    NecoAndroidToast('Adicionado aos favoritos');
    {$ENDIF}
  end;
end;

procedure TFormMobile.TabsClick(Sender: TObject);
begin
  if FGrid.Visible then
    HideTabs
  else
    ShowTabs;
end;

procedure TFormMobile.MenuClick(Sender: TObject);
begin
  if FSheet.Visible then
    CloseSheet
  else
    ShowMenu;
end;

procedure TFormMobile.BottomBarTap(Sender: TObject; Button: TMouseButton; Shift: TShiftState;
  X, Y: Single);
begin
  // O toque caiu na barra (não num botão): se foi na Neco, ela ri.
  if FStage.HitActor(FStage.AbsoluteToLocal(FBottomBar.LocalToAbsolute(TPointF.Create(X, Y)))) then
    FStage.Poke;
end;

procedure TFormMobile.ErrorRetry(Sender: TObject);
begin
  if FActive <> nil then
    FActive.Retry;
end;

{ Folha de baixo }

procedure TFormMobile.ClearSheet;
begin
  FSheetList.Content.DeleteChildren;
  FSheetY := 0;
end;

procedure TFormMobile.AddSheetTitle(const AText: string);
var
  L: TLabel;
begin
  L := NecoNewLabel(FSheetList, FSheetList, AText, 13, Palette.TextMuted);
  L.Align := TAlignLayout.Top;
  L.Position.Y := FSheetY;
  L.Height := 44;
  L.Margins.Rect := TRectF.Create(12, 0, 12, 0);
  L.TextSettings.Trimming := TTextTrimming.Character;
  FSheetY := FSheetY + 44;
end;

procedure TFormMobile.AddSheetRow(ATag: Integer; const AIcon, AText, ARight: string;
  AIconColor: TAlphaColor);
var
  R: TRectangle;
  Ico: TPath;
  L: TLabel;
begin
  R := TRectangle.Create(FSheetList);
  R.Parent := FSheetList;
  R.Align := TAlignLayout.Top;
  R.Position.Y := FSheetY;
  R.Height := CSheetRowHeight;
  R.XRadius := 10;
  R.YRadius := 10;
  R.Stroke.Kind := TBrushKind.None;
  R.Fill.Kind := TBrushKind.Solid;
  R.Fill.Color := TAlphaColors.Null;
  R.HitTest := True;
  R.Tag := ATag;
  R.OnClick := SheetRowClick;

  Ico := TPath.Create(R);
  Ico.Parent := R;
  Ico.HitTest := False;
  Ico.SetBounds(16, (CSheetRowHeight - 22) / 2, 22, 22);
  Ico.WrapMode := TPathWrapMode.Fit;
  Ico.Fill.Kind := TBrushKind.None;
  Ico.Stroke.Thickness := 1.8;
  Ico.Stroke.Cap := TStrokeCap.Round;
  Ico.Stroke.Join := TStrokeJoin.Round;
  Ico.Stroke.Color := AIconColor;
  Ico.Data.Data := AIcon;

  if ARight <> '' then
  begin
    L := NecoNewLabel(R, R, ARight, 13, Palette.TextMuted);
    L.Align := TAlignLayout.Right;
    L.Width := 130;
    L.Margins.Right := 16;
    L.TextSettings.HorzAlign := TTextAlign.Trailing;
  end;
  L := NecoNewLabel(R, R, AText, 16);
  L.Align := TAlignLayout.Client;
  L.Margins.Rect := TRectF.Create(56, 0, 8, 0);
  FSheetY := FSheetY + CSheetRowHeight;
end;

function TFormMobile.SheetBounds: TRectF;
var
  W, H: Single;
begin
  // Em pé: a largura toda. Deitado: no máximo CSheetMaxWidth, no meio. A altura cabe na
  // tela com uma folga em cima (o resto rola).
  W := Min(ClientWidth, CSheetMaxWidth);
  H := Min(FSheetY + 24, ClientHeight - 48);
  Result := TRectF.Create(TPointF.Create((ClientWidth - W) / 2, ClientHeight - H), W, H);
end;

procedure TFormMobile.OpenSheet;
var
  R: TRectF;
begin
  R := SheetBounds;
  FSheet.Fill.Color := Palette.Toolbar;
  FDim.Visible := True;
  FDim.BringToFront;
  FSheet.Visible := True;
  FSheet.BringToFront;
  FSheetList.ViewportPosition := TPointF.Zero;
  // Sobe do pé da tela.
  FSheet.SetBounds(R.Left, ClientHeight, R.Width, R.Height);
  TAnimator.AnimateFloat(FSheet, 'Position.Y', R.Top, 0.18,
    TAnimationType.Out, TInterpolationType.Cubic);
end;

procedure TFormMobile.CloseSheet;
begin
  if not FSheet.Visible then
    Exit;
  FSheet.StopPropertyAnimation('Position.Y');
  FSheet.Visible := False;
  FDim.Visible := False;
  if FOverlay in [noMenu, noContext] then
    SetOverlay(noNone);
end;

procedure TFormMobile.DimClick(Sender: TObject);
begin
  CloseSheet;
end;

procedure TFormMobile.ShowMenu;
var
  N: Integer;
begin
  LeaveAddress;
  SetOverlay(noMenu);
  ClearSheet;
  AddSheetRow(CActNewTab, ICO_MAIS, 'Nova aba', '', Palette.Text);
  N := 0;
  if FActive <> nil then
    N := FActive.BlockedCount;
  if NecoApp.BlockerOn then
    AddSheetRow(CActBlocker, ICO_ESCUDO, 'Bloqueador ligado', Format('%d barrados', [N]),
      Palette.Shield)
  else
    AddSheetRow(CActBlocker, ICO_ESCUDO_OFF, 'Bloqueador desligado', 'toque para ligar',
      Palette.TextMuted);
  AddSheetRow(CActBookmarks, ICO_MARCADOR, 'Favoritos', '', Palette.Text);
  AddSheetRow(CActHistory, ICO_HISTORICO, 'Histórico', '', Palette.Text);
  AddSheetRow(CActDownloads, ICO_BAIXAR, 'Downloads', '', Palette.Text);
  if CurrentTheme = ntDark then
    AddSheetRow(CActTheme, ICO_SOL, 'Tema claro', '', Palette.Text)
  else
    AddSheetRow(CActTheme, ICO_LUA, 'Tema escuro', '', Palette.Text);
  AddSheetRow(CActSettings, ICO_AJUSTES, 'Configurações', '', Palette.Text);
  // A tela de atalhos só faz sentido com teclado físico.
  {$IFDEF ANDROID}
  if NecoAndroidHardwareKeyboard then
    AddSheetRow(CActShortcuts, ICO_TECLADO, 'Atalhos do teclado', 'F1', Palette.Text);
  {$ENDIF}
  OpenSheet;
end;

procedure TFormMobile.ShowContextMenu(const ALinkUrl, AImageUrl: string);
begin
  if (FOverlay <> noNone) or ((ALinkUrl = '') and (AImageUrl = '')) then
    Exit;
  FContextLink := ALinkUrl;
  FContextImage := AImageUrl;
  SetOverlay(noContext);
  ClearSheet;
  if ALinkUrl <> '' then
    AddSheetTitle(ALinkUrl)
  else
    AddSheetTitle(AImageUrl);
  if ALinkUrl <> '' then
  begin
    AddSheetRow(CActOpenLink, ICO_MAIS, 'Abrir em nova aba', '', Palette.Text);
    AddSheetRow(CActCopyLink, ICO_COPIAR, 'Copiar link', '', Palette.Text);
  end;
  if AImageUrl <> '' then
  begin
    if ALinkUrl = '' then
      AddSheetRow(CActOpenImage, ICO_IMAGEM, 'Abrir imagem em nova aba', '', Palette.Text);
    AddSheetRow(CActSaveImage, ICO_BAIXAR, 'Baixar imagem', '', Palette.Text);
  end;
  OpenSheet;
end;

procedure TFormMobile.SheetRowClick(Sender: TObject);
var
  A: Integer;
begin
  A := TControl(Sender).Tag;
  // As linhas são da folha, que fecha e é refeita: a ação roda depois do toque.
  TThread.ForceQueue(nil,
    procedure
    begin
      if not FShuttingDown then
        DoSheetAction(A);
    end);
end;

procedure TFormMobile.DoSheetAction(AAction: Integer);
var
  Clip: IFMXClipboardService;
  I: Integer;
begin
  CloseSheet;
  case AAction of
    CActNewTab:
      begin
        NewTab(FSettings.HomeUrl);
        FocusAddress;
      end;
    CActBlocker:
      begin
        NecoApp.SetBlocker(not FSettings.BlockerEnabled);
        if (FActive <> nil) and (FActive.Url <> '') then
          FActive.Engine.Reload;
      end;
    CActBookmarks:
      ShowPanel(FPanelBookmarks);
    CActHistory:
      ShowPanel(FPanelHistory);
    CActDownloads:
      ShowPanel(FPanelDownloads);
    CActTheme:
      if CurrentTheme = ntDark then
        NecoApp.SetTheme(ntLight)
      else
        NecoApp.SetTheme(ntDark);
    CActSettings:
      ShowPanel(FPanelSettings);
    CActShortcuts:
      ShowPanel(FPanelShortcuts);
    CActOpenLink, CActOpenImage:
      begin
        // Em segundo plano, logo depois da aba atual (como no Chrome).
        I := FTabs.IndexOf(FActive);
        if AAction = CActOpenLink then
          NewTab(FContextLink, False, I + 1)
        else
          NewTab(FContextImage, False, I + 1);
        {$IFDEF ANDROID}
        NecoAndroidToast('Aberta numa aba nova');
        {$ENDIF}
      end;
    CActCopyLink:
      if TPlatformServices.Current.SupportsPlatformService(IFMXClipboardService, Clip) then
      begin
        Clip.SetClipboard(FContextLink);
        {$IFDEF ANDROID}
        NecoAndroidToast('Link copiado');
        {$ENDIF}
      end;
    CActSaveImage:
      if FActive <> nil then
        FActive.Engine.DownloadUrl(FContextImage);
  end;
end;

{ Grade de abas }

procedure TFormMobile.ShowTabs;
begin
  LeaveAddress;
  CloseSheet;
  SetOverlay(noTabs);
  FGrid.Visible := True;
  FGrid.BringToFront;
  RebuildGrid;
end;

procedure TFormMobile.HideTabs;
begin
  FGrid.Visible := False;
  FDragCard := nil;
  FDragDown := False;
  FDragging := False;
  FGridScroll.Content.DeleteChildren;
  FGridCards.Clear;
  if FOverlay = noTabs then
    SetOverlay(noNone);
end;

function TFormMobile.CardOf(ATab: TNecoTab): TRectangle;
var
  C: TRectangle;
begin
  for C in FGridCards do
    if C.TagObject = ATab then
      Exit(C);
  Result := nil;
end;

procedure TFormMobile.RebuildGrid;
var
  T: TNecoTab;
  C, Thumb: TRectangle;
  Ico: TImage;
  L: TLabel;
  X: TNecoIconButton;
begin
  UpdateTabsCount;
  FDragCard := nil;
  FDragDown := False;
  FDragging := False;
  FGridScroll.BeginUpdate;
  try
    FGridScroll.Content.DeleteChildren;
    FGridCards.Clear;
    for T in FTabs do
    begin
      C := TRectangle.Create(FGridScroll);
      C.Parent := FGridScroll;
      C.TagObject := T;
      C.XRadius := 12;
      C.YRadius := 12;
      C.Fill.Color := Palette.Toolbar;
      C.HitTest := True;
      C.OnMouseDown := CardMouseDown;
      C.OnMouseMove := CardMouseMove;
      C.OnMouseUp := CardMouseUp;
      if T = FActive then
      begin
        C.Stroke.Color := Palette.Accent;
        C.Stroke.Thickness := 2.5;
      end
      else
      begin
        C.Stroke.Color := Palette.FieldBorder;
        C.Stroke.Thickness := 1;
      end;

      Ico := TImage.Create(C);
      Ico.Parent := C;
      Ico.HitTest := False;
      Ico.Name := 'icone';
      L := NecoNewLabel(C, C, T.DisplayTitle, 13);
      L.Name := 'titulo';
      X := NecoNewButton(C, C, ICO_FECHAR, '', CardCloseClick);
      X.Name := 'fechar';
      X.TagObject := T;
      X.IconSize := 16;
      X.XRadius := 15;
      X.YRadius := 15;

      // Área da foto (desenhada no OnPaint: a foto não é copiada para cada cartão).
      Thumb := TRectangle.Create(C);
      Thumb.Parent := C;
      Thumb.Name := 'foto';
      Thumb.HitTest := False;
      Thumb.Stroke.Kind := TBrushKind.None;
      Thumb.Fill.Color := Palette.Window;
      Thumb.XRadius := 8;
      Thumb.YRadius := 8;
      Thumb.TagObject := T;
      Thumb.OnPaint := CardPaint;
      FGridCards.Add(C);
      RefreshCard(T);
    end;
  finally
    FGridScroll.EndUpdate;
  end;
  LayoutGrid;
end;

procedure TFormMobile.LayoutGrid;
var
  Cols, I: Integer;
  W, CW, ThumbH, CH, Aspect: Single;
  C: TRectangle;
  Ctl: TFmxObject;
begin
  W := FGridScroll.Width;
  if (W <= 0) or (FGridCards.Count = 0) then
    Exit;
  Cols := Max(2, Trunc((W - CCardGap) / (CCardMinWidth + CCardGap)));
  CW := (W - CCardGap * (Cols + 1)) / Cols;
  // A foto tem a proporção da área da página (em pé, ela é mais alta que larga).
  Aspect := 1.4;
  if FPageArea.Width > 0 then
    Aspect := EnsureRange(FPageArea.Height / FPageArea.Width, 0.5, 1.8);
  ThumbH := (CW - 8) * Aspect;
  CH := CCardHeader + ThumbH + 4;
  for I := 0 to FGridCards.Count - 1 do
  begin
    C := FGridCards[I];
    C.SetBounds(CCardGap + (I mod Cols) * (CW + CCardGap), CCardGap + (I div Cols) * (CH + CCardGap),
      CW, CH);
    C.Opacity := 1;
    for Ctl in C.Children do
      if Ctl.Name = 'icone' then
        TControl(Ctl).SetBounds(10, (CCardHeader - 16) / 2, 16, 16)
      else if Ctl.Name = 'titulo' then
        TControl(Ctl).SetBounds(32, 0, CW - 32 - 34, CCardHeader)
      else if Ctl.Name = 'fechar' then
        TControl(Ctl).SetBounds(CW - 33, (CCardHeader - 30) / 2, 30, 30)
      else if Ctl.Name = 'foto' then
        TControl(Ctl).SetBounds(4, CCardHeader, CW - 8, ThumbH);
  end;
  // Espaço no fim da rolagem.
  FGridScroll.Content.Height := CCardGap + ((FGridCards.Count + Cols - 1) div Cols) * (CH + CCardGap);
end;

procedure TFormMobile.RefreshCard(ATab: TNecoTab);
var
  C: TRectangle;
  Ctl: TFmxObject;
  S: TBytesStream;
begin
  C := CardOf(ATab);
  if C = nil then
    Exit;
  for Ctl in C.Children do
    if Ctl.Name = 'titulo' then
      TLabel(Ctl).Text := ATab.DisplayTitle
    else if Ctl.Name = 'icone' then
    begin
      TImage(Ctl).Visible := Length(ATab.Favicon) > 0;
      if Length(ATab.Favicon) > 0 then
      begin
        S := TBytesStream.Create(ATab.Favicon);
        try
          try
            TImage(Ctl).Bitmap.LoadFromStream(S);
          except
            TImage(Ctl).Visible := False;
          end;
        finally
          S.Free;
        end;
      end;
    end
    else if Ctl.Name = 'foto' then
      TControl(Ctl).Repaint;
end;

procedure TFormMobile.CardPaint(Sender: TObject; Canvas: TCanvas; const ARect: TRectF);
var
  T: TNecoTab;
  B: TBitmap;
  Src, Dst, R: TRectF;
  H: Single;
begin
  T := TNecoTab(TControl(Sender).TagObject);
  if (T = nil) or (FTabs.IndexOf(T) < 0) then
    Exit;
  B := T.Preview;
  if B = nil then
  begin
    // Sem foto (aba que ainda não abriu): o globo no meio.
    R := TRectF.Create(0, 0, 36, 36);
    R.SetLocation(ARect.CenterPoint.X - 18, ARect.CenterPoint.Y - 18);
    Canvas.Stroke.Kind := TBrushKind.Solid;
    Canvas.Stroke.Color := Palette.TextMuted;
    Canvas.Stroke.Thickness := 1.8;
    Canvas.Fill.Kind := TBrushKind.None;
    Canvas.DrawEllipse(R, 0.6);
    Exit;
  end;
  // Do topo da página: estica para a largura e corta o que passar da altura.
  H := ARect.Width * B.Height / Max(1, B.Width);
  if H <= ARect.Height then
  begin
    Src := TRectF.Create(0, 0, B.Width, B.Height);
    Dst := TRectF.Create(ARect.Left, ARect.Top, ARect.Right, ARect.Top + H);
  end
  else
  begin
    Src := TRectF.Create(0, 0, B.Width, B.Height * ARect.Height / H);
    Dst := ARect;
  end;
  Canvas.DrawBitmap(B, Src, Dst, 1);
end;

procedure TFormMobile.CardMouseDown(Sender: TObject; Button: TMouseButton; Shift: TShiftState;
  X, Y: Single);
begin
  FDragCard := TRectangle(Sender);
  FDragDown := True;
  FDragging := False;
  FDragStart := FDragCard.LocalToAbsolute(TPointF.Create(X, Y));
  FDragBaseX := FDragCard.Position.X;
end;

procedure TFormMobile.CardMouseMove(Sender: TObject; Shift: TShiftState; X, Y: Single);
var
  P: TPointF;
  DX, DY: Single;
begin
  if not FDragDown or (Sender <> FDragCard) then
    Exit;
  P := FDragCard.LocalToAbsolute(TPointF.Create(X, Y));
  DX := P.X - FDragStart.X;
  DY := P.Y - FDragStart.Y;
  // Arrastar para o lado fecha; para cima e para baixo é a rolagem da grade.
  if not FDragging and (Abs(DX) > 12) and (Abs(DX) > Abs(DY) * 1.5) then
  begin
    FDragging := True;
    FDragCard.BringToFront;
  end;
  if FDragging then
  begin
    FDragCard.Position.X := FDragBaseX + DX;
    FDragCard.Opacity := Max(0.2, 1 - Abs(DX) / Max(1, FDragCard.Width));
  end;
end;

procedure TFormMobile.CardMouseUp(Sender: TObject; Button: TMouseButton; Shift: TShiftState;
  X, Y: Single);
var
  C: TRectangle;
  T: TNecoTab;
  P: TPointF;
  Moved: Single;
begin
  if not FDragDown or (Sender <> FDragCard) then
    Exit;
  C := FDragCard;
  FDragDown := False;
  T := TNecoTab(C.TagObject);
  P := C.LocalToAbsolute(TPointF.Create(X, Y));
  Moved := P.Distance(FDragStart);
  if FDragging then
  begin
    FDragging := False;
    if Abs(C.Position.X - FDragBaseX) > C.Width * CSwipeClose then
    begin
      // Fechar libera o cartão: depois do evento dele.
      TThread.ForceQueue(nil,
        procedure
        begin
          if FShuttingDown or (FTabs.IndexOf(T) < 0) then
            Exit;
          CloseTab(T);
          if FGrid.Visible then
            RebuildGrid;
        end);
    end
    else
    begin
      C.Position.X := FDragBaseX;
      C.Opacity := 1;
    end;
  end
  else if Moved < 12 then
  begin
    // Toque no cartão: abre a aba.
    TThread.ForceQueue(nil,
      procedure
      begin
        if FShuttingDown or (FTabs.IndexOf(T) < 0) then
          Exit;
        HideTabs;
        ActivateTab(T);
      end);
  end;
end;

procedure TFormMobile.CardCloseClick(Sender: TObject);
var
  T: TNecoTab;
begin
  T := TNecoTab(TControl(Sender).TagObject);
  FDragDown := False;
  FDragging := False;
  TThread.ForceQueue(nil,
    procedure
    begin
      if FShuttingDown or (FTabs.IndexOf(T) < 0) then
        Exit;
      CloseTab(T);
      if FGrid.Visible then
        RebuildGrid;
    end);
end;

procedure TFormMobile.GridNewClick(Sender: TObject);
begin
  TThread.ForceQueue(nil,
    procedure
    begin
      if FShuttingDown then
        Exit;
      HideTabs;
      NewTab(FSettings.HomeUrl);
      FocusAddress;
    end);
end;

procedure TFormMobile.GridCloseClick(Sender: TObject);
begin
  TThread.ForceQueue(nil,
    procedure
    begin
      if not FShuttingDown then
        HideTabs;
    end);
end;

{ Painéis }

procedure TFormMobile.ShowPanel(APanel: TNecoSidePanel);
var
  P: TNecoSidePanel;
begin
  if APanel = nil then
  begin
    FPanelHost.Visible := False;
    if FPanel <> nil then
      FPanel.Visible := False;
    FPanel := nil;
    if FOverlay = noPanel then
      SetOverlay(noNone);
    Exit;
  end;
  LeaveAddress;
  CloseSheet;
  SetOverlay(noPanel);
  if (APanel = FPanelHistory) and not FPanelHistory.Visible then
    FPanelHistory.Rebuild;
  for P in [TNecoSidePanel(FPanelDownloads), FPanelBookmarks, FPanelSettings, FPanelHistory,
    FPanelShortcuts] do
    P.Visible := P = APanel;
  FPanel := APanel;
  FPanelHost.Visible := True;
  FPanelHost.BringToFront;
end;

procedure TFormMobile.PanelCloseRequest(Sender: TObject);
begin
  ShowPanel(nil);
end;

procedure TFormMobile.DownloadFinished(Sender: TObject; ASuccess: Boolean);
begin
  if ASuccess then
    FStage.Celebrate(True);
end;

procedure TFormMobile.BookmarkOpen(Sender: TObject; const AUrl: string; ANewTab: Boolean);
var
  U: string;
  N: Boolean;
begin
  // Vem do toque numa linha do painel, que fecha: abre depois.
  U := AUrl;
  N := ANewTab;
  TThread.ForceQueue(nil,
    procedure
    begin
      if FShuttingDown then
        Exit;
      ShowPanel(nil);
      if N or (FActive = nil) then
        NewTab(U)
      else
        FActive.Navigate(U);
    end);
end;

procedure TFormMobile.BookmarkDelete(Sender: TObject; const AUrl: string);
var
  U: string;
begin
  U := AUrl;
  TThread.ForceQueue(nil,
    procedure
    begin
      if not FShuttingDown then
        FBookmarks.Remove(U);
    end);
end;

procedure TFormMobile.BookmarkRename(Sender: TObject; const AUrl, ATitle: string);
var
  U, T: string;
begin
  U := AUrl;
  T := ATitle;
  TThread.ForceQueue(nil,
    procedure
    begin
      if not FShuttingDown then
        FBookmarks.Rename(U, T);
    end);
end;

procedure TFormMobile.HistoryClear(Sender: TObject);
begin
  TThread.ForceQueue(nil,
    procedure
    begin
      if FShuttingDown then
        Exit;
      NecoApp.ClearHistory;
      FPanelHistory.Rebuild;
      FStage.Perform(naFlip);
    end);
end;

procedure TFormMobile.SettingsChanged(Sender: TObject; AChange: TNecoSettingsChange);
begin
  // O painel já gravou a escolha em FSettings; o app aplica, grava e avisa as janelas.
  NecoApp.SettingsChanged(AChange);
  if (AChange = scBlocker) and (FActive <> nil) and (FActive.Url <> '') then
    FActive.Engine.Reload;
end;

{ Voltar e teclado físico }

procedure TFormMobile.HandleBack;
begin
  // Do que está mais por cima para o que está mais por baixo.
  if FSettings = nil then
    // O app ainda não iniciou (StartApp): não há nada aberto.
  else if FAddress.IsFocused or (FOverlay = noSuggest) then
    LeaveAddress
  else if FSheet.Visible then
    CloseSheet
  else if FPanelHost.Visible then
    ShowPanel(nil)
  else if FGrid.Visible then
    HideTabs
  else if FFullVideo and (FActive <> nil) then
    FActive.Engine.ExecuteScript('document.exitFullscreen&&document.exitFullscreen()')
  else if (FActive <> nil) and FActive.Engine.CanGoBack then
    FActive.Engine.GoBack
  else
  begin
    // Nada para voltar: o app vai para o fundo, com as abas como estão (como o Chrome).
    {$IFDEF ANDROID}
    NecoAndroidToBack;
    {$ENDIF}
  end;
end;

function TFormMobile.HandleShortcut(AKey: Word; AShift: TShiftState): Boolean;
var
  Act: TProc;
begin
  Act := nil;
  if (ssCtrl in AShift) and not (ssAlt in AShift) then
    case AKey of
      Ord('L'):
        Act := procedure begin FocusAddress; end;
      Ord('T'):
        Act := procedure begin NewTab(FSettings.HomeUrl); FocusAddress; end;
      Ord('W'):
        Act := procedure begin if FActive <> nil then CloseTab(FActive); end;
      Ord('R'):
        Act := procedure begin ReloadClick(nil); end;
      Ord('D'):
        Act := procedure begin ToggleBookmark; end;
      Ord('H'):
        Act := procedure begin ShowPanel(FPanelHistory); end;
      Ord('J'):
        Act := procedure begin ShowPanel(FPanelDownloads); end;
      vkTab:
        if ssShift in AShift then
          Act := procedure begin SwitchTab(-1); end
        else
          Act := procedure begin SwitchTab(1); end;
    end
  else if (ssAlt in AShift) and (AKey = vkLeft) then
    Act := procedure begin if FActive <> nil then FActive.Engine.GoBack; end
  else if (ssAlt in AShift) and (AKey = vkRight) then
    Act := procedure begin ForwardClick(nil); end
  else if AShift * [ssCtrl, ssAlt] = [] then
    case AKey of
      vkF5:
        Act := procedure begin ReloadClick(nil); end;
      vkF1:
        Act := procedure begin ShowPanel(FPanelShortcuts); end;
      vkEscape:
        if FOverlay <> noNone then
          Act := procedure begin HandleBack; end;
    end;
  Result := Assigned(Act);
  if Result then
    TThread.ForceQueue(nil,
      procedure
      begin
        if not FShuttingDown then
          Act();
      end);
end;

procedure TFormMobile.KeyDown(var Key: Word; var KeyChar: WideChar; Shift: TShiftState);
begin
  if (Key <> 0) and HandleShortcut(Key, Shift) then
  begin
    Key := 0;
    KeyChar := #0;
    Exit;
  end;
  inherited;
end;

procedure TFormMobile.KeyUp(var Key: Word; var KeyChar: WideChar; Shift: TShiftState);
begin
  // Botão voltar com o foco no FMX. Sem zerar a tecla, o FMX fecha o app.
  if Key = vkHardwareBack then
  begin
    Key := 0;
    HandleBack;
    Exit;
  end;
  inherited;
end;

{ Avisos do app (INecoWindow) }

procedure TFormMobile.AppSettingsChanged(AChange: TNecoSettingsChange);
var
  T: TNecoTab;
begin
  if FShuttingDown then
    Exit;
  case AChange of
    scTheme:
      begin
        ApplyTheme;
        for T in FTabs do
          T.Engine.SetDarkMode(FSettings.Theme = ntDark);
      end;
    scBlocker:
      UpdateShield;
    scAutofill:
      for T in FTabs do
        T.Engine.SetAutofill(FSettings.FormAutofill, FSettings.SavePasswords);
    scNeco:
      begin
        FStage.SetShown(FSettings.NecoShown);
        FStage.Character := NecoCurrentCharacter;
        Invalidate;
      end;
  end;
  FPanelSettings.Refresh;
end;

procedure TFormMobile.AppBookmarksChanged;
begin
  if FShuttingDown then
    Exit;
  FPanelBookmarks.Rebuild;
  UpdateStar;
end;

procedure TFormMobile.AppFaviconsChanged;
begin
  if not FShuttingDown then
    FPanelBookmarks.Rebuild;
end;

procedure TFormMobile.AppHistoryChanged;
begin
  if not FShuttingDown and FPanelHistory.Visible then
    FPanelHistory.Rebuild;
end;

procedure TFormMobile.AppUpdateChanged(ANew: Boolean);
begin
  // No celular a atualização é pelo APK (etapa 8).
end;

procedure TFormMobile.AppMemoryReport(const AReport: TNecoMemoryReport);
begin
  // Sem medidor na tela do celular.
end;

function TFormMobile.AppIsMinimized: Boolean;
begin
  // Sem medidor na tela do celular: para o app, é como se ninguém olhasse o número.
  Result := True;
end;

function TFormMobile.AppSessionWindow(out AWin: TNecoSessionWindow): Boolean;
var
  T: TNecoTab;
begin
  AWin := Default(TNecoSessionWindow);
  for T in FTabs do
    if (T.Url <> '') and not SameText(T.Url, 'about:blank') then
    begin
      if T = FActive then
        AWin.Active := Length(AWin.Urls);
      AWin.Urls := AWin.Urls + [T.Url];
    end;
  Result := Length(AWin.Urls) > 0;
end;

procedure TFormMobile.AppClose;
begin
  TThread.ForceQueue(nil,
    procedure
    begin
      Close;
    end);
end;

procedure TFormMobile.AppOpenUrl(const AUrl: string);
begin
  if not FShuttingDown then
    NewTab(AUrl);
end;

end.
