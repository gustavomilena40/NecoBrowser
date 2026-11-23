unit Neco.UI.Neco;

{ A Neco-Arc na faixa de abas.

  Os sprites e os sons vêm de NecoSprites.res, gerado por tools\neco_sprites.py (as
  animações antigas do zip e as sequências do jogo, com os tempos de cada quadro e os
  sons). Para trocar uma animação, mexa na tabela do script; aqui só os nomes importam.

  Cada animação é uma lista de passos (célula da folha + tempo), com laço opcional e sons
  que tocam ao entrar no passo (voz: sorteia uma; efeito: só se nenhuma voz estiver
  tocando). Som só no Windows, e só da janela que está animando.

  TNecoStage é um controle transparente por cima da faixa de abas (HitTest = False: os
  cliques passam para as abas; quem encaminha os cliques nela é o form). Ela tem um
  "assento" (SeatX) e anda pela faixa seguindo um roteiro (fila de passos):
  - parada (nmStay), atravessando a faixa (nmCross), indo até um ponto (nmGoto, olhando
    para onde vai) ou voando depois de arremessada (nmFly, quica nas bordas);
  - acabou o roteiro longe do assento: volta andando;
  - de vez em quando faz uma aparição sozinha (o repertório está em PlanEvent); o form
    pode trocar a aparição por uma pegadinha (OnPrank);
  - clique: reage, e a reação piora a cada clique seguido (Poke); arrastar: ela fica
    pendurada no mouse e, solta com força, sai voando.
  O form monta as pegadinhas com o mesmo roteiro (Add, AddGoto...) e diz como desfazer
  (Cleanup): clicar nela no meio de uma pegadinha desfaz.
  Estado de fundo: parada (idle), carregando página (hop), ou deitada quando o
  computador está sem uso há um tempo (lazy/nap).

  Custos: um TTimer de 40 ms; só redesenha quando o quadro ou a posição mudam. Com a
  janela minimizada o timer cai para 1 s e não desenha nada. }

interface

uses
  System.SysUtils, System.Classes, System.Types, System.UITypes,
  System.Generics.Collections, System.Diagnostics,
  FMX.Types, FMX.Controls, FMX.Graphics;

