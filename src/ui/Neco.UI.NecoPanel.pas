unit Neco.UI.NecoPanel;

{ Painel da Neco: tudo o que ela sabe fazer, para escolher e mandar fazer agora.

  No lugar da lista comprida do menu do botão direito:
  - prévia no topo: a animação do item sob o mouse toca ali, antes de clicar;
  - busca que ignora acentos e acha também pelo nome técnico da animação (Enter faz o
    primeiro resultado, Esc limpa);
  - seções que abrem e fecham (com contagem): Recentes, Pedidos rápidos, Com as abas, as
    aparições e as animações soltas, divididas pelos grupos que a personagem declara;
  - "Surpresa" no cabeçalho: uma ação qualquer (nunca uma das que mexem nas abas).
  As seções fechadas e os recentes valem para todas as janelas (até fechar o navegador).

  O painel não faz nada sozinho: diz ao form o que foi escolhido (OnRun). As ações com as
  abas são do navegador, que as descreve aqui (SetTabActions). Refazer a lista libera as
  linhas, então quem refaz a partir de um clique numa linha adia (regra 5.3). }

interface

uses
  System.SysUtils, System.Classes, System.Types, System.UITypes,
  FMX.Types, FMX.Controls, FMX.Graphics, FMX.Objects, FMX.Layouts, FMX.StdCtrls, FMX.Edit,
  Neco.UI.Theme, Neco.UI.SidePanel, Neco.Mascot.Acts, Neco.Mascot.Sprite,
  Neco.Mascot.Character;

type
  TNecoCatalogKind = (ckMenu, ckTab, ckEvent, ckAnim);

  TNecoCatalogItem = record
    Kind: TNecoCatalogKind;
    Index: Integer;       // ckMenu/ckTab/ckEvent: posição na lista de origem
    Name: string;         // ckAnim: nome da animação
    Caption: string;
    Detail: string;       // texto apagado à direita
    Icon: string;
    Preview: string;      // animação da prévia ('' = PreviewAct)
    PreviewAct: TNecoAct;
    Section: string;
    CharId: string;       // de que personagem é (os recentes guardam)
    Key: string;          // texto da busca, sem acentos
  end;

  /// Uma ação com as abas, descrita pelo navegador.
  TNecoTabActionDef = record
    Caption: string;
    Detail: string;
    Icon: string;
    Preview: TNecoAct;
  end;

  TNecoCatalogRunEvent = procedure(Sender: TObject; const AItem: TNecoCatalogItem) of object;

  TNecoActionsPanel = class(TNecoSidePanel)
  private
    FPreviewBox: TRectangle;
    FPreview: TNecoSprite;
    FPreviewText: TLabel;
    FSearchBox: TRectangle;
    FSearch: TEdit;
    FBtnSurprise: TNecoIconButton;
    FTabActions: TArray<TNecoTabActionDef>;
    FItems: TArray<TNecoCatalogItem>;   // os itens das linhas montadas (Tag da linha)
    FFirst: Integer;                    // primeiro item visível (Enter na busca), -1 = nenhum
    FOnRun: TNecoCatalogRunEvent;
    procedure Collect(out AAll: TArray<TNecoCatalogItem>);
    procedure AddTitle(const AText: string);
    procedure AddSection(const ASection: string; ACount: Integer; AOpen: Boolean);
    procedure AddItem(const AItem: TNecoCatalogItem);
    procedure ShowPreview(const AItem: TNecoCatalogItem);
    procedure Run(const AItem: TNecoCatalogItem);
    procedure QueueRebuild;
    procedure RowClick(Sender: TObject);
    procedure RowHover(Sender: TObject);
    procedure SectionClick(Sender: TObject);
    procedure SearchChange(Sender: TObject);
    procedure SearchEnter(Sender: TObject);
    procedure SearchExit(Sender: TObject);
    procedure SearchKeyDown(Sender: TObject; var Key: Word; var KeyChar: WideChar;
      Shift: TShiftState);
    procedure SurpriseClick(Sender: TObject);
    procedure StyleRow(ARow: TRectangle);
  public
    constructor Create(AOwner: TComponent); override;
    /// As ações com as abas (na ordem do TabPrank do form).
    procedure SetTabActions(const AActions: array of TNecoTabActionDef);
    /// Refaz a lista (personagem trocada, painel aberto, busca mudou).
    procedure Rebuild;
    procedure Restyle; override;
    procedure FocusSearch;
    property OnRun: TNecoCatalogRunEvent read FOnRun write FOnRun;
  end;

