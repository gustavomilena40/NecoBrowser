unit Neco.UI.ErrorView;

{ Página de erro do NecoBrowser: site não encontrado, sem internet, tempo esgotado,
  conexão recusada, ou falha do próprio motor.

  É FMX, por cima da área da página. Por causa do "espaço aéreo" (a página é uma janela
  nativa por cima do FMX), o form esconde o motor da aba enquanto esta tela aparece.
  Não mexe no histórico do motor: Voltar continua funcionando normalmente.

  A Neco muda com o caso: tombo (endereço não existe) ou maca (rede com problema).
  Sem internet, no lugar da maca vem um joguinho: a Neco corre e pula as bolinhas de gato
  (espaço, seta para cima ou clique). }

interface

uses
  System.SysUtils, System.Classes, System.Types, System.UITypes, System.Diagnostics,
  System.Generics.Collections,
  FMX.Types, FMX.Controls, FMX.Graphics, FMX.Objects, FMX.Layouts, FMX.StdCtrls,
  Neco.Engine.Intf, Neco.UI.Theme, Neco.Mascot.Anim, Neco.Mascot.Acts, Neco.Mascot.Sprite;

type
  TNecoRunState = (rsIdle, rsPlay, rsOver);

  /// O jogo da página sem internet: a Neco corre sozinha e pula as bolinhas de gato.
  TNecoRunGame = class(TControl)
  private
    FTimer: TTimer;
    FClock: TStopwatch;
    FLastMs: Int64;
    FState: TNecoRunState;
    FBody: TNecoPlayer;       // a Neco (corre, pula, cai)
    FBall: TNecoPlayer;       // as bolinhas (todas no mesmo passo)
    FY, FVY: Single;          // altura do pulo (0 = no chão) e velocidade
    FSpeed, FDist, FNext: Single;
    FBalls: TList<Single>;    // x de cada bolinha
    FBest: Integer;
    FOverMs: Double;
    procedure Tick(Sender: TObject);
    procedure SetBody(AAct: TNecoAct);
    procedure DrawAnim(const P: TNecoPlayer; AFootX, AFootY, AScale: Single);
    function Ground: Single;
  protected
    procedure Paint; override;
    procedure MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Single); override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    /// Espaço/clique: começa, pula ou recomeça.
    procedure Jump;
    /// Volta para a tela de "clique para jogar".
    procedure Reset;
    /// Liga/desliga o tique (só anda com a tela visível).
    procedure SetRunning(AValue: Boolean);
  end;

  TNecoErrorView = class(TRectangle)
  private
    FColumn: TLayout;
    FSprite: TNecoSprite;
    FGame: TNecoRunGame;
    FTitle: TLabel;
    FText: TLabel;
    FButtonRow: TLayout;
    FBtnRetry: TNecoIconButton;
    FOnRetry: TNotifyEvent;
    FOnCloseGame: TNotifyEvent;
    FGameOnly: Boolean;
    procedure RetryClick(Sender: TObject);
  protected
    procedure Resize; override;
  public
    /// Ajusta a coluna ao espaço (o celular é mais estreito que a coluna do Windows).
    procedure FitColumn;
    constructor Create(AOwner: TComponent); override;
    /// Prepara o texto e a Neco. AEngineMessage <> '' = falha do motor (não da rede).
    procedure Prepare(AError: TNecoNavError; const AUrl, AEngineMessage: string);
    procedure Restyle;
    /// Tecla com a tela de erro na frente: True se o jogo usou (espaço, seta para cima).
    function GameKey(AKey: Word; AKeyChar: WideChar): Boolean;
    property OnRetry: TNotifyEvent read FOnRetry write FOnRetry;
    /// Só o jogo, aberto pelo menu da Neco (não é erro): o botão volta para a página.
    procedure PrepareGame;
    property GameOnly: Boolean read FGameOnly;
    property OnCloseGame: TNotifyEvent read FOnCloseGame write FOnCloseGame;
  end;

implementation

uses
  System.Math, Neco.Core.Url, Neco.Mascot.Config, Neco.Mascot.Character;