type
  TNecoAnim = class
  public
    Name: string;
    Sheet: TBitmap;
    Cells, W, H, AnchorX, FloorY, Cols: Integer;
    Loop: Boolean;
    LoopTo: Integer;                 // passo para onde o laço volta
    Steps: TArray<Integer>;          // célula de cada passo (-1 = passo sem imagem)
    StepMs: TArray<Integer>;
    Voices: TArray<TArray<string>>;  // por passo: vozes (toca uma, sorteada)
    Effects: TArray<TArray<string>>; // por passo: efeitos
    destructor Destroy; override;
    function SourceRect(ACell: Integer): TRectF;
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

  TNecoMove = (nmStay, nmCross, nmGoto, nmFly);

  TNecoStep = record
    Anim: string;
    Move: TNecoMove;
    Speed: Single;    // px lógicos por segundo; nmFly: velocidade inicial, com sinal
    TargetX: Single;  // nmGoto
    MinMs: Integer;   // > 0: o passo dura isso; 0: uma passada da animação
    OnMove: TProc<Single>; // a cada quadro, com a posição dela (carregar uma aba)
    OnDone: TProc;
  end;

  TNecoStage = class(TControl)
  private
    FTimer: TTimer;
    FClock: TStopwatch;
    FLastMs: Int64;
    FPlay: TNecoPlayer;
    FX: Single;
    FFace: Integer; // 1 = olhando para a direita (o lado dos sprites), -1 = esquerda
    FStep: TNecoStep;
    FInStep: Boolean;
    FStepMs: Double;
    FFlyVel: Single;
    FQueue: TQueue<TNecoStep>;
    FSeatX: Single;
    FLoading: Boolean;
    FLazy: Boolean;
    FLazyAnim: string;
    FNextEventMs: Int64;
    FLastCheerMs: Int64;
    FLastIdleCheckMs: Int64;
    FLastEvent: Integer;
    FActive: Boolean;
    FDemo: Boolean;
    FCanAnimate: TFunc<Boolean>;
    FCanSchedule: TFunc<Boolean>;
    FOnPrank: TFunc<Boolean>;
    FOnRevenge: TFunc<Boolean>;
    FCleanup: TProc;
    // clique e arrasto
    FPressed: Boolean;
    FHeld: Boolean;
    FPressX, FGrabDX, FDragX, FVel: Single;
    FDragMs: Int64;
    FPokes: Integer;
    FLastPokeMs: Int64;
    procedure Tick(Sender: TObject);
    procedure Play(const AName: string);
    procedure NextStep;
    procedure StepDone;
    function BaseAnim: string;
    procedure PlanEvent;
    procedure ScheduleNext(ANow: Int64; AFirst: Boolean = False);
    function RefScale: Single;
    function ActorRect: TRectF;
    function CanSound: Boolean;
    function RightLimit: Single;
    procedure Enqueue(const S: TNecoStep);
    procedure SetSeatX(AValue: Single);
    procedure SetLoading(AValue: Boolean);
    function GetBusy: Boolean;
  protected
    procedure Paint; override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    /// Para o timer (o form está fechando).
    procedure Stop;
    /// O ponto está sobre a Neco? (coordenadas do próprio controle)
    function HitActor(const APoint: TPointF): Boolean;
    /// Clique na Neco: reage (e piora a cada clique seguido). No meio de uma pegadinha,
    /// desfaz a pegadinha.
    procedure Poke;
    /// Botão apertado em cima dela (X em coordenadas do controle). Depois: DragTo e ReleaseAt.
    procedure PressAt(X: Single);
    /// Mouse andou com o botão apertado: passou de uns pixels, ela vai junto (pendurada).
    procedure DragTo(X: Single);
    /// Soltou: sem arrasto é um clique (Poke); com arrasto rápido ela sai voando.
    procedure ReleaseAt(X: Single);
    /// Algo bom aconteceu (página com anúncios bloqueados, download concluído).
    /// Sem AForce, no máximo uma comemoração por minuto.
    procedure Celebrate(AForce: Boolean = False);
    /// Uma reação avulsa (ex.: 'turn' ao favoritar), se ela estiver à toa.
    procedure Perform(const AName: string);
    /// Liga ou desliga a Neco da faixa (configuração "Mostrar a Neco").
    procedure SetShown(AValue: Boolean);
    /// Para o roteiro na hora e desfaz a pegadinha em andamento (Cleanup).
    procedure Interrupt;
    /// Levou um tapa (ex.: fechou a aba que ela segurava): sai voando para ADir (-1/1).
    procedure Knock(ADir: Integer);

    { Roteiro: enfileira passos e chama Go. Animação que não existe vira 'idle' (o OnDone
      roda do mesmo jeito). }
    procedure Add(const AAnim: string; AMinMs: Integer = 0; const AOnDone: TProc = nil);
    /// Vai até AX andando (ou correndo), olhando para onde vai. AAnim troca a animação
    /// (ex.: carregando algo). AOnMove recebe a posição a cada quadro.
    procedure AddGoto(AX: Single; ARun: Boolean; const AOnMove: TProc<Single> = nil;
      const AOnDone: TProc = nil; const AAnim: string = '');
    /// Atravessa a faixa da esquerda para a direita e reaparece no assento.
    procedure AddCross(const AAnim: string; ASpeed: Single);
    /// Voa (arremessada) com a velocidade AVel, freando e quicando nas bordas.
    procedure AddFly(AVel: Single);
    /// Começa o roteiro (se ela não estiver no meio de um passo).
    procedure Go;

    /// Centro do assento, em coordenadas do controle.
    property SeatX: Single read FSeatX write SetSeatX;
    /// Onde ela está agora (pés), em coordenadas do controle.
    property ActorX: Single read FX;
    property Loading: Boolean read FLoading write SetLoading;
    /// Ocupada: roteiro em andamento, ou o mouse está com ela.
    property Busy: Boolean read GetBusy;
    /// O botão do mouse foi apertado em cima dela e ainda não soltou.
    property Pressed: Boolean read FPressed;
    /// Como desfazer a pegadinha em andamento (chamado no Interrupt). Some sozinho quando
    /// o roteiro termina e ela volta ao assento.
    property Cleanup: TProc read FCleanup write FCleanup;
    /// Falso = não desenha (janela minimizada).
    property CanAnimate: TFunc<Boolean> read FCanAnimate write FCanAnimate;
    /// Falso = não começa aparições (janela em segundo plano).
    property CanSchedule: TFunc<Boolean> read FCanSchedule write FCanSchedule;
    /// Hora de uma aparição: o form pode montar uma pegadinha no lugar (devolve True).
    property OnPrank: TFunc<Boolean> read FOnPrank write FOnPrank;
    /// Clicaram nela vezes demais: o form pode se vingar (devolve True); senão ela mesma
    /// faz um ataque no assento.
    property OnRevenge: TFunc<Boolean> read FOnRevenge write FOnRevenge;
    /// Os sprites carregaram? Sem eles a Neco simplesmente não aparece.
    property Active: Boolean read FActive;
  end;

  /// Uma Neco avulsa tocando uma animação em loop, num lugar fixo (painéis vazios,
  /// página de erro, configurações). Desenhada em escala inteira, com os pés na base do
  /// controle e centralizada na horizontal. Animação sem loop recomeça depois de uma pausa.
  /// Não toca som.
  TNecoSprite = class(TControl)
  private
    FTimer: TTimer;
    FClock: TStopwatch;
    FLastMs: Int64;
    FPlay: TNecoPlayer;
    FPauseMs: Double;
    FScale: Integer;
    procedure Tick(Sender: TObject);
    procedure SetAnimName(const AValue: string);
    function GetAnimName: string;
  protected
    procedure Paint; override;
  public
    constructor Create(AOwner: TComponent); override;
    /// Tamanho do desenho (largura x altura da célula vezes a escala), para o layout.
    function NaturalSize: TSizeF;
    property AnimName: string read GetAnimName write SetAnimName;
    property Scale: Integer read FScale write FScale;
  end;

/// Configuração "Mostrar a Neco": desligada, nenhuma Neco desenha nem anima.
procedure NecoSetShown(AValue: Boolean);
function NecoShown: Boolean;
/// Configuração "Sons da Neco".
procedure NecoSetSound(AValue: Boolean);
function NecoSound: Boolean;
/// Configuração "Bagunça da Neco": 0 comportada, 1 normal, 2 caos. Quanto mais, mais
/// aparições sozinhas e mais pegadinhas.
procedure NecoSetChaos(AValue: Integer);
function NecoChaos: Integer;

implementation

{$R NecoSprites.res}

