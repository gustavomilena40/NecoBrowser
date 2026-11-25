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
    ResName: string;                 // recurso RCDATA da folha (PNG)
    Deep: Integer;                   // 0 = pés na faixa; 1 = desce até a base do palco e
                                     // encolhe para caber; 2 = desce, sem encolher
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

  /// Uma Neco invocada: só enfeite (não leva clique), anda sozinha e some.
  TNecoMinion = record
    Play: TNecoPlayer;
    X: Single;
    Speed: Single;     // px lógicos por segundo, com sinal (0 = fica parada)
    Face: Integer;
    DelayMs: Double;   // > 0: ainda não apareceu
    LifeMs: Double;    // parada: some quando acaba; andando: some ao sair da faixa
    HopH: Single;      // > 0: vai pulando em arcos dessa altura (px lógicos)
    AgeMs: Double;
  end;

  TNecoStep = record
    Anim: string;
    Move: TNecoMove;
    Speed: Single;    // px lógicos por segundo; nmFly: velocidade inicial, com sinal
    TargetX: Single;  // nmGoto
    MinMs: Integer;   // > 0: o passo dura isso; 0: uma passada da animação
    OnMove: TProc<Single>; // a cada quadro, com a posição dela (carregar uma aba)
    OnDone: TProc;
    Face: Integer;    // nmStay: 1/-1 = vira para a direita/esquerda antes; 0 = como está
    HitMs: Integer;   // OnHit roda quando o passo chega a esse tempo (o golpe acerta)
    OnHit: TProc;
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
    FMinions: TList<TNecoMinion>;
    FFloor: Single;
    procedure TickMinions(ADt: Double);
    procedure DrawActor(AAnim: TNecoAnim; ACell: Integer; AX: Single; AFace: Integer;
      ALift: Single);
    function AnimRect(A: TNecoAnim; AX: Single; AFace: Integer; ALift: Single;
      out AScale: Single): TRectF;
    function FloorLine: Single;
    procedure SetFloor(AValue: Single);
    procedure Tick(Sender: TObject);
    procedure Play(const AName: string);
    procedure NextStep;
    procedure StepDone;
    function BaseAnim: string;
    procedure PlanEvent;
    procedure RunEvent(AIndex: Integer);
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
    /// Golpe no lugar, virada para AFace (1 = direita, -1 = esquerda). AOnHit roda AHitMs
    /// depois do início, no instante em que o golpe acerta.
    procedure AddAttack(const AAnim: string; AFace, AHitMs: Integer; const AOnHit: TProc);
    /// Até onde o laser dos olhos ('beam') alcança, a partir dos pés (coordenadas do controle).
    function BeamReach: Single;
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
    /// Chama outra Neco: aparece em AX (pés) daqui a ADelayMs e anda com ASpeed (px/s, com
    /// sinal; 0 = fica parada, olhando para AFace). Andando, some ao sair da faixa; parada,
    /// some depois de ALifeMs (0 = uma passada da animação). Não para com o Interrupt.
    procedure Summon(const AAnim: string; AX, ASpeed: Single; AFace: Integer = 1;
      ADelayMs: Integer = 0; ALifeMs: Integer = 0; AHop: Single = 0);
    /// Mergulha no chão onde está e sai em AX.
    procedure AddDive(AX: Single);
    /// Como AddGoto, mas pode ir além do assento (até os botões da janela).
    procedure AddRunTo(AX: Single; ARun: Boolean = True);
    /// Some com as Necos invocadas.
    procedure ClearSummons;
    /// Catálogo (menu do botão direito): faz a aparição AIndex (0..NecoEventCount-1) agora.
    procedure PlayEvent(AIndex: Integer);
    /// Catálogo: toca uma animação avulsa agora (nome de NecoAnimNames).
    procedure PlayAnim(const AName: string);

    /// Linha do chão (a base da faixa das abas). O controle pode ser mais alto que ela:
    /// as animações grandes (Deep) descem até a base dele. 0 = a base do controle.
    property Floor: Single read FFloor write SetFloor;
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