function Darken(AColor: TAlphaColor; AFactor: Single): TAlphaColor;
var
  C: TAlphaColorRec;
begin
  C.Color := AColor;
  C.R := Round(C.R * AFactor);
  C.G := Round(C.G * AFactor);
  C.B := Round(C.B * AFactor);
  Result := C.Color;
end;

{ TNecoErrorView }

constructor TNecoErrorView.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  Stroke.Kind := TBrushKind.None;
  Fill.Kind := TBrushKind.Solid;
  HitTest := True; // não deixa o clique passar para trás

  FColumn := TLayout.Create(Self);
  FColumn.Parent := Self;
  FColumn.Align := TAlignLayout.Center;
  FColumn.Width := 520;
  FColumn.Height := 380;

  FSprite := TNecoSprite.Create(Self);
  FSprite.Parent := FColumn;
  // Posições fixas na coluna (Align=Top entre irmãos ordenou errado aqui).
  FSprite.SetBounds(0, 0, 520, 170);
  FGame := TNecoRunGame.Create(Self);
  FGame.Parent := FColumn;
  FGame.SetBounds(0, 0, 520, 170);
  FGame.Visible := False;

  FTitle := NecoNewLabel(Self, FColumn, '', 22);
  FTitle.SetBounds(0, 188, 520, 34);
  FTitle.TextSettings.HorzAlign := TTextAlign.Center;
  FTitle.TextSettings.Font.Style := [TFontStyle.fsBold];

  FText := NecoNewLabel(Self, FColumn, '', 14);
  FText.SetBounds(0, 230, 520, 64);
  FText.TextSettings.WordWrap := True;
  FText.TextSettings.HorzAlign := TTextAlign.Center;
  FText.TextSettings.VertAlign := TTextAlign.Leading;

  FButtonRow := TLayout.Create(Self);
  FButtonRow.Parent := FColumn;
  FButtonRow.SetBounds(0, 304, 520, 40);
  FBtnRetry := NecoNewButton(Self, FButtonRow, ICO_SINCRONIZAR, 'Tentar abrir o endereço de novo (F5)',
    RetryClick);
  FBtnRetry.CaptionText := 'Tentar de novo';
  FBtnRetry.Align := TAlignLayout.Center;
  FBtnRetry.Width := 170;
  FBtnRetry.Height := 38;
  FBtnRetry.XRadius := 19;
  FBtnRetry.YRadius := 19;
  FBtnRetry.IconSize := 16;
  FBtnRetry.Cursor := crHandPoint;
  Restyle;
end;

procedure TNecoErrorView.FitColumn;
const
  CMaxWidth = 520;
  CFullHeight = 380;
var
  W, SH, TH, Y: Single;
begin
  // Com espaço (janela do Windows), a coluna é a de sempre: 520 x 380. No celular ela
  // estreita (o texto quebra em mais linhas) e, deitado, a Neco encolhe.
  if (Width <= 0) or (Height <= 0) then
    Exit;
  W := Min(CMaxWidth, Width - 32);
  if W < CMaxWidth then
    TH := 90
  else
    TH := 64;
  SH := EnsureRange(Height - (CFullHeight - 170) - (TH - 64) - 16, 60, 170);
  FSprite.SetBounds(0, 0, W, SH);
  FGame.SetBounds(0, 0, W, SH);
  Y := SH + 18;
  FTitle.SetBounds(0, Y, W, 34);
  Y := Y + 42;
  FText.SetBounds(0, Y, W, TH);
  Y := Y + TH + 10;
  FButtonRow.SetBounds(0, Y, W, 40);
  FColumn.Width := W;
  // A folga de baixo mantém a coluna cheia com os mesmos 380 de antes.
  FColumn.Height := Y + 76;
end;

procedure TNecoErrorView.Resize;
begin
  inherited;
  FitColumn;
end;

procedure TNecoErrorView.Prepare(AError: TNecoNavError; const AUrl, AEngineMessage: string);
var
  Host, T, M: string;
  A: TNecoAct;
  Game: Boolean;