uses
  {$IFDEF MSWINDOWS}Winapi.Windows, Winapi.MMSystem,{$ENDIF} System.Math, System.Math.Vectors,
  Neco.UI.Frame;

const
  CTickMs = 40;
  CIdleTickMs = 1000;
  CLazyAfterMs = 120000;       // computador sem uso há 2 min: a Neco deita
  CCheerGapMs = 60000;         // no máximo uma comemoração por minuto
  CWalkSpeed = 60;             // px lógicos por segundo
  CRunSpeed = 260;
  CPokeGapMs = 3000;           // cliques mais espaçados que isso recomeçam a contagem
  CDragStart = 5;              // px até o clique virar arrasto
  CThrowSpeed = 300;           // solta mais rápido que isso: sai voando

  // Intervalo entre aparições, por nível de bagunça: primeira (mín, faixa), depois (mín, faixa).
  CFirstMin: array[0..2] of Integer = (30000, 20000, 8000);
  CFirstRange: array[0..2] of Integer = (30000, 20000, 12000);
  CEventMin: array[0..2] of Integer = (60000, 35000, 15000);
  CEventRange: array[0..2] of Integer = (120000, 65000, 30000);

var
  GAnims: TObjectDictionary<string, TNecoAnim>;
  GSounds: TDictionary<string, Integer>; // recurso -> duração em ms
  GLoaded: Boolean;
  GShown: Boolean = True;
  GSound: Boolean = True;
  GChaos: Integer = 2;
  GSoundClock: TStopwatch;
  {$IFDEF MSWINDOWS}
  GVoiceUntil: Int64; // a voz que está falando termina aqui (GSoundClock)
  {$ENDIF}

procedure NecoSetShown(AValue: Boolean);
begin
  GShown := AValue;
end;

function NecoShown: Boolean;
begin
  Result := GShown;
end;

procedure NecoSetSound(AValue: Boolean);
begin
  GSound := AValue;
  {$IFDEF MSWINDOWS}
  if not AValue then
    PlaySound(nil, 0, 0);
  {$ENDIF}
end;

function NecoSound: Boolean;
begin
  Result := GSound;
end;

procedure NecoSetChaos(AValue: Integer);
begin
  GChaos := EnsureRange(AValue, 0, 2);
end;

function NecoChaos: Integer;
begin
  Result := GChaos;
end;

function Pick(const AItems: array of string): string;
begin
  Result := AItems[Random(Length(AItems))];
end;

{ Som }

procedure PlayRes(const ARes: string; AVoice: Boolean);
{$IFDEF MSWINDOWS}
var
  HR: HRSRC;
  HG: HGLOBAL;
  P: Pointer;
  Ms: Integer;
  T: Int64;
begin
  T := GSoundClock.ElapsedMilliseconds;
  // Um canal só (PlaySound): efeito não corta a voz que está falando.
  if not AVoice and (T < GVoiceUntil) then
    Exit;
  HR := FindResource(HInstance, PChar(ARes), RT_RCDATA);
  if HR = 0 then
    Exit;
  HG := LoadResource(HInstance, HR);
  if HG = 0 then
    Exit;
  P := LockResource(HG);
  if P = nil then
    Exit;
  // O recurso fica mapeado enquanto o exe estiver carregado: serve para o SND_ASYNC.
  if PlaySound(PChar(P), 0, SND_MEMORY or SND_ASYNC or SND_NODEFAULT) and AVoice and
    (GSounds <> nil) and GSounds.TryGetValue(ARes, Ms) then
    GVoiceUntil := T + Ms;
end;
{$ELSE}
begin
end;
{$ENDIF}

procedure PlayStepSounds(AAnim: TNecoAnim; AStep: Integer);
var
  V: TArray<string>;
  E: string;
begin
  if (AStep < 0) or (AStep >= Length(AAnim.Voices)) then
    Exit;
  V := AAnim.Voices[AStep];
  if Length(V) > 0 then
    PlayRes(V[Random(Length(V))], True);
  for E in AAnim.Effects[AStep] do
    PlayRes(E, False);
end;

{ Carga dos sprites }

function ResourceStream(const AName: string): TResourceStream;
begin
  Result := nil;
  if FindResource(HInstance, PChar(AName), RT_RCDATA) <> 0 then
    Result := TResourceStream.Create(HInstance, AName, RT_RCDATA);
end;

function ParseInts(const AText: string): TArray<Integer>;
var
  P: TArray<string>;
  I: Integer;
begin
  if AText = '' then
    Exit(nil);
  P := AText.Split([',']);
  SetLength(Result, Length(P));
  for I := 0 to High(P) do
    Result[I] := StrToIntDef(P[I], -1);
end;

procedure ParseSounds(A: TNecoAnim; const AText: string);
var
  Item: string;
  P: TArray<string>;
  I: Integer;
begin
  SetLength(A.Voices, Length(A.Steps));
  SetLength(A.Effects, Length(A.Steps));
  if AText = '' then
    Exit;
  // passo:V:RES1/RES2 ou passo:E:RES, separados por ';'
  for Item in AText.Split([';']) do
  begin
    P := Item.Split([':']);
    if Length(P) <> 3 then
      Continue;
    I := StrToIntDef(P[0], -1);
    if (I < 0) or (I >= Length(A.Steps)) then
      Continue;
    if P[1] = 'V' then
      A.Voices[I] := A.Voices[I] + P[2].Split(['/'])
    else
      A.Effects[I] := A.Effects[I] + [P[2]];
  end;
end;