/// Catálogo: as aparições (com o que ela faz junto) e as animações, para o menu.
function NecoEventCount: Integer;
function NecoEventLabel(AIndex: Integer): string;
/// Nomes das animações carregadas, na ordem do gerador.
function NecoAnimNames: TArray<string>;
function NecoAnimLabel(const AName: string): string;
/// Uma animação carregada (nil se não existe), para quem desenha a Neco por conta própria.
function NecoAnim(const AName: string): TNecoAnim;
/// Script que faz Necos caírem pela página (injetado no motor da aba). ACount Necos.
function NecoRainScript(ACount: Integer): string;

implementation

{$R NecoSprites.res}

uses
  {$IFDEF MSWINDOWS}Winapi.Windows, Winapi.MMSystem,{$ENDIF} System.Math, System.Math.Vectors,
  System.NetEncoding,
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
  GAnimOrder: TArray<string>;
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
        A.ResName := F[1];
        if (A.Name = 'roll') or (A.Name = 'bigface') or (A.Name = 'm_giant') then
          A.Deep := 1
        else if A.Name = 'm_earth' then
          A.Deep := 2;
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
        if not GAnims.ContainsKey(A.Name) then
          GAnimOrder := GAnimOrder + [A.Name];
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
  FMinions := TList<TNecoMinion>.Create;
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
  FMinions.Free;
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

procedure TNecoStage.AddAttack(const AAnim: string; AFace, AHitMs: Integer; const AOnHit: TProc);
var
  S: TNecoStep;
begin
  S := Default(TNecoStep);
  S.Anim := AAnim;
  S.Move := nmStay;
  S.Face := AFace;
  S.HitMs := AHitMs;
  S.OnHit := AOnHit;
  Enqueue(S);
end;

function TNecoStage.BeamReach: Single;
const
  // Do pé até a ponta do laser, em px do sprite: "alcance_px" do
  // Sprites/mbaacc/laser/laser.json (laser real do jogo, montado por tools/laser_pat.py).
  CBeamReachPx = 622;
begin
  Result := CBeamReachPx * RefScale;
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

procedure TNecoStage.Summon(const AAnim: string; AX, ASpeed: Single; AFace: Integer;
  ADelayMs, ALifeMs: Integer; AHop: Single);
var
  M: TNecoMinion;
  A: TNecoAnim;
begin
  A := Anim(AAnim);
  if (A = nil) or not FActive or not GShown or (FMinions.Count >= 12) then
    Exit;
  M := Default(TNecoMinion);
  M.Play.Start(A, False);
  M.X := AX;
  M.Speed := ASpeed;
  if ASpeed > 0 then
    M.Face := 1
  else if ASpeed < 0 then
    M.Face := -1
  else if AFace < 0 then
    M.Face := -1
  else
    M.Face := 1;
  M.DelayMs := ADelayMs;
  M.LifeMs := ALifeMs;
  M.HopH := AHop;
  FMinions.Add(M);
end;

procedure TNecoStage.AddRunTo(AX: Single; ARun: Boolean);
var
  S: TNecoStep;
begin
  S := Default(TNecoStep);
  S.Move := nmGoto;
  S.TargetX := EnsureRange(AX, 8, Max(8, Width - 8));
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
  Enqueue(S);
end;

procedure TNecoStage.AddDive(AX: Single);
var
  S: TNecoStep;
  T: Single;
begin
  if (Anim('divein') = nil) or (Anim('diveout') = nil) then
  begin
    AddGoto(AX, True);
    Exit;
  end;
  T := EnsureRange(AX, 8, RightLimit);
  S := Default(TNecoStep);
  S.Anim := 'divein';
  S.Move := nmStay;
  S.OnDone :=
    procedure
    begin
      // Debaixo do chão: aparece no outro lugar, olhando para onde ia.
      if T < FX then
        FFace := -1
      else
        FFace := 1;
      FX := T;
    end;
  Enqueue(S);
  S := Default(TNecoStep);
  S.Anim := 'diveout';
  S.Move := nmStay;
  Enqueue(S);