implementation

uses
  System.Math, System.StrUtils, System.Generics.Collections, Neco.Mascot.Config;

const
  CRecentMax = 6;
  CRowHeight = 34;
  CSecRecent = 'Recentes';
  CSecMenu = 'Pedidos rápidos';
  CSecTabs = 'Com as abas';
  CEventPrefix = 'Aparições · ';
  CAnimPrefix = 'Animações · ';

var
  // Valem para todas as janelas enquanto o navegador estiver aberto.
  GRecent: TArray<TNecoCatalogItem>;
  GToggled: TList<string>; // seções que o usuário abriu ou fechou (o contrário do padrão)

function Fold(const S: string): string;
const
  CFrom = 'áàâãäéèêëíìîïóòôõöúùûüçñ';
  CTo   = 'aaaaaeeeeiiiiooooouuuucn';
var
  I, P: Integer;
begin
  Result := LowerCase(S);
  for I := 1 to Length(Result) do
  begin
    P := Pos(Result[I], CFrom);
    if P > 0 then
      Result[I] := CTo[P];
  end;
end;

function SameItem(const A, B: TNecoCatalogItem): Boolean;
begin
  Result := (A.Kind = B.Kind) and (A.Index = B.Index) and (A.Name = B.Name) and
    (A.CharId = B.CharId);
end;

function SectionOpen(const ASection: string): Boolean;
begin
  // Padrão: as animações soltas começam fechadas (são muitas, e a busca acha qualquer uma).
  Result := not ASection.StartsWith(CAnimPrefix);
  if GToggled.Contains(ASection) then
    Result := not Result;
end;

{ TNecoActionsPanel }

constructor TNecoActionsPanel.Create(AOwner: TComponent);
var
  Lupa: TPath;
begin
  CreatePanel(AOwner, 'Neco', 'Nada com esse nome. Tente "fogo", "dança" ou "aba".', naLookback);
  FFirst := -1;
  FBtnSurprise := AddHeaderButton(ICO_DADO, 'Surpresa: ela faz uma ação qualquer', SurpriseClick);

  // Prévia: a animação do item sob o mouse.
  FPreviewBox := TRectangle.Create(Self);
  FPreviewBox.Parent := Self;
  FPreviewBox.Position.Y := 100;
  FPreviewBox.Align := TAlignLayout.Top;
  FPreviewBox.Height := 150;
  FPreviewBox.Margins.Rect := TRectF.Create(14, 0, 12, 8);
  FPreviewBox.XRadius := 10;
  FPreviewBox.YRadius := 10;
  FPreviewBox.Stroke.Thickness := 1;
  FPreviewBox.HitTest := False;
  FPreviewBox.ClipChildren := True;
  FPreviewText := NecoNewLabel(Self, FPreviewBox, '', 12);
  FPreviewText.Align := TAlignLayout.Bottom;
  FPreviewText.Height := 24;
  FPreviewText.TextSettings.HorzAlign := TTextAlign.Center;
  FPreview := TNecoSprite.Create(Self);
  FPreview.Parent := FPreviewBox;
  FPreview.Align := TAlignLayout.Client;
  FPreview.Margins.Rect := TRectF.Create(8, 8, 8, 0);
  FPreview.Scale := 2;
  FPreview.Fit := True;
  FPreview.Act := naShowcase;
  FPreviewText.Text := 'Passe o mouse numa ação para ver aqui';

  FSearchBox := TRectangle.Create(Self);
  FSearchBox.Parent := Self;
  FSearchBox.Position.Y := 200;
  FSearchBox.Align := TAlignLayout.Top;
  FSearchBox.Height := 34;
  FSearchBox.Margins.Rect := TRectF.Create(14, 0, 12, 8);
  FSearchBox.XRadius := 17;
  FSearchBox.YRadius := 17;
  FSearchBox.Stroke.Thickness := 1;
  FSearchBox.HitTest := False;
  Lupa := NecoNewIcon(Self, FSearchBox, ICO_LUPA, 14, Palette.TextMuted);
  Lupa.Align := TAlignLayout.Left;
  Lupa.Margins.Rect := TRectF.Create(12, 9, 8, 9);
  Lupa.Width := 16;
  FSearch := TEdit.Create(Self);
  FSearch.Parent := FSearchBox;
  FSearch.Align := TAlignLayout.Client;
  FSearch.Margins.Right := 10;
  FSearch.StyleLookup := 'transparentedit';
  FSearch.StyledSettings := [];
  FSearch.TextSettings.Font.Size := 13;
  FSearch.TextPrompt := 'Buscar (Enter faz o primeiro)';
  FSearch.OnChangeTracking := SearchChange;
  FSearch.OnEnter := SearchEnter;
  FSearch.OnExit := SearchExit;
  FSearch.OnKeyDown := SearchKeyDown;
  Restyle;