procedure LoadSprites;
var
  RS: TResourceStream;
  Lines: TStringList;
  Line: string;
  F: TArray<string>;
  A: TNecoAnim;
  I: Integer;
begin
  if GLoaded then
    Exit;
  GLoaded := True;
  GAnims := TObjectDictionary<string, TNecoAnim>.Create([doOwnsValues]);
  GSounds := TDictionary<string, Integer>.Create;
  Lines := TStringList.Create;
  try
    RS := ResourceStream('NECO_INDEX');
    if RS = nil then
      Exit;
    try
      Lines.LoadFromStream(RS, TEncoding.UTF8);
    finally
      RS.Free;
    end;
    for Line in Lines do
    begin
      if (Line = '') or Line.StartsWith('#') then
        Continue;
      F := Line.Split(['|']);
      if Line.StartsWith('@som|') then
      begin
        if Length(F) >= 3 then
          GSounds.AddOrSetValue(F[1], StrToIntDef(F[2], 0));
        Continue;
      end;
      // O Split pode deixar de fora o último campo vazio (sem sons).
      if Length(F) < 12 then
        Continue;
      RS := ResourceStream(F[1]);
      if RS = nil then
        Continue;
      A := TNecoAnim.Create;
      try
        A.Name := F[0];
        A.Cells := StrToInt(F[2]);
        A.W := StrToInt(F[3]);
        A.H := StrToInt(F[4]);
        A.AnchorX := StrToInt(F[5]);
        A.FloorY := StrToInt(F[6]);
        A.Cols := Max(1, StrToInt(F[7]));
        A.Loop := F[8] = '1';
        A.Steps := ParseInts(F[9]);
        A.StepMs := ParseInts(F[10]);
        A.LoopTo := StrToIntDef(F[11], -1);
        if (Length(A.Steps) = 0) or (Length(A.Steps) <> Length(A.StepMs)) then
          Abort;
        for I := 0 to High(A.Steps) do
        begin
          if A.Steps[I] >= A.Cells then
            A.Steps[I] := -1;
          A.StepMs[I] := Max(17, A.StepMs[I]);
        end;
        if Length(F) > 12 then
          ParseSounds(A, F[12])
        else
          ParseSounds(A, '');
        A.Sheet := FMX.Graphics.TBitmap.Create; // Winapi.Windows também tem um TBitmap
        A.Sheet.LoadFromStream(RS);
      except
        A.Free;
        A := nil;
      end;
      RS.Free;
      if A <> nil then
        GAnims.AddOrSetValue(A.Name, A);
    end;
  finally
    Lines.Free;
  end;
end;

function Anim(const AName: string): TNecoAnim;
begin
  if (GAnims = nil) or not GAnims.TryGetValue(AName, Result) then
    Result := nil;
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
  // Células em grade com 2 px de vão (ver tools\neco_sprites.py).
  X := (ACell mod Cols) * (W + 2);
  Y := (ACell div Cols) * (H + 2);
  Result := TRectF.Create(X, Y, X + W, Y + H);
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

{ TNecoStage }

constructor TNecoStage.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  HitTest := False;
  FQueue := TQueue<TNecoStep>.Create;
  LoadSprites;
  FActive := (Anim('idle') <> nil);
  FFace := 1;
  FLastEvent := -1;
  FLazyAnim := 'lazy';
  FClock := TStopwatch.StartNew;
  // NECO_DEMO=1: uma aparição a cada 4 a 8 s, mesmo com a janela atrás (para testar).
  FDemo := System.SysUtils.GetEnvironmentVariable('NECO_DEMO') = '1';
  ScheduleNext(0, True);
  FLastCheerMs := -CCheerGapMs;
  FTimer := TTimer.Create(Self);
  FTimer.Interval := CTickMs;
  FTimer.OnTimer := Tick;
  FTimer.Enabled := FActive;
  if FActive then
    Play(BaseAnim);
end;

destructor TNecoStage.Destroy;
begin
  Stop;
  FQueue.Free;
  inherited;
end;

procedure TNecoStage.Stop;
begin
  if FTimer <> nil then
    FTimer.Enabled := False;
end;

procedure TNecoStage.ScheduleNext(ANow: Int64; AFirst: Boolean);
begin
  if FDemo then
    FNextEventMs := ANow + 4000 + Random(4000)
  else if AFirst then
    FNextEventMs := ANow + CFirstMin[GChaos] + Random(CFirstRange[GChaos])
  else
    FNextEventMs := ANow + CEventMin[GChaos] + Random(CEventRange[GChaos]);
end;

function TNecoStage.BaseAnim: string;
begin
  if FLoading then
    Result := 'hop'
  else if FLazy then
    Result := FLazyAnim
  else
    Result := 'idle';
end;

function TNecoStage.CanSound: Boolean;
begin
  Result := GSound and GShown and (not Assigned(FCanAnimate) or FCanAnimate());
end;

function TNecoStage.GetBusy: Boolean;
begin
  Result := FInStep or FHeld or FPressed or (FQueue.Count > 0);
end;

function TNecoStage.RightLimit: Single;
begin
  // Depois do assento ficam os botões da janela: ela não passa muito dele.
  Result := Max(20, FSeatX + 16);
end;

procedure TNecoStage.Play(const AName: string);
var
  A: TNecoAnim;
begin
  A := Anim(AName);
  if A = nil then
    A := Anim('idle');
  FPlay.Start(A, CanSound);
  Repaint;
end;

procedure TNecoStage.Enqueue(const S: TNecoStep);
begin
  FQueue.Enqueue(S);