end;

procedure TNecoStage.ClearSummons;
begin
  if FMinions.Count > 0 then
  begin
    FMinions.Clear;
    Repaint;
  end;
end;

procedure TNecoStage.TickMinions(ADt: Double);
var
  I: Integer;
  M: TNecoMinion;
  Gone: Boolean;
  Sc: Single;
begin
  Sc := RefScale;
  for I := FMinions.Count - 1 downto 0 do
  begin
    M := FMinions[I];
    if M.DelayMs > 0 then
    begin
      M.DelayMs := M.DelayMs - ADt;
      FMinions[I] := M;
      Continue;
    end;
    M.Play.Advance(ADt, False);
    M.AgeMs := M.AgeMs + ADt;
    if M.Speed <> 0 then
    begin
      M.X := M.X + M.Speed * ADt / 1000;
      // Andando, a animação fica em laço até sair da faixa (a com laço próprio segue nele).
      if M.Play.Ended then
        M.Play.Start(M.Play.Anim, False);
      Gone := ((M.Speed > 0) and (M.X - M.Play.Anim.W * Sc > Width)) or
        ((M.Speed < 0) and (M.X + M.Play.Anim.W * Sc < 0));
    end
    else if M.LifeMs > 0 then
    begin
      M.LifeMs := M.LifeMs - ADt;
      if M.Play.Ended then
        M.Play.Start(M.Play.Anim, False);
      Gone := M.LifeMs <= 0;
    end
    else
      Gone := M.Play.Ended or (M.Play.Passes >= 1);
    if Gone then
      FMinions.Delete(I)
    else
      FMinions[I] := M;
  end;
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
    begin
      // Acabou o roteiro longe do assento: volta andando (ou, de longe, mergulhando).
      if (Abs(FX - FSeatX) > 120) and (Random(3) = 0) then
        AddDive(FSeatX)
      else
        AddGoto(FSeatX, False);
    end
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
    nmStay:
      if FStep.Face <> 0 then
        FFace := FStep.Face;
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
  FStep.OnHit := nil;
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
  FStep.OnHit := nil;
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
    evLap, evFlop,
    // especiais
    evRoll, evFire2, evBigFace, evKicks, evDive, evCatPunch,
    // invocações
    evGang, evPhoneRush, evFlyCall, evDanceParty, evPrincess, evShadowCall, evGiant, evTrain);

const
  // Peso de cada aparição no sorteio.
  CEventWeight: array[TNecoEvent] of Integer = (
    3, 6, 5, 6, 5, 4, 5, 5,
    5, 4, 4, 4, 4, 3, 3, 3, 3, 3,
    3, 4, 4, 4, 3, 2, 2, 9, 4,
    4, 4,
    3, 3, 3, 3, 3, 3,
    4, 4, 3, 3, 2, 2, 2, 3);

const
  CEventLabel: array[TNecoEvent] of string = (
    'Gato-sombra atravessa', 'Atravessa deslizando', 'Atravessa num borrão', 'Cambalhota',
    'Dancinha', 'Vira e faz pose', 'Dança do jogo', 'Socos rápidos',
    'Bolinha de gato', 'Balança os braços', 'Pose de luta', 'Come caranguejo',
    'Fala no telefone', 'Laser dos olhos', 'Cospe fogo', 'Aponta: é você!', 'Vitória', 'Grito',
    'Junta energia e ataca', 'Continência', 'Olha para trás', 'Pulo', 'Chute', 'Entrada da luta',
    'Brota do chão', 'Passeia pelas abas', 'Cochilo numa aba',
    'Corre até a ponta', 'Barrigada',
    'Nyampsey Roll (tornado)', 'Labareda comprida', 'Cabeçona', 'Rajada de patinhas',
    'Mergulha no chão', 'Soco de gato',
    'Invoca: três Necos-foguete', 'Invoca: reforço correndo', 'Invoca: gato voador',
    'Invoca: festa', 'Invoca: Neco Archetype: Earth', 'Invoca: pano-fantasma', 'Invoca: Neco gigante',
    'Invoca: trem de Necos');