end;

procedure TNecoActionsPanel.SetTabActions(const AActions: array of TNecoTabActionDef);
var
  I: Integer;
begin
  SetLength(FTabActions, Length(AActions));
  for I := 0 to High(AActions) do
    FTabActions[I] := AActions[I];
end;

procedure TNecoActionsPanel.Collect(out AAll: TArray<TNecoCatalogItem>);
var
  C: TNecoCharacter;
  It: TNecoCatalogItem;
  M: TNecoMenuItem;
  E: TNecoEventDef;
  I: Integer;
  N: string;

  procedure Put;
  begin
    It.CharId := C.Id;
    It.Key := Fold(It.Caption + ' ' + It.Detail + ' ' + It.Name + ' ' + It.Section);
    AAll := AAll + [It];
  end;

begin
  AAll := nil;
  C := NecoCurrentCharacter;
  if C = nil then
    Exit;
  for I := 0 to C.MenuCount - 1 do
  begin
    M := C.Menu(I);
    It := Default(TNecoCatalogItem);
    It.Kind := ckMenu;
    It.Index := I;
    It.Caption := M.Caption;
    if M.Icon = 'lua' then
      It.Icon := ICO_LUA
    else
      It.Icon := ICO_ESTRELA;
    It.PreviewAct := naShowcase;
    It.Section := CSecMenu;
    Put;
  end;
  for I := 0 to High(FTabActions) do
  begin
    It := Default(TNecoCatalogItem);
    It.Kind := ckTab;
    It.Index := I;
    It.Caption := FTabActions[I].Caption;
    It.Detail := FTabActions[I].Detail;
    It.Icon := FTabActions[I].Icon;
    It.PreviewAct := FTabActions[I].Preview;
    It.Section := CSecTabs;
    Put;
  end;
  for I := 0 to C.EventCount - 1 do
  begin
    E := C.EventDef(I);
    It := Default(TNecoCatalogItem);
    It.Kind := ckEvent;
    It.Index := I;
    It.Caption := E.Caption;
    It.Icon := ICO_ESTRELA;
    It.Preview := E.Preview;
    It.PreviewAct := naIdle;
    if E.Group <> '' then
      It.Section := CEventPrefix + E.Group
    else
      It.Section := CEventPrefix + 'Outras';
    if not C.EventReady(I) then
      It.Detail := 'falta a visita';
    Put;
  end;
  for N in C.AnimNames do
  begin
    It := Default(TNecoCatalogItem);
    It.Kind := ckAnim;
    It.Index := -1;
    It.Name := N;
    It.Caption := C.AnimLabel(N);
    It.Detail := N;
    It.Icon := ICO_SETA;
    It.Preview := N;
    It.Section := CAnimPrefix + C.AnimGroup(N);
    Put;
  end;
end;