end;

procedure TNecoStage.Add(const AAnim: string; AMinMs: Integer; const AOnDone: TProc);
var
  S: TNecoStep;
begin
  S := Default(TNecoStep);
  S.Anim := AAnim;
  S.Move := nmStay;
  S.MinMs := AMinMs;
  S.OnDone := AOnDone;
  Enqueue(S);
end;

procedure TNecoStage.AddGoto(AX: Single; ARun: Boolean; const AOnMove: TProc<Single>;
  const AOnDone: TProc; const AAnim: string);
var
  S: TNecoStep;
begin
  S := Default(TNecoStep);
  S.Move := nmGoto;
  S.TargetX := EnsureRange(AX, 8, RightLimit);
  if ARun then
  begin
    S.Anim := 'run';
    S.Speed := CRunSpeed;
  end
  else
  begin
    S.Anim := 'walk';
    S.Speed := CWalkSpeed;
  end;
  if AAnim <> '' then
    S.Anim := AAnim;
  S.OnMove := AOnMove;
  S.OnDone := AOnDone;
  Enqueue(S);
end;

procedure TNecoStage.AddCross(const AAnim: string; ASpeed: Single);
var
  S: TNecoStep;
begin
  S := Default(TNecoStep);
  S.Anim := AAnim;
  S.Move := nmCross;
  S.Speed := ASpeed;
  Enqueue(S);
end;

procedure TNecoStage.AddFly(AVel: Single);
var
  S: TNecoStep;
begin
  S := Default(TNecoStep);
  S.Anim := 'blown';
  S.Move := nmFly;
  S.Speed := EnsureRange(AVel, -1600, 1600);
  Enqueue(S);
end;

procedure TNecoStage.Go;
begin
  if FActive and GShown and not FInStep and not FHeld then
    NextStep;
end;

procedure TNecoStage.NextStep;
var
  A: TNecoAnim;
begin
  if FQueue.Count = 0 then
  begin
    FInStep := False;
    if Abs(FX - FSeatX) > 2 then
      // Acabou o roteiro longe do assento: volta andando.
      AddGoto(FSeatX, False)
    else
    begin
      FX := FSeatX;
      FFace := 1;
      FCleanup := nil; // pegadinha terminada: não há mais o que desfazer
      Play(BaseAnim);
      Exit;
    end;
  end;
  FStep := FQueue.Dequeue;
  FInStep := True;
  FStepMs := 0;
  A := Anim(FStep.Anim);
  case FStep.Move of
    nmCross:
      begin
        FFace := 1;
        // Entra pela esquerda, com o corpo todo fora da faixa.
        if A <> nil then
          FX := -(A.W - A.AnchorX) * RefScale
        else
          FX := 0;
      end;
    nmGoto:
      if FStep.TargetX < FX - 0.5 then
        FFace := -1
      else if FStep.TargetX > FX + 0.5 then
        FFace := 1;
    nmFly:
      begin
        FFlyVel := FStep.Speed;
        // Leva o tapa de frente: olha para o lado de onde veio.
        if FFlyVel > 0 then
          FFace := -1
        else
          FFace := 1;
      end;
  end;
  Play(FStep.Anim);
end;

procedure TNecoStage.StepDone;
var
  Done: TProc;
begin
  Done := FStep.OnDone;
  FStep.OnDone := nil;
  FStep.OnMove := nil;
  if FStep.Move = nmCross then
    FX := FSeatX; // atravessou: reaparece no assento
  FInStep := False;
  if Assigned(Done) then
    Done();
  // O OnDone pode ter começado outro roteiro (Go) ou interrompido tudo.
  if not FInStep and not FHeld then
    NextStep;
end;

procedure TNecoStage.Interrupt;
var
  C: TProc;
begin
  C := FCleanup;
  FCleanup := nil;
  FQueue.Clear;
  FInStep := False;
  FStep.OnDone := nil;
  FStep.OnMove := nil;
  if Assigned(C) then
    C();
end;

procedure TNecoStage.Knock(ADir: Integer);
begin
  if not FActive or not GShown then
    Exit;
  Interrupt;
  AddFly(ADir * 900);
  Add('getup');
  Go;
end;

type
  TNecoEvent = (evShadow, evSlide, evDash, evFlip, evDance, evTurn, evDance2, evShubaba,
    evLoaf, evSway, evPose, evCrab, evPhone, evBeam, evFire, evPoint, evVictory, evKiai,
    evCharge, evSalute, evLookback, evJump, evKick, evEntrance, evPopup, evWander, evNapAway,
    evLap, evFlop);

const
  // Peso de cada aparição no sorteio.
  CEventWeight: array[TNecoEvent] of Integer = (
    3, 6, 5, 6, 5, 4, 5, 5,
    5, 4, 4, 4, 4, 3, 3, 3, 3, 3,
    3, 4, 4, 4, 3, 2, 2, 9, 4,
    4, 4);

procedure TNecoStage.PlanEvent;
var
  E: TNecoEvent;
  Total, R: Integer;
  Spot: Single;