function NecoEventCount: Integer;
begin
  Result := Ord(High(TNecoEvent)) + 1;
end;

function NecoEventLabel(AIndex: Integer): string;
begin
  if (AIndex >= 0) and (AIndex < NecoEventCount) then
    Result := CEventLabel[TNecoEvent(AIndex)]
  else
    Result := '';
end;

function NecoAnimNames: TArray<string>;
begin
  LoadSprites;
  Result := Copy(GAnimOrder);
end;

function NecoAnimLabel(const AName: string): string;
const
  CLabels: array[0..66, 0..1] of string = (
    ('idle', 'parada'),
    ('hop', 'pulinhos (carregando)'),
    ('sink', 'afunda no chão'),
    ('emerge', 'brota do chão'),
    ('slide', 'desliza'),
    ('dash', 'borrão'),
    ('shadow', 'gato-sombra'),
    ('flip', 'cambalhota'),
    ('dance', 'dancinha'),
    ('turn', 'vira e faz pose'),
    ('lazy', 'deitada'),
    ('cheer', 'comemora'),
    ('taunt', 'ri'),
    ('stretcher', 'na maca'),
    ('tumble', 'tombo'),
    ('walk', 'anda'),
    ('run', 'corre'),
    ('ouch', 'tapa na cabeça'),
    ('ouch2', 'soco na barriga'),
    ('guard', 'se defende'),
    ('point', 'aponta'),
    ('punch', 'soco de gato'),
    ('kick', 'chute'),
    ('shubaba', 'socos rápidos'),
    ('held', 'pendurada'),
    ('blown', 'sai rodopiando'),
    ('getup', 'levanta'),
    ('victory', 'vitória'),
    ('dance2', 'dança do jogo'),
    ('beam', 'laser'),
    ('fire', 'cospe fogo'),
    ('crab', 'caranguejo'),
    ('phone', 'telefone'),
    ('loaf', 'bolinha'),
    ('loaf2', 'bolinha (longa)'),
    ('sway', 'balança'),
    ('pose', 'pose de luta'),
    ('flop', 'barrigada'),
    ('popup', 'brota (gato voador)'),
    ('entrance', 'entrada'),
    ('grab', 'agarra e arremessa'),
    ('throw', 'arremesso no ar'),
    ('jump', 'pulo'),
    ('kiai', 'grito'),
    ('charge', 'junta energia'),
    ('salute', 'continência'),
    ('hooray', 'festeja e cai'),
    ('nap', 'dorme'),
    ('lookback', 'olha para trás'),
    ('roll', 'Nyampsey Roll'),
    ('fire2', 'labareda'),
    ('bigface', 'cabeçona'),
    ('kicks', 'rajada de patinhas'),
    ('dive', 'mergulho'),
    ('divein', 'mergulha (some)'),
    ('diveout', 'sai do chão'),
    ('catpunch', 'soco de gato 3'),
    ('summon', 'chama as Necos'),
    ('phoneex', 'telefone (reforço)'),
    ('callfly', 'chama o gato voador'),
    ('m_run', 'Neco invocada: correndo'),
    ('m_rocket', 'Neco-foguete'),
    ('m_fly', 'Neco invocada: pulando'),
    ('m_pop', 'Neco invocada: brota e festeja'),
    ('m_earth', 'Neco Archetype: Earth (luz)'),
    ('m_shadow', 'pano-fantasma'),
    ('m_giant', 'Neco gigante'));
var
  I: Integer;
begin
  for I := Low(CLabels) to High(CLabels) do
    if CLabels[I, 0] = AName then
      Exit(CLabels[I, 1]);
  Result := AName;