begin
  FGameOnly := False;
  FBtnRetry.CaptionText := 'Tentar de novo';
  Host := NecoExtractHost(AUrl);
  if Host = '' then
    Host := AUrl;
  if AEngineMessage <> '' then
  begin
    A := naOffline;
    T := 'A página não conseguiu abrir';
    M := AEngineMessage;
  end
  else
    case AError of
      neNotFound:
        begin
          A := naNotFound;
          T := 'A Neco tropeçou no endereço';
          M := Format('Não achamos o site %s. Confira se o endereço está escrito certo ' +
            '(ou se a internet está funcionando).', [Host]);
        end;
      neOffline:
        begin
          A := naOffline;
          T := 'Sem internet';
          {$IFDEF ANDROID}
          M := 'A Neco foi parar na maca: o aparelho parece estar sem conexão. ' +
            'Confira o Wi-Fi ou os dados móveis e tente de novo.';
          {$ELSE}
          M := 'A Neco foi parar na maca: este computador parece estar sem conexão. ' +
            'Confira o Wi-Fi ou o cabo e tente de novo.';
          {$ENDIF}
        end;
      neCertificate:
        begin
          // Só no celular: no Windows o motor mostra a página dele.
          A := naOffline;
          T := 'Conexão não é segura';
          M := Format('O certificado de %s não é válido. A Neco não abriu a página para ' +
            'proteger seus dados.', [Host]);
        end;
      neTimeout:
        begin
          A := naOffline;
          T := 'O site demorou demais';
          M := Format('%s não respondeu a tempo. Pode ser o site ou a sua rede; ' +
            'tente de novo daqui a pouco.', [Host]);
        end;
    else
      A := naOffline;
      T := 'Não foi possível conectar';
      M := Format('%s recusou ou derrubou a conexão. Tente de novo daqui a pouco.', [Host]);
    end;
  // Sem internet: o jogo no lugar da maca.
  Game := (AEngineMessage = '') and (AError = neOffline);
  if Game then
    M := M + ' Enquanto isso: espaço ou clique para correr com a Neco.';
  FGame.Visible := Game;
  FSprite.Visible := not Game;
  if Game then
    FGame.Reset;
  FGame.SetRunning(Game);
  FTitle.Text := T;
  FText.Text := M;
  // A maca é larga: escala 2. O tombo é pequeno: escala 3.
  if A = naNotFound then
    FSprite.Scale := 3
  else
    FSprite.Scale := 2;
  FSprite.Act := A;
end;

procedure TNecoErrorView.PrepareGame;
begin
  FGameOnly := True;
  FTitle.Text := 'Corrida da Neco';
  FText.Text := 'Pule as bolinhas de gato com espaço, seta para cima ou clique. ' +
    'Esc volta para a página.';
  FBtnRetry.CaptionText := 'Voltar para a página';
  FSprite.Visible := False;
  FGame.Visible := True;
  FGame.Reset;
  FGame.SetRunning(True);
end;

function TNecoErrorView.GameKey(AKey: Word; AKeyChar: WideChar): Boolean;
begin
  Result := Visible and FGame.Visible and
    ((AKey = vkSpace) or (AKey = vkUp) or (AKeyChar = ' '));
  if Result then
    FGame.Jump;
end;

{ TNecoRunGame }

function GameAnim(AAct: TNecoAct): TNecoAnim;
var
  C: TNecoCharacter;
begin
  // A personagem da faixa joga.
  C := NecoCurrentCharacter;
  if C = nil then
    Result := nil
  else
    Result := C.ActAnim(AAct);
end;

const
  CGameScale = 2;       // a Neco em escala 2
  CBallScale = 1.5;
  CGravity = 2200;      // px/s²
  CJumpSpeed = 680;     // px/s para cima
  CStartSpeed = 300;    // px/s
  CMaxSpeed = 720;
  CNecoX = 70;          // onde ela corre (pés)

constructor TNecoRunGame.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  HitTest := True;
  Cursor := crHandPoint;
  FBalls := TList<Single>.Create;
  FClock := TStopwatch.StartNew;
  FTimer := TTimer.Create(Self);
  FTimer.Interval := 16;
  FTimer.Enabled := False;
  FTimer.OnTimer := Tick;
  FBall.Start(GameAnim(naGameBall), False);
  Reset;
