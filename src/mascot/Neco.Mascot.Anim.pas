unit Neco.Mascot.Anim;

{ Uma animação (folha de células + passos com tempo, laço e sons) e o tocador dela.

  A folha tem as imagens distintas da animação em grade, com 2 px de vão (ver
  tools/necogen/res.py); a ordem de exibição vem à parte: a mesma célula pode aparecer várias
  vezes, cada passo com o seu tempo (é assim no jogo). Sons tocam ao entrar no passo. }

interface

uses
  System.Types, FMX.Graphics;

type
  TNecoAnim = class
  public
    Name: string;
    Sheet: TBitmap;
    Cells, W, H, AnchorX, FloorY, Cols: Integer;
    Loop: Boolean;
    LoopTo: Integer;                 // passo para onde o laço volta
    ResName: string;                 // recurso RCDATA da folha (PNG)
    Deep: Integer;                   // 0 = pés na faixa; 1 = desce até a base do palco e
                                     // encolhe para caber; 2 = desce, sem encolher;
                                     // 3 = bicho alto: até o dobro da altura do chão,
                                     // descendo só o necessário
    Pixel: Boolean;                  // pixel art: em escala inteira desenha sem suavizar
    Steps: TArray<Integer>;          // célula de cada passo (-1 = passo sem imagem)
    StepMs: TArray<Integer>;
    Voices: TArray<TArray<string>>;  // por passo: vozes (toca uma, sorteada)
    Effects: TArray<TArray<string>>; // por passo: efeitos
    destructor Destroy; override;
    function SourceRect(ACell: Integer): TRectF;
    /// Duração de uma passada, em ms.
    function TotalMs: Integer;
  end;

  /// Uma animação tocando.
  TNecoPlayer = record
    Anim: TNecoAnim;
    Step: Integer;
    Ms: Double;
    Passes: Integer;  // quantas vezes o laço fechou
    Ended: Boolean;   // animação sem laço chegou ao fim (fica no último passo)
    procedure Start(AAnim: TNecoAnim; ASound: Boolean);
    /// Avança ADt ms; True se o passo mudou.
    function Advance(ADt: Double; ASound: Boolean): Boolean;
    function Cell: Integer;
  end;

implementation

uses
  Neco.Mascot.Sound;

procedure PlayStepSounds(AAnim: TNecoAnim; AStep: Integer);
begin
  if (AStep >= 0) and (AStep < Length(AAnim.Voices)) then
    NecoSoundStep(AAnim.Voices[AStep], AAnim.Effects[AStep]);
end;

{ TNecoAnim }

destructor TNecoAnim.Destroy;
begin
  Sheet.Free;
  inherited;
end;

function TNecoAnim.SourceRect(ACell: Integer): TRectF;
var
  X, Y: Single;
begin
  X := (ACell mod Cols) * (W + 2);
  Y := (ACell div Cols) * (H + 2);
  Result := TRectF.Create(X, Y, X + W, Y + H);
end;

function TNecoAnim.TotalMs: Integer;
var
  M: Integer;
begin
  Result := 0;
  for M in StepMs do
    Inc(Result, M);
end;

{ TNecoPlayer }

procedure TNecoPlayer.Start(AAnim: TNecoAnim; ASound: Boolean);
begin
  Anim := AAnim;
  Step := 0;
  Ms := 0;
  Passes := 0;
  Ended := AAnim = nil;
  if ASound and (AAnim <> nil) then
    PlayStepSounds(AAnim, 0);
end;

function TNecoPlayer.Advance(ADt: Double; ASound: Boolean): Boolean;
begin
  Result := False;
  if (Anim = nil) or Ended then
    Exit;
  Ms := Ms + ADt;
  while Ms >= Anim.StepMs[Step] do
  begin
    Ms := Ms - Anim.StepMs[Step];
    Inc(Step);
    Result := True;
    if Step >= Length(Anim.Steps) then
    begin
      if not Anim.Loop then
      begin
        Step := High(Anim.Steps);
        Ended := True;
        Ms := 0;
        Exit;
      end;
      Inc(Passes);
      if (Anim.LoopTo >= 0) and (Anim.LoopTo < Length(Anim.Steps)) then
        Step := Anim.LoopTo
      else
        Step := 0;
    end;
    if ASound then
      PlayStepSounds(Anim, Step);
  end;
end;

function TNecoPlayer.Cell: Integer;
begin
  if Anim = nil then
    Result := -1
  else
    Result := Anim.Steps[Step];
end;

end.