end;

function NecoAnim(const AName: string): TNecoAnim;
begin
  LoadSprites;
  Result := Anim(AName);
end;

function NecoRainScript(ACount: Integer): string;
const
  CNames: array[0..2] of string = ('blown', 'm_fly', 'tumble');
var
  Parts: TStringList;
  A: TNecoAnim;
  RS: TResourceStream;
  Bytes: TBytes;
  B64: TBase64Encoding;
  N, I: Integer;
  Steps, Ms: string;
begin
  // Cada Neco é uma div com a folha de fundo; o script anda os passos com o tempo de cada
  // um, como o TNecoPlayer, e faz a queda. Não recebe clique e some sozinho.
  Result := '';
  LoadSprites;
  Parts := TStringList.Create;
  B64 := TBase64Encoding.Create(0);
  try
    for N := 0 to High(CNames) do
    begin
      A := Anim(CNames[N]);
      if (A = nil) or (A.Sheet = nil) then
        Continue;
      RS := ResourceStream(A.ResName);
      if RS = nil then
        Continue;
      try
        SetLength(Bytes, RS.Size);
        if RS.Size > 0 then
          RS.ReadBuffer(Bytes[0], RS.Size);
      finally
        RS.Free;
      end;
      Steps := '';
      Ms := '';
      for I := 0 to High(A.Steps) do
      begin
        if I > 0 then
        begin
          Steps := Steps + ',';
          Ms := Ms + ',';
        end;
        Steps := Steps + IntToStr(A.Steps[I]);
        Ms := Ms + IntToStr(A.StepMs[I]);
      end;
      Parts.Add(Format('{u:"data:image/png;base64,%s",w:%d,h:%d,c:%d,sw:%d,sh:%d,st:[%s],ms:[%s]}',
        [B64.EncodeBytesToString(Bytes), A.W, A.H, A.Cols, A.Sheet.Width, A.Sheet.Height,
        Steps, Ms]));
    end;
    if Parts.Count = 0 then
      Exit;
    Result := '(function(){var S=[' + string.Join(',', Parts.ToStringArray) + '];' +
      'var N=' + IntToStr(EnsureRange(ACount, 1, 30)) + ',K=2;' +
      'var host=document.createElement("div");' +
      'host.style.cssText="position:fixed;left:0;top:0;width:100vw;height:100vh;' +
        'pointer-events:none;z-index:2147483647;overflow:hidden";' +
      '(document.body||document.documentElement).appendChild(host);' +
      'var vw=innerWidth,vh=innerHeight,L=[];' +
      'for(var i=0;i<N;i++){var a=S[Math.floor(Math.random()*S.length)];' +
        'var d=document.createElement("div");' +
        'd.style.cssText="position:absolute;left:0;top:0;width:"+a.w*K+"px;height:"+a.h*K+' +
          '"px;background-image:url("+a.u+");background-size:"+a.sw*K+"px "+a.sh*K+' +
          '"px;background-repeat:no-repeat;image-rendering:pixelated;will-change:transform";' +
        'host.appendChild(d);' +
        'L.push({d:d,a:a,x:Math.random()*(vw-a.w*K),y:-a.h*K,v:110+Math.random()*150,' +
          'w:Math.random()*6.28,f:Math.random()<0.5?-1:1,t:-Math.random()*2500,k:0,m:0});}' +
      'var last=performance.now();' +
      'function tick(now){var dt=Math.min(100,now-last);last=now;var vivos=0;' +
        'for(var j=0;j<L.length;j++){var n=L[j];if(n.y>vh){continue;}vivos++;n.t+=dt;' +
          'if(n.t<0){n.d.style.display="none";continue;}n.d.style.display="";' +
          'n.y+=n.v*dt/1000;n.w+=dt/400;n.m+=dt;' +
          'while(n.m>=n.a.ms[n.k]){n.m-=n.a.ms[n.k];n.k=(n.k+1)%n.a.st.length;}' +
          'var c=n.a.st[n.k];' +
          'if(c<0){n.d.style.visibility="hidden";}else{n.d.style.visibility="";' +
            'n.d.style.backgroundPosition=(-(c%n.a.c)*(n.a.w+2)*K)+"px "+' +
              '(-Math.floor(c/n.a.c)*(n.a.h+2)*K)+"px";}' +
          'n.d.style.transform="translate("+(n.x+Math.sin(n.w)*30)+"px,"+n.y+"px) scaleX("+n.f+")";}' +
        'if(vivos>0)requestAnimationFrame(tick);else host.remove();}' +
      'requestAnimationFrame(tick);})();';
  finally
    B64.Free;
    Parts.Free;
  end;