procedure TNecoActionsPanel.Rebuild;
var
  All, Rec: TArray<TNecoCatalogItem>;
  Sections: TArray<string>;
  It: TNecoCatalogItem;
  Q, S, Title, LastTitle, Id: string;
  Searching, Open: Boolean;
  I, Count: Integer;

  function Matches(const AItem: TNecoCatalogItem): Boolean;
  var
    W: string;
  begin
    // Todas as palavras da busca, em qualquer ordem.
    for W in Q.Split([' '], TStringSplitOptions.ExcludeEmpty) do
      if Pos(W, AItem.Key) = 0 then
        Exit(False);
    Result := True;
  end;

begin
  Collect(All);
  Q := Fold(Trim(FSearch.Text));
  Searching := Q <> '';
  FItems := nil;
  FFirst := -1;
  Id := NecoCharacterId;

  // Seções na ordem: recentes, pedidos, abas, aparições (grupos), animações (grupos).
  Sections := [CSecRecent, CSecMenu, CSecTabs];
  for It in All do
    if (It.Kind = ckEvent) and (IndexStr(It.Section, Sections) < 0) then
      Sections := Sections + [It.Section];
  for It in All do
    if (It.Kind = ckAnim) and (IndexStr(It.Section, Sections) < 0) then
      Sections := Sections + [It.Section];

  // Recentes desta personagem (a busca já procura em tudo).
  Rec := nil;
  if not Searching then
    for It in GRecent do
      for I := 0 to High(All) do
        if SameItem(It, All[I]) then
        begin
          Rec := Rec + [All[I]];
          Rec[High(Rec)].Section := CSecRecent;
          Break;
        end;

  List.BeginUpdate;
  try
    ClearRows;
    LastTitle := '';
    for S in Sections do
    begin
      Count := 0;
      if S = CSecRecent then
        Count := Length(Rec)
      else
        for It in All do
          if (It.Section = S) and (not Searching or Matches(It)) then
            Inc(Count);
      if Count = 0 then
        Continue;
      // Título acima dos grupos de aparições e de animações.
      Title := '';
      if S.StartsWith(CEventPrefix) then
        Title := 'APARIÇÕES'
      else if S.StartsWith(CAnimPrefix) then
        Title := 'ANIMAÇÕES SOLTAS';
      if (Title <> '') and (Title <> LastTitle) then
        AddTitle(Title);
      LastTitle := Title;
      Open := Searching or SectionOpen(S);
      AddSection(S, Count, Open);
      if not Open then
        Continue;
      if S = CSecRecent then
        for It in Rec do
          AddItem(It)
      else
        for It in All do
          if (It.Section = S) and (not Searching or Matches(It)) then
            AddItem(It);
    end;
  finally
    List.EndUpdate;
  end;
  if Searching then
    EmptyText := 'Nada com "' + Trim(FSearch.Text) + '". Tente "fogo", "dança" ou "aba".'
  else
    EmptyText := 'A Neco não está aqui (sem sprites).';
end;

procedure TNecoActionsPanel.AddTitle(const AText: string);
var
  L: TLabel;
begin
  L := NecoNewLabel(Self, nil, AText, 11, Palette.TextMuted);
  L.Height := 30;
  L.Margins.Rect := TRectF.Create(10, 10, 0, 0);
  L.TextSettings.Font.Style := [TFontStyle.fsBold];
  L.HitTest := False;
  AppendRow(L);
end;

procedure TNecoActionsPanel.AddSection(const ASection: string; ACount: Integer; AOpen: Boolean);
var
  R: TRectangle;
  Ico: TPath;
  L, N: TLabel;
  T: string;
