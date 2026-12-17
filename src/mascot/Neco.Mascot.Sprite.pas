unit Neco.Mascot.Sprite;

{ Uma Neco avulsa tocando uma ação em loop, num lugar fixo (painéis vazios, página de erro,
  configurações). Desenhada em escala inteira, com os pés na base do controle e
  centralizada na horizontal. Animação sem loop recomeça depois de uma pausa. Não toca som.
  Toca uma ação (Act) ou uma animação pelo nome (AnimName, para a prévia do catálogo);
  com Fit, diminui a escala para a animação caber no controle.
  É sempre a personagem da faixa (troca sozinha quando a configuração muda). }

interface

uses
  System.SysUtils, System.Classes, System.Types, System.Diagnostics,
  FMX.Types, FMX.Controls, FMX.Graphics,
  Neco.Mascot.Anim, Neco.Mascot.Acts;

type
  TNecoSprite = class(TControl)
  private
    FTimer: TTimer;
    FClock: TStopwatch;
    FLastMs: Int64;
    FPlay: TNecoPlayer;
    FPauseMs: Double;
    FScale: Integer;
    FAct: TNecoAct;
    FHasAct: Boolean;
    FAnimName: string;
    FFit: Boolean;
    FCharId: string;
    procedure Tick(Sender: TObject);
    procedure SetAct(AValue: TNecoAct);
    procedure SetAnimName(const AValue: string);
    function DrawScale: Single;
    procedure Restart;
  protected
    procedure Paint; override;
  public
    constructor Create(AOwner: TComponent); override;
    /// Tamanho do desenho (largura x altura da célula vezes a escala), para o layout.
    function NaturalSize: TSizeF;
    property Act: TNecoAct read FAct write SetAct;
    /// Uma animação da personagem pelo nome ('' = volta para a ação).
    property AnimName: string read FAnimName write SetAnimName;
    /// Encolhe (até caber) as animações grandes demais para o controle.
    property Fit: Boolean read FFit write FFit;
    property Scale: Integer read FScale write FScale;
  end;

implementation

uses
  System.Math, Neco.Mascot.Config, Neco.Mascot.Character;

const
  CTickMs = 40;
  CIdleTickMs = 1000;
  CSpritePauseMs = 1800; // pausa antes de repetir uma animação sem loop

constructor TNecoSprite.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  HitTest := False;
  FScale := 2;
  FClock := TStopwatch.StartNew;
  FTimer := TTimer.Create(Self);
  FTimer.Interval := CTickMs;
  FTimer.OnTimer := Tick;
  FTimer.Enabled := False;
end;

procedure TNecoSprite.Restart;
var
  C: TNecoCharacter;
begin
  C := NecoCurrentCharacter;
  if C <> nil then
  begin
    FCharId := C.Id;
    if FAnimName <> '' then
      FPlay.Start(C.Anim(FAnimName), False)
    else
      FPlay.Start(C.ActAnim(FAct), False);
  end
  else
  begin
    FCharId := '';
    FPlay.Start(nil, False);
  end;
  FPauseMs := 0;
  FLastMs := FClock.ElapsedMilliseconds;
  FTimer.Enabled := FPlay.Anim <> nil;
  Repaint;
end;

procedure TNecoSprite.SetAct(AValue: TNecoAct);
begin
  if FHasAct and (AValue = FAct) and (FAnimName = '') then
    Exit;
  FHasAct := True;
  FAct := AValue;
  FAnimName := '';
  Restart;
end;

procedure TNecoSprite.SetAnimName(const AValue: string);
begin
  if AValue = FAnimName then
    Exit;
  FAnimName := AValue;
  Restart;
end;

function TNecoSprite.DrawScale: Single;
var
  F: Single;
begin
  Result := FScale;
  if not FFit or (FPlay.Anim = nil) or (FPlay.Anim.W <= 0) or (FPlay.Anim.H <= 0) then
    Exit;
  // Cabe na escala pedida: ela. Senão a maior escala inteira que cabe; nem 1 cabe: fracionária.
  F := Min(Width / FPlay.Anim.W, Height / FPlay.Anim.H);
  if F >= FScale then
    Exit;
  if F >= 1 then
    Result := Floor(F)
  else
    Result := Max(0.1, F);
end;

function TNecoSprite.NaturalSize: TSizeF;
begin
  if FPlay.Anim = nil then
    Result := TSizeF.Create(0, 0)
  else
    Result := TSizeF.Create(FPlay.Anim.W * FScale, FPlay.Anim.H * FScale);
end;

procedure TNecoSprite.Tick(Sender: TObject);
var
  T: Int64;
  Dt: Double;
  C: TNecoCharacter;
begin
  T := FClock.ElapsedMilliseconds;
  Dt := Min(T - FLastMs, 250);
  FLastMs := T;
  // Escondida (painel fechado, Neco desligada): tique lento e sem desenho.
  if (FPlay.Anim = nil) or not NecoShown or not ParentedVisible then
  begin
    FTimer.Interval := CIdleTickMs;
    Exit;
  end;
  FTimer.Interval := CTickMs;
  // Trocaram a personagem da faixa: esta acompanha.
  C := NecoCurrentCharacter;
  if (C <> nil) and (C.Id <> FCharId) then
  begin
    Restart;
    Exit;
  end;
  if FPauseMs > 0 then
  begin
    FPauseMs := FPauseMs - Dt;
    if FPauseMs > 0 then
      Exit;
    FPlay.Start(FPlay.Anim, False);
    Repaint;
    Exit;
  end;
  if FPlay.Advance(Dt, False) then
  begin
    if FPlay.Ended then
      FPauseMs := CSpritePauseMs;
    Repaint;
  end;
end;

procedure TNecoSprite.Paint;
var
  R: TRectF;
  SS, W, H, Sc: Single;
  C: Integer;
begin
  if (FPlay.Anim = nil) or (FPlay.Anim.Sheet = nil) or not NecoShown then
    Exit;
  C := FPlay.Cell;
  if C < 0 then
    Exit;
  Sc := DrawScale;
  W := FPlay.Anim.W * Sc;
  H := FPlay.Anim.H * Sc;
  R := TRectF.Create(0, 0, W, H);
  R.Offset((Width - W) / 2, Height - H);
  if Scene <> nil then
    SS := Scene.GetSceneScale
  else
    SS := 1;
  if SS <= 0 then
    SS := 1;
  R.Offset(Round(R.Left * SS) / SS - R.Left, Round(R.Top * SS) / SS - R.Top);
  Canvas.DrawBitmap(FPlay.Anim.Sheet, FPlay.Anim.SourceRect(C), R, AbsoluteOpacity,
    FPlay.Anim.Pixel and (Abs(Sc * SS - Round(Sc * SS)) < 0.01));
end;

end.