end;

procedure TNecoStage.PlayEvent(AIndex: Integer);
begin
  if not FActive or not GShown or (AIndex < 0) or (AIndex >= NecoEventCount) then
    Exit;
  Interrupt;
  FLazy := False;
  RunEvent(AIndex);
  Go;
end;

procedure TNecoStage.PlayAnim(const AName: string);
begin
  if not FActive or not GShown or (Anim(AName) = nil) then
    Exit;
  Interrupt;
  FLazy := False;
  Add(AName);
  Go;
end;

procedure TNecoStage.PlanEvent;
var
  E: TNecoEvent;
  Total, R: Integer;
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
  RunEvent(Ord(E));
end;

procedure TNecoStage.RunEvent(AIndex: Integer);
var
  E: TNecoEvent;
  Spot, X0, Sc: Single;
  Dir: Integer;
begin
  E := TNecoEvent(AIndex);
  // Um ponto qualquer em cima das abas.
  if FSeatX > 140 then
    Spot := 40 + Random(Round(FSeatX - 120))
  else
    Spot := FSeatX;
  // As invocadas vão para o lado das abas (o assento fica na ponta direita).
  X0 := FX;
  if X0 > Width / 2 then
    Dir := -1
  else
    Dir := 1;
  Sc := RefScale;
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
        // Passeia até um ponto das abas (às vezes mergulhando), faz alguma coisa lá e volta.
        if Random(3) = 0 then
          AddDive(Spot)
        else
          AddGoto(Spot, False);
        Add(Pick(['lookback', 'sway', 'pose', 'phone', 'crab', 'shubaba', 'kiai', 'dance2', 'salute',
          'catpunch', 'kicks']));
      end;
    evNapAway:
      begin
        // Tira um cochilo em cima de uma aba.
        if Random(3) = 0 then
          AddDive(Spot)
        else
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
    evRoll: AddAttack('roll', Dir, 0, nil);
    evFire2: AddAttack('fire2', Dir, 0, nil);
    evBigFace: Add('bigface');
    evKicks: AddAttack('kicks', Dir, 0, nil);
    evDive:
      begin
        // Mergulha e sai lá nas abas.
        AddDive(Spot);
        Add(Pick(['hooray', 'kiai', 'salute', 'lookback', 'point']));
      end;
    evCatPunch: AddAttack('catpunch', Dir, 0, nil);
    evGang:
      begin
        // "Chegou a vez de vocês!": três Necos saem rolando para as abas.
        AddAttack('summon', Dir, 180,
          procedure
          begin
            // Viram foguete e só param no fim das abas.
            Summon('m_rocket', X0 + Dir * 10 * Sc, Dir * 260, Dir, 0);
            Summon('m_rocket', X0 + Dir * 10 * Sc, Dir * 320, Dir, 180);
            Summon('m_rocket', X0 + Dir * 10 * Sc, Dir * 380, Dir, 360);
          end);
        Add('salute');
      end;
    evPhoneRush:
      begin
        // Liga pedindo reforço: uma fila de Necos passa correndo.
        AddAttack('phoneex', Dir, 450,
          procedure
          var
            I, N: Integer;
            From: Single;
          begin
            N := 3 + Random(3);
            // Vêm de trás dela (de fora da faixa) e atravessam tudo.
            if Dir < 0 then
              From := Width + 30
            else
              From := -30;
            for I := 0 to N - 1 do
              Summon('m_run', From, Dir * (230 + Random(80)), Dir, I * 260);
          end);
        Add('point');
      end;
    evFlyCall:
      begin
        AddAttack('callfly', Dir, 300,
          procedure
          begin
            Summon('m_fly', X0, Dir * 110, Dir, 0, 0, 16);
          end);
        Add('cheer');
      end;
    evDanceParty:
      begin
        // Duas Necos brotam do chão do lado dela e festejam juntas.
        AddAttack('kiai', Dir, 200,
          procedure
          begin
            Summon('m_pop', X0 + Dir * 34 * Sc, 0, -Dir, 0, 3400);
            Summon('m_pop', X0 + Dir * 64 * Sc, 0, -Dir, 250, 3200);
          end);
        Add('dance2');
      end;
    evPrincess:
      begin
        AddAttack('phoneex', Dir, 450,
          procedure
          begin
            // A Archetype: Earth chega e solta a coluna de luz.
            Summon('m_earth', X0 + Dir * 70 * Sc, 0, -Dir, 0);
          end);
        Add('salute');
        Add('hooray');
      end;
    evShadowCall:
      begin
        AddAttack('phoneex', Dir, 450,
          procedure
          var
            From: Single;
          begin
            if Dir < 0 then
              From := Width + 80
            else
              From := -80;
            Summon('m_shadow', From, Dir * 200, Dir, 0);
          end);
        Add('lookback');
      end;
    evGiant:
      begin
        Add('charge');
        AddAttack('kiai', Dir, 100,
          procedure
          begin
            Summon('m_giant', X0 + Dir * 70 * Sc, 0, -Dir, 0, 1600);
          end);
        Add('victory');
      end;
    evTrain:
      begin
        // Trem de Necos: três pulando atravessam a faixa inteira.
        AddAttack('summon', Dir, 180,
          procedure
          var
            From: Single;
          begin
            if Dir < 0 then
              From := Width + 30
            else
              From := -30;
            Summon('m_fly', From, Dir * 150, Dir, 0, 0, 14);
            Summon('m_fly', From, Dir * 150, Dir, 300, 0, 14);
            Summon('m_fly', From, Dir * 150, Dir, 600, 0, 14);
          end);
        Add('cheer');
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
        Add(Pick(['fire', 'beam', 'kick', 'punch', 'kicks', 'bigface', 'fire2']));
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
    FMinions.Clear;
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
  if (A <> nil) and (A.FloorY > FloorLine) and (FloorLine > 0) then
    Result := FloorLine / A.FloorY;