begin
  R := TRectangle.Create(Self);
  R.Height := 30;
  R.Margins.Rect := TRectF.Create(0, 2, 4, 0);
  R.XRadius := 6;
  R.YRadius := 6;
  R.Stroke.Kind := TBrushKind.None;
  R.Fill.Kind := TBrushKind.Solid;
  R.Fill.Color := TAlphaColors.Null;
  R.HitTest := True;
  R.Cursor := crHandPoint;
  R.TagString := ASection;
  R.OnClick := SectionClick;
  R.OnMouseEnter := RowHover;
  R.OnMouseLeave := RowHover;
  if AOpen then
    Ico := NecoNewIcon(Self, R, ICO_SETA_BAIXO, 14, Palette.TextMuted)
  else
    Ico := NecoNewIcon(Self, R, ICO_CHEVRONS, 14, Palette.TextMuted);
  Ico.Align := TAlignLayout.Left;
  Ico.Width := 14;
  Ico.Margins.Rect := TRectF.Create(8, 8, 6, 8);
  Ico.HitTest := False;
  N := NecoNewLabel(Self, R, IntToStr(ACount), 11, Palette.TextMuted);
  N.Align := TAlignLayout.Right;
  N.Width := 40;
  N.Margins.Right := 10;
  N.TextSettings.HorzAlign := TTextAlign.Trailing;
  N.HitTest := False;
  T := ASection;
  if T.StartsWith(CEventPrefix) then
    T := T.Substring(Length(CEventPrefix))
  else if T.StartsWith(CAnimPrefix) then
    T := T.Substring(Length(CAnimPrefix));
  L := NecoNewLabel(Self, R, T, 13, Palette.Text);
  L.Align := TAlignLayout.Client;
  L.TextSettings.Font.Style := [TFontStyle.fsBold];
  L.HitTest := False;
  AppendRow(R);
end;

procedure TNecoActionsPanel.AddItem(const AItem: TNecoCatalogItem);
var
  R: TRectangle;
  Ico: TPath;
  L: TLabel;
begin
  FItems := FItems + [AItem];
  if FFirst < 0 then
    FFirst := High(FItems);
  R := TRectangle.Create(Self);
  R.Height := CRowHeight;
  R.Margins.Rect := TRectF.Create(14, 0, 4, 1);
  R.XRadius := 8;
  R.YRadius := 8;
  R.Stroke.Kind := TBrushKind.None;
  R.Fill.Kind := TBrushKind.Solid;
  R.HitTest := True;
  R.Cursor := crHandPoint;
  R.Tag := High(FItems);
  R.OnClick := RowClick;
  R.OnMouseEnter := RowHover;
  R.OnMouseLeave := RowHover;

  Ico := NecoNewIcon(Self, R, AItem.Icon, 16, Palette.TextMuted);
  Ico.Align := TAlignLayout.Left;
  Ico.Width := 16;
  Ico.Margins.Rect := TRectF.Create(10, 9, 10, 9);
  Ico.HitTest := False;
  if AItem.Detail <> '' then
  begin
    L := NecoNewLabel(Self, R, AItem.Detail, 11, Palette.TextMuted);
    L.Align := TAlignLayout.Right;
    L.Width := 92;
    L.Margins.Right := 10;
    L.TextSettings.HorzAlign := TTextAlign.Trailing;
    L.HitTest := False;
  end;
  L := NecoNewLabel(Self, R, AItem.Caption, 13, Palette.Text);
  L.Align := TAlignLayout.Client;
  L.HitTest := False;
  StyleRow(R);
  AppendRow(R);
end;

procedure TNecoActionsPanel.StyleRow(ARow: TRectangle);
begin
  if ARow.IsMouseOver then
    ARow.Fill.Color := Palette.Hover
  else
    ARow.Fill.Color := TAlphaColors.Null;
end;

procedure TNecoActionsPanel.ShowPreview(const AItem: TNecoCatalogItem);
var
  C: TNecoCharacter;
  A: string;
begin
  A := AItem.Preview;
  if A = '' then
  begin
    C := NecoCurrentCharacter;
    if C <> nil then
      A := C.AnimFor(AItem.PreviewAct);
  end;
  if A <> '' then
    FPreview.AnimName := A
  else
    FPreview.Act := naShowcase;
  FPreviewText.Text := AItem.Caption;
end;

procedure TNecoActionsPanel.Run(const AItem: TNecoCatalogItem);
var
  I: Integer;
begin
  // Recentes: o mais novo em cima, sem repetir.
  for I := High(GRecent) downto 0 do
    if SameItem(GRecent[I], AItem) then
      Delete(GRecent, I, 1);
  Insert(AItem, GRecent, 0);
  if Length(GRecent) > CRecentMax then
    SetLength(GRecent, CRecentMax);
  if Assigned(FOnRun) then
    FOnRun(Self, AItem);
  if Trim(FSearch.Text) = '' then
    QueueRebuild;