end;

destructor TNecoRunGame.Destroy;
begin
  FTimer.Enabled := False;
  FBalls.Free;
  inherited;
end;

procedure TNecoRunGame.SetBody(AAct: TNecoAct);
begin
  FBody.Start(GameAnim(AAct), False);
end;

procedure TNecoRunGame.Reset;
begin
  FState := rsIdle;
  FY := 0;
  FVY := 0;
  FSpeed := CStartSpeed;
  FDist := 0;
  FNext := 0;
  FBalls.Clear;
  SetBody(naGameStand);
  Repaint;
end;

procedure TNecoRunGame.SetRunning(AValue: Boolean);
begin
  FLastMs := FClock.ElapsedMilliseconds;
  FTimer.Enabled := AValue;
end;

function TNecoRunGame.Ground: Single;
begin
  Result := Height - 12;
end;

procedure TNecoRunGame.Jump;
begin
  case FState of
    rsIdle:
      begin
        FState := rsPlay;
        FBalls.Clear;
        FDist := 0;
        FSpeed := CStartSpeed;
        FNext := Width * 0.6;
        SetBody(naGameRun);
      end;
    rsPlay:
      if FY <= 0.5 then
      begin
        FVY := CJumpSpeed;
        SetBody(naGameJump);
      end;
    rsOver:
      // Um respiro antes de recomeçar: o clique que matou não recomeça sem querer.
      if FOverMs > 500 then
      begin
        Reset;
        Jump;
      end;
  end;
  FLastMs := FClock.ElapsedMilliseconds;
  FTimer.Enabled := True;
end;

procedure TNecoRunGame.MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Single);
begin
  inherited;
  if Button = TMouseButton.mbLeft then
    Jump;
end;

procedure TNecoRunGame.Tick(Sender: TObject);
var
  T: Int64;
  Dt: Double;
  I: Integer;
  A, B: TNecoAnim;
  NL, NR, NT, BL, BR, BT: Single;
begin
  T := FClock.ElapsedMilliseconds;
  Dt := Min(T - FLastMs, 50);
  FLastMs := T;
  if not ParentedVisible then
    Exit;
  FBody.Advance(Dt, False);
  FBall.Advance(Dt, False);
  if FBall.Ended then
    FBall.Start(FBall.Anim, False);
  case FState of
    rsIdle:
      if FBody.Ended then
        FBody.Start(FBody.Anim, False);
    rsOver:
      FOverMs := FOverMs + Dt;
    rsPlay:
      begin
        FSpeed := Min(CMaxSpeed, FSpeed + 9 * Dt / 1000);
        FDist := FDist + FSpeed * Dt / 1000;
        // Pulo
        if (FY > 0) or (FVY > 0) then
        begin
          FY := FY + FVY * Dt / 1000;
          FVY := FVY - CGravity * Dt / 1000;
          if FY <= 0 then
          begin
            FY := 0;
            FVY := 0;
            SetBody(naGameRun);
          end;
        end;
        if (FBody.Anim <> nil) and FBody.Ended then
          FBody.Start(FBody.Anim, False);
        // Bolinhas: andam para a esquerda; uma nova quando a distância chega.
        for I := FBalls.Count - 1 downto 0 do
        begin
          FBalls[I] := FBalls[I] - FSpeed * Dt / 1000;
          if FBalls[I] < -80 then
            FBalls.Delete(I);
        end;
        FNext := FNext - FSpeed * Dt / 1000;
        if FNext <= 0 then
        begin
          FBalls.Add(Width + 40);
          FNext := 260 + Random(320) + FSpeed * 0.35;
        end;
        // Batida: caixas encolhidas (o sprite tem sobra em volta).
        A := GameAnim(naGameRun);
        B := FBall.Anim;
        if (A <> nil) and (B <> nil) then
        begin
          NL := CNecoX - 9 * CGameScale;
          NR := CNecoX + 9 * CGameScale;
          NT := FY + 30 * CGameScale; // altura dela acima do chão
          for I := 0 to FBalls.Count - 1 do
          begin
            BL := FBalls[I] - (B.AnchorX - 6) * CBallScale;
            BR := FBalls[I] + (B.W - B.AnchorX - 6) * CBallScale;
            BT := (B.FloorY - 8) * CBallScale; // topo da bolinha acima do chão
            if (NR > BL) and (NL < BR) and (FY < BT) and (NT > 0) then
            begin
              FState := rsOver;
              FOverMs := 0;
              FBest := Max(FBest, Round(FDist / 10));
              SetBody(naGameOver);
              Break;
            end;
          end;
        end;
      end;
  end;
  Repaint;