end;

function TNecoStage.FloorLine: Single;
begin
  if (FFloor > 0) and (FFloor < Height) then
    Result := FFloor
  else
    Result := Height;
end;

procedure TNecoStage.SetFloor(AValue: Single);
begin
  if SameValue(FFloor, AValue, 0.01) then
    Exit;
  FFloor := AValue;
  Repaint;
end;

function TNecoStage.AnimRect(A: TNecoAnim; AX: Single; AFace: Integer; ALift: Single;
  out AScale: Single): TRectF;
var
  Sc, SS, L, Feet: Single;
begin
  Sc := RefScale;
  if A.Deep > 0 then
  begin
    // Grande demais para a faixa: desce até a base do palco (a barra de favoritos) e,
    // se ainda não couber, encolhe.
    if (A.Deep = 1) and (A.H * Sc > Height) and (A.H > 0) then
      Sc := Height / A.H;
    Feet := Height - (A.H - A.FloorY) * Sc;
  end
  else
    Feet := FloorLine;
  Feet := Feet - ALift;
  // Virada para a esquerda, o desenho é espelhado em torno dos pés.
  if AFace >= 0 then
    L := AX - A.AnchorX * Sc
  else
    L := AX - (A.W - A.AnchorX) * Sc;
  Result := TRectF.Create(L, Feet - A.FloorY * Sc, L + A.W * Sc, Feet + (A.H - A.FloorY) * Sc);
  // Alinha ao pixel físico: sem isso o pixel art fica tremido.
  if Scene <> nil then
    SS := Scene.GetSceneScale
  else
    SS := 1;
  if SS <= 0 then
    SS := 1;
  Result.Offset(Round(Result.Left * SS) / SS - Result.Left, Round(Result.Top * SS) / SS - Result.Top);
  AScale := Sc;