begin
  // Sorteio pelo peso, sem repetir a última.
  repeat
    Total := 0;
    for E := Low(TNecoEvent) to High(TNecoEvent) do
      Inc(Total, CEventWeight[E]);
    R := Random(Total);
    E := Low(TNecoEvent);
    while R >= CEventWeight[E] do
    begin
      Dec(R, CEventWeight[E]);
      Inc(E);
    end;
  until Ord(E) <> FLastEvent;
  FLastEvent := Ord(E);
  // Um ponto qualquer em cima das abas.
  if FSeatX > 140 then
    Spot := 40 + Random(Round(FSeatX - 120))
  else
    Spot := FSeatX;
  case E of
    evShadow:
      begin
        // Raro: o gato-sombra atravessa a faixa.
        Add('sink');
        AddCross('shadow', 260);
        Add('emerge');
      end;
    evSlide:
      begin
        Add('sink');
        AddCross('slide', 170);
        Add('emerge');
      end;
    evDash:
      begin
        Add('sink');
        AddCross('dash', 900);
        Add('emerge');
      end;
    evFlip: Add('flip');
    evDance: Add('dance');
    evTurn: Add('turn');
    evDance2: Add('dance2');
    evShubaba: Add('shubaba');
    evLoaf: Add(Pick(['loaf', 'loaf2']));
    evSway: Add('sway');
    evPose: Add('pose');
    evCrab: Add('crab');
    evPhone: Add('phone');
    evBeam: Add('beam');
    evFire: Add('fire');
    evPoint: Add('point');
    evVictory: Add('victory');
    evKiai: Add('kiai');
    evCharge:
      begin
        Add('charge');
        Add(Pick(['beam', 'fire', 'kick']));
      end;
    evSalute: Add('salute');
    evLookback: Add('lookback');
    evJump: Add('jump');
    evKick: Add('kick');
    evEntrance:
      begin
        Add('sink');
        Add('entrance');
      end;
    evPopup:
      begin
        Add('sink');
        Add('popup');
      end;
    evWander:
      begin
        // Passeia até um ponto das abas, faz alguma coisa lá e volta.
        AddGoto(Spot, False);
        Add(Pick(['lookback', 'sway', 'pose', 'phone', 'crab', 'shubaba', 'kiai', 'dance2', 'salute']));
      end;
    evNapAway:
      begin
        // Tira um cochilo em cima de uma aba.
        AddGoto(Spot, False);
        Add('nap', 5000 + Random(6000));
        Add('getup');
      end;
    evLap:
      begin
        // Corre até a ponta da faixa, grita e volta correndo.
        AddGoto(16, True);
        Add('kiai');
        AddGoto(FSeatX, True);
      end;
    evFlop:
      begin
        AddGoto(Spot, True);
        Add('flop');
        Add('getup');
      end;
  end;
end;

procedure TNecoStage.Poke;
var
  T: Int64;
  WasPrank: Boolean;
begin
  if not FActive or not GShown then
    Exit;
  T := FClock.ElapsedMilliseconds;
  if T - FLastPokeMs > CPokeGapMs then
    FPokes := 0;
  FLastPokeMs := T;
  Inc(FPokes);
  WasPrank := Assigned(FCleanup);
  Interrupt;
  FLazy := False;
  if WasPrank then
  begin
    // Pegou no flagra: a pegadinha foi desfeita e ela reclama.
    Add('ouch');
    Add('kiai');
  end
  else
    case FPokes of
      1: Add(Pick(['ouch', 'taunt', 'ouch2', 'lookback', 'kiai', 'salute', 'jump']));
      2, 3: Add(Pick(['guard', 'shubaba', 'taunt', 'ouch2', 'punch']));
      4: Add('point');
    else
      FPokes := 0;
      // Vingança.
      if not (Assigned(FOnRevenge) and FOnRevenge()) then
      begin
        Add('charge');
        Add(Pick(['fire', 'beam', 'kick', 'punch']));
      end;
    end;
  Go;
end;

procedure TNecoStage.PressAt(X: Single);
begin
  if not FActive or not GShown then
    Exit;
  FPressed := True;
  FPressX := X;
  FGrabDX := FX - X;
  FDragX := X;
  FDragMs := FClock.ElapsedMilliseconds;
  FVel := 0;
end;

procedure TNecoStage.DragTo(X: Single);
var
  T: Int64;
  Dt: Single;
begin
  if not FPressed then
    Exit;
  if not FHeld then
  begin
    if Abs(X - FPressX) < CDragStart then
      Exit;
    // Virou arrasto: ela larga o que estava fazendo e fica pendurada.
    Interrupt;
    FHeld := True;
    FLazy := False;
    Play('held');
  end;
  T := FClock.ElapsedMilliseconds;
  Dt := Max(1, T - FDragMs);
  FVel := 0.5 * FVel + 0.5 * ((X - FDragX) * 1000 / Dt);
  FDragX := X;
  FDragMs := T;
  FX := EnsureRange(X + FGrabDX, 8, RightLimit);
  if FVel < -20 then
    FFace := -1
  else if FVel > 20 then
    FFace := 1;
  Repaint;
end;

procedure TNecoStage.ReleaseAt(X: Single);
begin
  if not FPressed then
    Exit;
  FPressed := False;
  if not FHeld then
  begin
    Poke;
    Exit;
  end;
  FHeld := False;
  // Parou de mexer antes de soltar: cai ali mesmo.
  if FClock.ElapsedMilliseconds - FDragMs > 120 then
    FVel := 0;
  if Abs(FVel) >= CThrowSpeed then
  begin
    AddFly(FVel);
    Add('getup');
  end
  else
    Add(Pick(['kiai', 'ouch2', 'point']));
  Go;
end;

procedure TNecoStage.Celebrate(AForce: Boolean);
var
  T: Int64;