end;

procedure TNecoActionsPanel.QueueRebuild;
begin
  // Pedido de dentro do clique numa linha: refazer libera a linha (regra 5.3).
  TThread.ForceQueue(nil,
    procedure
    begin
      Rebuild;
    end);
end;

procedure TNecoActionsPanel.RowClick(Sender: TObject);
var
  K: Integer;
begin
  K := TControl(Sender).Tag;
  if (K >= 0) and (K <= High(FItems)) then
    Run(FItems[K]);
end;

procedure TNecoActionsPanel.RowHover(Sender: TObject);
var
  R: TRectangle;
  K: Integer;
begin
  R := TRectangle(Sender);
  StyleRow(R);
  if not R.IsMouseOver or (R.TagString <> '') then
    Exit;
  K := R.Tag;
  if (K >= 0) and (K <= High(FItems)) then
    ShowPreview(FItems[K]);
end;

procedure TNecoActionsPanel.SectionClick(Sender: TObject);
var
  S: string;
begin
  if Trim(FSearch.Text) <> '' then
    Exit; // buscando, tudo fica aberto
  S := TFmxObject(Sender).TagString;
  if GToggled.Contains(S) then
    GToggled.Remove(S)
  else
    GToggled.Add(S);
  QueueRebuild;
end;

procedure TNecoActionsPanel.SearchChange(Sender: TObject);
begin
  // O campo de busca não está nas linhas: refazer a lista aqui não o libera.
  Rebuild;
end;

procedure TNecoActionsPanel.SearchEnter(Sender: TObject);
begin
  FSearchBox.Stroke.Color := Palette.Focus;
end;

procedure TNecoActionsPanel.SearchExit(Sender: TObject);
begin
  FSearchBox.Stroke.Color := Palette.FieldBorder;
end;

procedure TNecoActionsPanel.SearchKeyDown(Sender: TObject; var Key: Word; var KeyChar: WideChar;
  Shift: TShiftState);
begin
  if Key = vkReturn then
  begin
    Key := 0;
    if (FFirst >= 0) and (FFirst <= High(FItems)) then
    begin
      ShowPreview(FItems[FFirst]);
      Run(FItems[FFirst]);
    end;
  end
  else if (Key = vkEscape) and (FSearch.Text <> '') then
  begin
    Key := 0;
    FSearch.Text := '';
    Rebuild;
  end;
end;

procedure TNecoActionsPanel.SurpriseClick(Sender: TObject);
var
  All, Pool: TArray<TNecoCatalogItem>;
  It: TNecoCatalogItem;
begin
  // Qualquer coisa, menos mexer nas abas (o laser fecha uma).
  Collect(All);
  Pool := nil;
  for It in All do
    if (It.Kind <> ckTab) and (It.Detail <> 'falta a visita') then
      Pool := Pool + [It];
  if Length(Pool) = 0 then
    Exit;
  It := Pool[Random(Length(Pool))];
  ShowPreview(It);
  Run(It);
end;

procedure TNecoActionsPanel.FocusSearch;
begin
  FSearch.SetFocus;
  FSearch.SelectAll;
end;

procedure TNecoActionsPanel.Restyle;
begin
  inherited;
  if FSearchBox = nil then
    Exit;
  FBtnSurprise.Restyle;
  FPreviewBox.Fill.Color := Palette.Field;
  FPreviewBox.Stroke.Color := Palette.FieldBorder;
  FPreviewText.TextSettings.FontColor := Palette.TextMuted;
  FSearchBox.Fill.Color := Palette.Field;
  if FSearch.IsFocused then
    FSearchBox.Stroke.Color := Palette.Focus
  else
    FSearchBox.Stroke.Color := Palette.FieldBorder;
  FSearch.TextSettings.FontColor := Palette.Text;
  // As cores das linhas vêm do tema na montagem.
  Rebuild;
end;

initialization
  GToggled := TList<string>.Create;

finalization
  GToggled.Free;

end.