end;

procedure TNecoRunGame.DrawAnim(const P: TNecoPlayer; AFootX, AFootY, AScale: Single);
var
  C: Integer;
  R: TRectF;
begin
  if (P.Anim = nil) or (P.Anim.Sheet = nil) then
    Exit;
  C := P.Cell;
  if C < 0 then
    Exit;
  R := TRectF.Create(AFootX - P.Anim.AnchorX * AScale, AFootY - P.Anim.FloorY * AScale,
    AFootX + (P.Anim.W - P.Anim.AnchorX) * AScale, AFootY + (P.Anim.H - P.Anim.FloorY) * AScale);
  Canvas.DrawBitmap(P.Anim.Sheet, P.Anim.SourceRect(C), R, AbsoluteOpacity,
    Frac(AScale) = 0);
end;

procedure TNecoRunGame.Paint;
var
  I, Score: Integer;
  G: Single;
  Msg: string;
begin
  if not NecoShown then
    Exit;
  G := Ground;
  // Chão
  Canvas.Stroke.Kind := TBrushKind.Solid;
  Canvas.Stroke.Color := Palette.FieldBorder;
  Canvas.Stroke.Thickness := 2;
  Canvas.DrawLine(TPointF.Create(0, G + 1), TPointF.Create(Width, G + 1), AbsoluteOpacity);
  for I := 0 to FBalls.Count - 1 do
    DrawAnim(FBall, FBalls[I], G, CBallScale);
  DrawAnim(FBody, CNecoX, G - FY, CGameScale);
  // Placar e recados
  Canvas.Fill.Kind := TBrushKind.Solid;
  Canvas.Font.Family := 'Segoe UI';
  Canvas.Font.Size := 13;
  Canvas.Fill.Color := Palette.TextMuted;
  Score := Round(FDist / 10);
  if FBest > 0 then
    Canvas.FillText(TRectF.Create(0, 4, Width - 4, 24),
      Format('%.5d   recorde %.5d', [Score, FBest]), False, AbsoluteOpacity, [], TTextAlign.Trailing)
  else
    Canvas.FillText(TRectF.Create(0, 4, Width - 4, 24), Format('%.5d', [Score]), False,
      AbsoluteOpacity, [], TTextAlign.Trailing);
  case FState of
    rsIdle: Msg := 'Clique ou aperte espaço para correr';
    rsOver: Msg := 'A Neco tropeçou! Clique ou aperte espaço para tentar de novo';
  else
    Msg := '';
  end;
  if Msg <> '' then
  begin
    Canvas.Font.Size := 14;
    Canvas.Fill.Color := Palette.Text;
    Canvas.FillText(TRectF.Create(0, 28, Width, 52), Msg, False, AbsoluteOpacity, [],
      TTextAlign.Center);
  end;
end;

procedure TNecoErrorView.RetryClick(Sender: TObject);
begin
  if FGameOnly then
  begin
    if Assigned(FOnCloseGame) then
      FOnCloseGame(Self);
    Exit;
  end;
  if Assigned(FOnRetry) then
    FOnRetry(Self);
end;

procedure TNecoErrorView.Restyle;
begin
  Fill.Color := Palette.Window;
  FTitle.TextSettings.FontColor := Palette.Text;
  FText.TextSettings.FontColor := Palette.TextMuted;
  FBtnRetry.BaseColor := Palette.Accent;
  FBtnRetry.HoverColor := Darken(Palette.Accent, 0.88);
  FBtnRetry.PressedColor := Darken(Palette.Accent, 0.76);
  FBtnRetry.IconColor := TAlphaColors.White;
end;

end.