begin
  T := FClock.ElapsedMilliseconds;
  if not FActive or not GShown or Busy or
    (not AForce and (T - FLastCheerMs < CCheerGapMs)) then
    Exit;
  FLastCheerMs := T;
  FLazy := False;
  Add(Pick(['cheer', 'cheer', 'victory', 'hooray', 'salute']));
  Go;
end;

procedure TNecoStage.Perform(const AName: string);
begin
  if not FActive or not GShown or Busy then
    Exit;
  FLazy := False;
  Add(AName);
  Go;
end;

procedure TNecoStage.SetShown(AValue: Boolean);
begin
  NecoSetShown(AValue);
  if not AValue then
  begin
    // Some na hora, mesmo no meio de uma aparição (e desfaz a pegadinha).
    FPressed := False;
    FHeld := False;
    Interrupt;
    FX := FSeatX;
    FFace := 1;
    if FActive then
      Play(BaseAnim);
  end;
  Repaint;
end;

procedure TNecoStage.SetSeatX(AValue: Single);
begin
  if SameValue(FSeatX, AValue, 0.01) then
    Exit;
  FSeatX := AValue;
  // Parada no assento: acompanha. Andando por aí: o roteiro a traz de volta.
  if not Busy then
  begin
    FX := FSeatX;
    Repaint;
  end;
end;

procedure TNecoStage.SetLoading(AValue: Boolean);
begin
  if FLoading = AValue then
    Exit;
  FLoading := AValue;
  if FLoading then
    FLazy := False;
  if FActive and not Busy then
    Play(BaseAnim);
end;

function TNecoStage.RefScale: Single;
var
  A: TNecoAnim;
begin
  // Todas na mesma escala (a da parada): o que passa da altura da faixa é cortado em
  // cima, em vez de a Neco encolher numa animação e crescer na outra.
  Result := 1;
  A := Anim('idle');
  if (A <> nil) and (A.FloorY > Height) and (Height > 0) then
    Result := Height / A.FloorY;
end;

function TNecoStage.ActorRect: TRectF;
var
  A: TNecoAnim;
  Sc, SS, L: Single;
begin
  A := FPlay.Anim;
  if A = nil then
    Exit(TRectF.Empty);
  Sc := RefScale;
  // Virada para a esquerda, o desenho é espelhado em torno dos pés.
  if FFace >= 0 then
    L := FX - A.AnchorX * Sc
  else
    L := FX - (A.W - A.AnchorX) * Sc;
  Result := TRectF.Create(L, Height - A.FloorY * Sc, L + A.W * Sc, Height + (A.H - A.FloorY) * Sc);
  // Alinha ao pixel físico: sem isso o pixel art fica tremido.
  if Scene <> nil then
    SS := Scene.GetSceneScale
  else
    SS := 1;
  if SS <= 0 then
    SS := 1;
  Result.Offset(Round(Result.Left * SS) / SS - Result.Left, Round(Result.Top * SS) / SS - Result.Top);
end;

function TNecoStage.HitActor(const APoint: TPointF): Boolean;
var
  R: TRectF;
begin
  Result := False;
  if not FActive or not GShown or (FPlay.Anim = nil) or (FInStep and (FStep.Move = nmCross)) then
    Exit;
  R := ActorRect;
  R.Inflate(-4, -2);
  Result := R.Contains(APoint);
end;

procedure TNecoStage.Tick(Sender: TObject);
var
  T: Int64;
  Dt, D, Stp: Double;
  Changed: Boolean;
  Lazy: Boolean;
  Move: TProc<Single>;
begin
  T := FClock.ElapsedMilliseconds;
  Dt := Min(T - FLastMs, 250);
  FLastMs := T;

  if not GShown or (Assigned(FCanAnimate) and not FCanAnimate()) then
  begin
    FTimer.Interval := CIdleTickMs;
    Exit;
  end;
  FTimer.Interval := CTickMs;

  // O botão foi solto sem o aviso chegar (soltou fora da janela, perdeu o foco): solta
  // ela também, senão a Neco fica "segurada" para sempre.
  if FPressed and not NecoKeyIsDown(vkLButton) then
    ReleaseAt(FDragX);

  // Computador sem uso: deita. Mexeu: levanta. (confere 1x por segundo)
  if T - FLastIdleCheckMs >= 1000 then
  begin
    FLastIdleCheckMs := T;
    Lazy := (NecoSystemIdleMs >= CLazyAfterMs) and not FLoading;
    if Lazy <> FLazy then
    begin
      FLazy := Lazy;
      if Lazy then
        FLazyAnim := Pick(['lazy', 'nap']);
      if not Busy then
        Play(BaseAnim);
      // Ao voltar, a próxima aparição não acontece na cara do usuário.
      if not Lazy then
        FNextEventMs := Max(FNextEventMs, T + 10000);
    end;
  end;

  // Hora de uma aparição (ou de uma pegadinha, se o form quiser).
  if not Busy and not FLoading and not FLazy and (T >= FNextEventMs) then
  begin
    ScheduleNext(T);
    if FDemo or not Assigned(FCanSchedule) or FCanSchedule() then
    begin
      if not (Assigned(FOnPrank) and FOnPrank()) then
        PlanEvent;
      Go;
      Exit;
    end;
  end;

  if FPlay.Anim = nil then
    Exit;
  Changed := False;

  if FInStep and not FHeld then
  begin
    case FStep.Move of
      nmCross:
        begin
          FX := FX + FStep.Speed * Dt / 1000;
          Changed := True;
          if FX - FPlay.Anim.AnchorX * RefScale > Width then
          begin
            StepDone;
            Exit;
          end;
        end;
      nmGoto:
        begin
          D := FStep.TargetX - FX;
          Stp := FStep.Speed * Dt / 1000;
          Changed := True;
          if Abs(D) <= Stp then
          begin
            FX := FStep.TargetX;
            Move := FStep.OnMove;
            if Assigned(Move) then
              Move(FX);
            StepDone;
            Exit;
          end;
          FX := FX + Sign(D) * Stp;
        end;
      nmFly:
        begin
          FX := FX + FFlyVel * Dt / 1000;
          FFlyVel := FFlyVel * Power(0.3, Dt / 1000); // freia
          // Quica nas pontas da faixa.
          if FX < 8 then
          begin
            FX := 8;
            FFlyVel := Abs(FFlyVel) * 0.6;
          end
          else if FX > RightLimit then
          begin
            FX := RightLimit;
            FFlyVel := -Abs(FFlyVel) * 0.6;
          end;
          Changed := True;
        end;
    end;
    Move := FStep.OnMove;
    if Assigned(Move) then
      Move(FX);
  end;

  if FPlay.Advance(Dt, CanSound) then
    Changed := True;

  if FInStep and not FHeld then
  begin
    FStepMs := FStepMs + Dt;
    if FStep.MinMs > 0 then
    begin
      if FStepMs >= FStep.MinMs then
      begin
        StepDone;
        Exit;
      end;
    end
    else if (FStep.Move in [nmStay, nmFly]) and (FPlay.Ended or (FPlay.Passes >= 1)) then
    begin
      StepDone;
      Exit;
    end;
  end;

  if Changed then
    Repaint;