end;

function TNecoStage.ActorRect: TRectF;
var
  Sc: Single;
begin
  if FPlay.Anim = nil then
    Exit(TRectF.Empty);
  Result := AnimRect(FPlay.Anim, FX, FFace, 0, Sc);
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
  Hit: TProc;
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
  Changed := FMinions.Count > 0;
  if Changed then
    TickMinions(Dt);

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
    if Assigned(FStep.OnHit) and (FStepMs >= FStep.HitMs) then
    begin
      Hit := FStep.OnHit;
      FStep.OnHit := nil;
      Hit();
      // O acerto pode ter interrompido o roteiro.
      if not FInStep then
        Exit;
    end;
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

procedure TNecoStage.DrawActor(AAnim: TNecoAnim; ACell: Integer; AX: Single; AFace: Integer;
  ALift: Single);
var
  R: TRectF;
  SS, Sc, Cx: Single;
  Exact: Boolean;
  St: TCanvasSaveState;
begin
  if (AAnim = nil) or (AAnim.Sheet = nil) or (ACell < 0) then
    Exit;
  R := AnimRect(AAnim, AX, AFace, ALift, Sc);
  if Scene <> nil then
    SS := Scene.GetSceneScale
  else
    SS := 1;
  if SS <= 0 then
    SS := 1;
  // Escala inteira em pixel físico: vizinho mais próximo (nítido). Senão, bilinear.
  Sc := Sc * SS;
  Exact := Abs(Sc - Round(Sc)) < 0.01;
  if AFace >= 0 then
    Canvas.DrawBitmap(AAnim.Sheet, AAnim.SourceRect(ACell), R, AbsoluteOpacity, Exact)
  else
  begin
    Cx := (R.Left + R.Right) / 2;
    St := Canvas.SaveState;
    try
      Canvas.MultiplyMatrix(TMatrix.CreateTranslation(-Cx, 0) * TMatrix.CreateScaling(-1, 1) *
        TMatrix.CreateTranslation(Cx, 0));
      Canvas.DrawBitmap(AAnim.Sheet, AAnim.SourceRect(ACell), R, AbsoluteOpacity, Exact);
    finally
      Canvas.RestoreState(St);
    end;
  end;
end;

procedure TNecoStage.Paint;
var
  I: Integer;
  M: TNecoMinion;
  Lift, Period: Single;
begin
  if not FActive or not GShown or (FPlay.Anim = nil) or (FPlay.Anim.Sheet = nil) then
    Exit;
  if Assigned(FCanAnimate) and not FCanAnimate() then
    Exit;
  // As invocadas ficam atrás dela.
  for I := 0 to FMinions.Count - 1 do
  begin
    M := FMinions[I];
    if M.DelayMs > 0 then
      Continue;
    Lift := 0;
    if M.HopH > 0 then
    begin
      // Um arco por passada da animação (o pulo do sprite casa com o do motor).
      Period := Max(200, SumInt(M.Play.Anim.StepMs));
      Lift := M.HopH * RefScale * Abs(Sin(Pi * Frac(M.AgeMs / Period)));
    end;
    DrawActor(M.Play.Anim, M.Play.Cell, M.X, M.Face, Lift);
  end;
  DrawActor(FPlay.Anim, FPlay.Cell, FX, FFace, 0);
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