end;

procedure TNecoStage.Paint;
var
  R: TRectF;
  SS, Sc, Cx: Single;
  Exact: Boolean;
  C: Integer;
  St: TCanvasSaveState;
begin
  if not FActive or not GShown or (FPlay.Anim = nil) or (FPlay.Anim.Sheet = nil) then
    Exit;
  if Assigned(FCanAnimate) and not FCanAnimate() then
    Exit;
  C := FPlay.Cell;
  if C < 0 then
    Exit;
  R := ActorRect;
  if Scene <> nil then
    SS := Scene.GetSceneScale
  else
    SS := 1;
  // Escala inteira em pixel físico: vizinho mais próximo (nítido). Senão, bilinear.
  Sc := RefScale * SS;
  Exact := Abs(Sc - Round(Sc)) < 0.01;
  if FFace >= 0 then
    Canvas.DrawBitmap(FPlay.Anim.Sheet, FPlay.Anim.SourceRect(C), R, AbsoluteOpacity, Exact)
  else
  begin
    // Espelha em torno do centro do retângulo (que já foi posto do lado certo dos pés).
    Cx := (R.Left + R.Right) / 2;
    St := Canvas.SaveState;
    try
      Canvas.MultiplyMatrix(TMatrix.CreateTranslation(-Cx, 0) * TMatrix.CreateScaling(-1, 1) *
        TMatrix.CreateTranslation(Cx, 0));
      Canvas.DrawBitmap(FPlay.Anim.Sheet, FPlay.Anim.SourceRect(C), R, AbsoluteOpacity, Exact);
    finally
      Canvas.RestoreState(St);
    end;
  end;
end;

{ TNecoSprite }

const
  CSpritePauseMs = 1800; // pausa antes de repetir uma animação sem loop

constructor TNecoSprite.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  HitTest := False;
  FScale := 2;
  LoadSprites;
  FClock := TStopwatch.StartNew;
  FTimer := TTimer.Create(Self);
  FTimer.Interval := CTickMs;
  FTimer.OnTimer := Tick;
  FTimer.Enabled := False;
end;

function TNecoSprite.GetAnimName: string;
begin
  if FPlay.Anim <> nil then
    Result := FPlay.Anim.Name
  else
    Result := '';
end;

procedure TNecoSprite.SetAnimName(const AValue: string);
begin
  FPlay.Start(Anim(AValue), False);
  FPauseMs := 0;
  FLastMs := FClock.ElapsedMilliseconds;
  FTimer.Enabled := FPlay.Anim <> nil;
  Repaint;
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
begin
  T := FClock.ElapsedMilliseconds;
  Dt := Min(T - FLastMs, 250);
  FLastMs := T;
  // Escondida (painel fechado, Neco desligada): tique lento e sem desenho.
  if (FPlay.Anim = nil) or not GShown or not ParentedVisible then
  begin
    FTimer.Interval := CIdleTickMs;
    Exit;
  end;
  FTimer.Interval := CTickMs;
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
  SS, W, H: Single;
  C: Integer;
begin
  if (FPlay.Anim = nil) or (FPlay.Anim.Sheet = nil) or not GShown then
    Exit;
  C := FPlay.Cell;
  if C < 0 then
    Exit;
  W := FPlay.Anim.W * FScale;
  H := FPlay.Anim.H * FScale;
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
    Abs(FScale * SS - Round(FScale * SS)) < 0.01);
end;

initialization
  Randomize;
  GSoundClock := TStopwatch.StartNew;

finalization
  {$IFDEF MSWINDOWS}
  // O som tocando lê a memória do recurso: para antes de o exe descarregar.
  PlaySound(nil, 0, 0);
  {$ENDIF}
  FreeAndNil(GAnims);
  FreeAndNil(GSounds);

end.
