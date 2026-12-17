unit Neco.Mascot.Stage;

{ O palco: um controle transparente por cima da faixa de abas (HitTest = False: os cliques
  passam para as abas; quem encaminha os cliques nela é o form).

  No palco mora uma personagem (Character, a da configuração) num "assento" (SeatX). O
  roteiro de cada Neco é do TNecoActor; aqui ficam o relógio, o desenho do elenco inteiro
  (invocadas atrás, visitantes, a dona na frente) e o humor:
  - de vez em quando ela faz uma aparição sozinha (repertório da personagem); o form pode
    trocar a aparição por uma pegadinha (OnPrank);
  - clique: reage, e a reação piora a cada clique seguido (Poke); arrastar: ela fica
    pendurada no mouse e, solta com força, sai voando;
  - estado de fundo: parada, carregando página, ou deitada quando o computador está sem
    uso há um tempo.
  O form monta as pegadinhas com o mesmo roteiro (AddAct, AddGoto...) e diz como desfazer
  (Cleanup): clicar nela no meio de uma pegadinha desfaz.

  Custos: um TTimer de 40 ms; só redesenha quando o quadro ou a posição mudam. Com a
  janela minimizada o timer cai para 1 s e não desenha nada. }

interface

uses
  System.SysUtils, System.Classes, System.Types, System.UITypes, System.Diagnostics,
  FMX.Types, FMX.Controls, FMX.Graphics,
  Neco.Mascot.Anim, Neco.Mascot.Acts, Neco.Mascot.Actor, Neco.Mascot.Character;

type
  TNecoStage = class(TControl)
  private
    FTimer: TTimer;
    FClock: TStopwatch;
    FLastMs: Int64;
    FCast: TNecoCast;
    FChar: TNecoCharacter;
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
    // clique e arrasto
    FPressed: Boolean;
    FPressX, FGrabDX, FDragX, FVel: Single;
    FDragMs: Int64;
    FPokes: Integer;
    FLastPokeMs: Int64;
    FFloor: Single;
    function Host: TNecoActor;
    procedure UpdateLane;
    procedure DrawActor(AAnim: TNecoAnim; ACell: Integer; AX: Single; AFace: Integer;
      ALift, AScale: Single; AKeepIn: Boolean = False; AOnFloor: Boolean = False);
    function AnimRect(A: TNecoAnim; AX: Single; AFace: Integer; ALift, ARef: Single;
      out AScale: Single; AKeepIn: Boolean = False; AOnFloor: Boolean = False): TRectF;
    function KeepHostIn: Boolean;
    function FloorLine: Single;
    procedure SetFloor(AValue: Single);
    procedure Tick(Sender: TObject);
    function BaseAnim: string;
    procedure UpdateRest(APlay: Boolean);
    procedure PlanEvent;
    procedure RunEvent(AIndex: Integer);
    procedure ScheduleNext(ANow: Int64; AFirst: Boolean = False);
    function ActorRect: TRectF;
    function CanSound: Boolean;
    function GetSeatX: Single;
    procedure SetSeatX(AValue: Single);
    function GetActorX: Single;
    procedure SetLoading(AValue: Boolean);
    function GetBusy: Boolean;
    function GetCleanup: TProc;
    procedure SetCleanup(const AValue: TProc);
    procedure SetCharacter(AValue: TNecoCharacter);
    function Shown: Boolean;
  protected
    procedure Paint; override;
    procedure Resize; override;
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
    /// Uma reação avulsa (ex.: naTurn ao favoritar), se ela estiver à toa.
    procedure Perform(AAct: TNecoAct);
    /// Liga ou desliga a Neco da faixa (configuração "Mostrar a Neco").
    procedure SetShown(AValue: Boolean);
    /// Para o roteiro na hora, encerra a cena (visitantes somem) e desfaz a pegadinha em
    /// andamento (Cleanup).
    procedure Interrupt;
    /// Levou um tapa (ex.: fechou a aba que ela segurava): sai voando para ADir (-1/1).
    procedure Knock(ADir: Integer);

    { Roteiro da dona da faixa (ver TNecoActor). }
    /// A personagem faz essa ação?
    function Can(AAct: TNecoAct): Boolean;
    procedure AddAct(AAct: TNecoAct; AMinMs: Integer = 0; const AOnDone: TProc = nil);
    /// Golpe de uma ação, virada para AFace; AOnHit roda quando o golpe acerta (HitMs da ação).
    procedure AddActAttack(AAct: TNecoAct; AFace: Integer; const AOnHit: TProc);
    /// Até onde o golpe à distância da ação alcança, a partir dos pés (coordenadas do controle).
    function Reach(AAct: TNecoAct): Single;
    procedure AddGoto(AX: Single; ARun: Boolean; const AOnMove: TProc<Single> = nil;
      const AOnDone: TProc = nil);
    procedure AddRunTo(AX: Single; ARun: Boolean = True);
    procedure AddDive(AX: Single);
    /// Começa o roteiro (se ela não estiver no meio de um passo).
    procedure Go;
    /// Some com as Necos invocadas.
    procedure ClearSummons;
    /// Catálogo (menu do botão direito): faz a aparição AIndex da personagem agora.
    procedure PlayEvent(AIndex: Integer);
    /// Catálogo: toca uma animação avulsa agora (nome de Character.AnimNames).
    procedure PlayAnim(const AName: string);
    /// Menu do botão direito: o item AIndex do menu da personagem.
    procedure PlayMenu(AIndex: Integer);

    /// A personagem que mora na faixa (troca na hora; a cena em andamento acaba).
    property Character: TNecoCharacter read FChar write SetCharacter;
    /// Linha do chão (a base da faixa das abas). O controle pode ser mais alto que ela:
    /// as animações grandes (Deep) descem até a base dele. 0 = a base do controle.
    property Floor: Single read FFloor write SetFloor;
    /// Centro do assento, em coordenadas do controle.
    property SeatX: Single read GetSeatX write SetSeatX;
    /// Onde ela está agora (pés), em coordenadas do controle.
    property ActorX: Single read GetActorX;
    property Loading: Boolean read FLoading write SetLoading;
    /// Ocupada: roteiro em andamento, cena com visitantes, ou o mouse está com ela.
    property Busy: Boolean read GetBusy;
    /// O botão do mouse foi apertado em cima dela e ainda não soltou.
    property Pressed: Boolean read FPressed;
    /// Como desfazer a pegadinha em andamento (chamado no Interrupt). Some sozinho quando
    /// o roteiro termina e ela volta ao assento.
    property Cleanup: TProc read GetCleanup write SetCleanup;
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

implementation

uses
  System.Math, System.Math.Vectors, Neco.Mascot.Config;

const
  CTickMs = 40;
  CIdleTickMs = 1000;
  CLazyAfterMs = 120000;       // computador sem uso há 2 min: a Neco deita
  CCheerGapMs = 60000;         // no máximo uma comemoração por minuto
  CPokeGapMs = 3000;           // cliques mais espaçados que isso recomeçam a contagem
  CDragStart = 5;              // px até o clique virar arrasto
  CThrowSpeed = 300;           // solta mais rápido que isso: sai voando

  // Intervalo entre aparições, por nível de bagunça: primeira (mín, faixa), depois (mín, faixa).
  CFirstMin: array[0..2] of Integer = (30000, 20000, 8000);
  CFirstRange: array[0..2] of Integer = (30000, 20000, 12000);
  CEventMin: array[0..2] of Integer = (60000, 35000, 15000);
  CEventRange: array[0..2] of Integer = (120000, 65000, 30000);

{ TNecoStage }

constructor TNecoStage.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  HitTest := False;
  FChar := NecoCurrentCharacter;
  FCast := TNecoCast.Create(FChar);
  FCast.OnChanged :=
    procedure
    begin
      Repaint;
    end;
  FCast.OnCanSound := CanSound;
  FActive := (FChar <> nil) and FChar.Available;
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
  UpdateLane;
  if FActive then
    UpdateRest(True);
end;

destructor TNecoStage.Destroy;
begin
  Stop;
  FCast.Free;
  inherited;
end;

function TNecoStage.Host: TNecoActor;
begin
  Result := FCast.Host;
end;

procedure TNecoStage.Stop;
begin
  if FTimer <> nil then
    FTimer.Enabled := False;
end;

function TNecoStage.Shown: Boolean;
begin
  Result := NecoShown;
end;

procedure TNecoStage.UpdateLane;
begin
  FCast.Width := Width;
  FCast.Height := Height;
  FCast.FloorLine := FloorLine;
  FCast.Enabled := FActive and Shown;
end;

procedure TNecoStage.Resize;
begin
  inherited;
  UpdateLane;
end;

procedure TNecoStage.ScheduleNext(ANow: Int64; AFirst: Boolean);
begin
  if FDemo then
    FNextEventMs := ANow + 4000 + Random(4000)
  else if AFirst then
    FNextEventMs := ANow + CFirstMin[NecoChaos] + Random(CFirstRange[NecoChaos])
  else
    FNextEventMs := ANow + CEventMin[NecoChaos] + Random(CEventRange[NecoChaos]);
end;

function TNecoStage.BaseAnim: string;
begin
  if FLoading then
    Result := FChar.AnimFor(naLoading)
  else if FLazy then
    Result := FLazyAnim
  else
    Result := FChar.AnimFor(naIdle);
end;

procedure TNecoStage.UpdateRest(APlay: Boolean);
begin
  Host.Rest := BaseAnim;
  if APlay then
    Host.PlayRest;
end;

function TNecoStage.CanSound: Boolean;
begin
  Result := NecoSound and Shown and (not Assigned(FCanAnimate) or FCanAnimate());
end;

function TNecoStage.GetBusy: Boolean;
begin
  Result := Host.Busy or FPressed or (FCast.GuestCount > 0);
end;

function TNecoStage.GetSeatX: Single;
begin
  Result := FCast.SeatX;
end;

function TNecoStage.GetActorX: Single;
begin
  Result := Host.X;
end;

function TNecoStage.GetCleanup: TProc;
begin
  Result := Host.Cleanup;
end;

procedure TNecoStage.SetCleanup(const AValue: TProc);
begin
  Host.Cleanup := AValue;
end;

procedure TNecoStage.SetCharacter(AValue: TNecoCharacter);
begin
  if (AValue = nil) or (AValue = FChar) then
    Exit;
  FPressed := False;
  Host.Held := False;
  Interrupt;
  FCast.ClearSummons;
  FChar := AValue;
  Host.Character := AValue;
  FActive := FChar.Available;
  FTimer.Enabled := FActive;
  FLastEvent := -1;
  Host.X := FCast.SeatX;
  Host.Face := 1;
  UpdateLane;
  if FActive then
    UpdateRest(True);
  Repaint;
end;

function TNecoStage.Can(AAct: TNecoAct): Boolean;
begin
  Result := FActive and FChar.Can(AAct);
end;

procedure TNecoStage.AddAct(AAct: TNecoAct; AMinMs: Integer; const AOnDone: TProc);
begin
  Host.AddAct(AAct, AMinMs, AOnDone);
end;

procedure TNecoStage.AddActAttack(AAct: TNecoAct; AFace: Integer; const AOnHit: TProc);
begin
  Host.AddActAttack(AAct, AFace, AOnHit);
end;

function TNecoStage.Reach(AAct: TNecoAct): Single;
begin
  Result := FChar.Act(AAct).ReachPx * Host.Scale;
end;

procedure TNecoStage.AddGoto(AX: Single; ARun: Boolean; const AOnMove: TProc<Single>;
  const AOnDone: TProc);
begin
  Host.AddGoto(AX, ARun, AOnMove, AOnDone);
end;

procedure TNecoStage.AddRunTo(AX: Single; ARun: Boolean);
begin
  Host.AddRunTo(AX, ARun);
end;

procedure TNecoStage.AddDive(AX: Single);
begin
  Host.AddDive(AX);
end;

procedure TNecoStage.ClearSummons;
begin
  FCast.ClearSummons;
end;

procedure TNecoStage.Go;
begin
  if FActive and Shown then
    Host.Go;
end;

procedure TNecoStage.Interrupt;
begin
  FCast.EndScene;
  Host.Interrupt;
end;

procedure TNecoStage.Knock(ADir: Integer);
begin
  if not FActive or not Shown then
    Exit;
  Interrupt;
  Host.AddFly(ADir * 900);
  Host.AddAct(naGetUp);
  Go;
end;

procedure TNecoStage.PlayEvent(AIndex: Integer);
begin
  if not FActive or not Shown or (AIndex < 0) or (AIndex >= FChar.EventCount) then
    Exit;
  Interrupt;
  FLazy := False;
  UpdateRest(False);
  RunEvent(AIndex);
  Go;
end;

procedure TNecoStage.PlayAnim(const AName: string);
begin
  if not FActive or not Shown or (FChar.Anim(AName) = nil) then
    Exit;
  Interrupt;
  FLazy := False;
  UpdateRest(False);
  Host.Add(AName);
  Go;
end;

procedure TNecoStage.PlayMenu(AIndex: Integer);
var
  C: TNecoEventCtx;
begin
  if not FActive or not Shown or (AIndex < 0) or (AIndex >= FChar.MenuCount) then
    Exit;
  Interrupt;
  FLazy := False;
  UpdateRest(False);
  C := Default(TNecoEventCtx);
  C.Spot := FCast.SeatX;
  C.X0 := Host.X;
  C.Dir := 1;
  C.Sc := Host.Scale;
  FChar.Menu(AIndex).Build(FCast, Host, C);
  Go;
end;

procedure TNecoStage.PlanEvent;
var
  I, Total, R, N, Pick, Ready: Integer;
  W: TArray<Integer>;
begin
  // Sorteio pelo peso, sem repetir a última. Aparição que precisa de uma visitante que não
  // está aqui sai do sorteio.
  N := FChar.EventCount;
  SetLength(W, N);
  Total := 0;
  Ready := 0;
  for I := 0 to N - 1 do
  begin
    if FChar.EventReady(I) then
      W[I] := Max(0, FChar.EventDef(I).Weight)
    else
      W[I] := 0;
    Inc(Total, W[I]);
    if W[I] > 0 then
      Inc(Ready);
  end;
  if Total = 0 then
    Exit;
  repeat
    R := Random(Total);
    Pick := 0;
    while R >= W[Pick] do
    begin
      Dec(R, W[Pick]);
      Inc(Pick);
    end;
  until (Pick <> FLastEvent) or (Ready < 2);
  FLastEvent := Pick;
  RunEvent(Pick);
end;

procedure TNecoStage.RunEvent(AIndex: Integer);
var
  C: TNecoEventCtx;
begin
  C := Default(TNecoEventCtx);
  // Um ponto qualquer em cima das abas.
  if FCast.SeatX > 140 then
    C.Spot := 40 + Random(Round(FCast.SeatX - 120))
  else
    C.Spot := FCast.SeatX;
  // As invocadas vão para o lado das abas (o assento fica na ponta direita).
  C.X0 := Host.X;
  if C.X0 > Width / 2 then
    C.Dir := -1
  else
    C.Dir := 1;
  C.Sc := Host.Scale;
  FChar.EventDef(AIndex).Build(FCast, Host, C);
end;

procedure TNecoStage.Poke;
var
  T: Int64;
  WasPrank: Boolean;
begin
  if not FActive or not Shown then
    Exit;
  T := FClock.ElapsedMilliseconds;
  if T - FLastPokeMs > CPokeGapMs then
    FPokes := 0;
  FLastPokeMs := T;
  Inc(FPokes);
  WasPrank := Assigned(Host.Cleanup);
  Interrupt;
  FLazy := False;
  UpdateRest(False);
  if WasPrank then
  begin
    // Pegou no flagra: a pegadinha foi desfeita e ela reclama.
    Host.AddAct(naCaught);
    Host.AddAct(naKiai);
  end
  else
    case FPokes of
      1: Host.AddAct(naPoke1);
      2, 3: Host.AddAct(naPoke2);
      4: Host.AddAct(naPoke3);
    else
      FPokes := 0;
      // Vingança.
      if not (Assigned(FOnRevenge) and FOnRevenge()) then
      begin
        Host.AddAct(naCharge);
        Host.AddAct(naRevenge);
      end;
    end;
  Go;
end;

procedure TNecoStage.PressAt(X: Single);
begin
  if not FActive or not Shown then
    Exit;
  FPressed := True;
  FPressX := X;
  FGrabDX := Host.X - X;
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
  if not Host.Held then
  begin
    if Abs(X - FPressX) < CDragStart then
      Exit;
    // Virou arrasto: ela larga o que estava fazendo e fica pendurada.
    Interrupt;
    Host.Held := True;
    FLazy := False;
    UpdateRest(False);
    Host.Play(FChar.AnimFor(naHeld));
  end;
  T := FClock.ElapsedMilliseconds;
  Dt := Max(1, T - FDragMs);
  FVel := 0.5 * FVel + 0.5 * ((X - FDragX) * 1000 / Dt);
  FDragX := X;
  FDragMs := T;
  Host.X := EnsureRange(X + FGrabDX, 8, FCast.RightLimit);
  if FVel < -20 then
    Host.Face := -1
  else if FVel > 20 then
    Host.Face := 1;
  Repaint;
end;

procedure TNecoStage.ReleaseAt(X: Single);
begin
  if not FPressed then
    Exit;
  FPressed := False;
  if not Host.Held then
  begin
    Poke;
    Exit;
  end;
  Host.Held := False;
  // Parou de mexer antes de soltar: cai ali mesmo.
  if FClock.ElapsedMilliseconds - FDragMs > 120 then
    FVel := 0;
  if Abs(FVel) >= CThrowSpeed then
  begin
    Host.AddFly(FVel);
    Host.AddAct(naGetUp);
  end
  else
    Host.AddAct(naDropped);
  Go;
end;

procedure TNecoStage.Celebrate(AForce: Boolean);
var
  T: Int64;
begin
  T := FClock.ElapsedMilliseconds;
  if not FActive or not Shown or Busy or
    (not AForce and (T - FLastCheerMs < CCheerGapMs)) then
    Exit;
  FLastCheerMs := T;
  FLazy := False;
  UpdateRest(False);
  Host.AddAct(naCelebrate);
  Go;
end;

procedure TNecoStage.Perform(AAct: TNecoAct);
begin
  if not FActive or not Shown or Busy then
    Exit;
  FLazy := False;
  UpdateRest(False);
  Host.AddAct(AAct);
  Go;
end;

procedure TNecoStage.SetShown(AValue: Boolean);
begin
  NecoSetShown(AValue);
  UpdateLane;
  if not AValue then
  begin
    FCast.ClearSummons;
    // Some na hora, mesmo no meio de uma aparição (e desfaz a pegadinha).
    FPressed := False;
    Host.Held := False;
    Interrupt;
    Host.X := FCast.SeatX;
    Host.Face := 1;
    if FActive then
      UpdateRest(True);
  end;
  Repaint;
end;

procedure TNecoStage.SetSeatX(AValue: Single);
begin
  if SameValue(FCast.SeatX, AValue, 0.01) then
    Exit;
  FCast.SeatX := AValue;
  // Parada no assento: acompanha. Andando por aí: o roteiro a traz de volta.
  if not Busy then
  begin
    Host.X := AValue;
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
  if FActive then
    UpdateRest(not Busy);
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
  UpdateLane;
  Repaint;
end;

function TNecoStage.AnimRect(A: TNecoAnim; AX: Single; AFace: Integer; ALift, ARef: Single;
  out AScale: Single; AKeepIn, AOnFloor: Boolean): TRectF;
var
  Sc, SS, L, Feet, Top: Single;
begin
  Sc := ARef;
  if (A.Deep = 3) and (A.FloorY > 0) then
  begin
    // Bicho alto (o cervo): no máximo o dobro da altura do chão, com os pés descendo só o
    // que for preciso para a cabeça não sair pelo alto da janela.
    Sc := Min(Sc, 2 * FloorLine / A.FloorY);
    Feet := Min(Max(FloorLine, A.FloorY * Sc), Height - (A.H - A.FloorY) * Sc);
  end
  else if A.Deep > 0 then
  begin
    // Grande demais para a faixa: desce até a base do palco (a barra de favoritos) e,
    // se ainda não couber, encolhe.
    if (A.Deep = 1) and (A.H * Sc > Height) and (A.H > 0) then
      Sc := Height / A.H;
    Feet := Height - (A.H - A.FloorY) * Sc;
  end
  else
  begin
    Feet := FloorLine;
    // Alta demais para caber acima do chão (sairia cortada no alto da janela). Bicho
    // invocado (AOnFloor) encolhe e continua correndo na linha das abas, onde estão as
    // Necos que ele atropela. As outras descem o quanto precisar, até a base do palco
    // (barra de endereço e favoritos); se nem assim couber, encolhem.
    if AOnFloor then
    begin
      if (A.FloorY > 0) and (A.FloorY * Sc > Feet) then
        Sc := Feet / A.FloorY;
    end
    else if (A.H > 0) and (Height > 0) then
    begin
      if A.H * Sc > Height then
        Sc := Height / A.H;
      Top := Feet - A.FloorY * Sc;
      if Top < 0 then
        Feet := Min(Feet - Top, Height - (A.H - A.FloorY) * Sc);
    end;
  end;
  Feet := Feet - ALift;
  // Virada para a esquerda, o desenho é espelhado em torno dos pés.
  if AFace >= 0 then
    L := AX - A.AnchorX * Sc
  else
    L := AX - (A.W - A.AnchorX) * Sc;
  Result := TRectF.Create(L, Feet - A.FloorY * Sc, L + A.W * Sc, Feet + (A.H - A.FloorY) * Sc);
  // A dona parada no lugar não sai da janela pelos lados: o desenho largo (golpe com
  // efeito, bicho grande) é empurrado para dentro. Quem atravessa ou entra de fora não.
  if AKeepIn and (Result.Width <= Width) then
  begin
    if Result.Right > Width then
      Result.Offset(Width - Result.Right, 0)
    else if Result.Left < 0 then
      Result.Offset(-Result.Left, 0);
  end;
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
  if Host.Player.Anim = nil then
    Exit(TRectF.Empty);
  Result := AnimRect(Host.Player.Anim, Host.X, Host.Face, 0, Host.Scale, Sc, KeepHostIn);
end;

function TNecoStage.KeepHostIn: Boolean;
begin
  // Atravessando a faixa ela sai de propósito por um lado e volta pelo outro.
  Result := not Host.Crossing;
end;

function TNecoStage.HitActor(const APoint: TPointF): Boolean;
var
  R: TRectF;
begin
  Result := False;
  if not FActive or not Shown or (Host.Player.Anim = nil) or Host.Crossing then
    Exit;
  R := ActorRect;
  R.Inflate(-4, -2);
  Result := R.Contains(APoint);
end;

procedure TNecoStage.Tick(Sender: TObject);
var
  T: Int64;
  Dt: Double;
  Changed: Boolean;
  Lazy: Boolean;
begin
  T := FClock.ElapsedMilliseconds;
  Dt := Min(T - FLastMs, 250);
  FLastMs := T;

  if not Shown or (Assigned(FCanAnimate) and not FCanAnimate()) then
  begin
    FTimer.Interval := CIdleTickMs;
    Exit;
  end;
  FTimer.Interval := CTickMs;
  UpdateLane;

  // O botão foi solto sem o aviso chegar (soltou fora da janela, perdeu o foco): solta
  // ela também, senão a Neco fica "segurada" para sempre.
  if FPressed and not NecoHostButtonDown then
    ReleaseAt(FDragX);

  // Computador sem uso: deita. Mexeu: levanta. (confere 1x por segundo)
  if T - FLastIdleCheckMs >= 1000 then
  begin
    FLastIdleCheckMs := T;
    Lazy := (NecoHostIdleMs >= CLazyAfterMs) and not FLoading;
    if Lazy <> FLazy then
    begin
      FLazy := Lazy;
      if Lazy then
        FLazyAnim := FChar.AnimFor(naLazy);
      UpdateRest(not Busy);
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

  if Host.Player.Anim = nil then
    Exit;
  Changed := FCast.Tick(Dt);
  if Host.Tick(Dt, CanSound) then
    Changed := True;
  if Changed then
    Repaint;
end;

procedure TNecoStage.DrawActor(AAnim: TNecoAnim; ACell: Integer; AX: Single; AFace: Integer;
  ALift, AScale: Single; AKeepIn, AOnFloor: Boolean);
var
  R: TRectF;
  SS, Sc, Cx: Single;
  Exact: Boolean;
  St: TCanvasSaveState;
begin
  if (AAnim = nil) or (AAnim.Sheet = nil) or (ACell < 0) then
    Exit;
  R := AnimRect(AAnim, AX, AFace, ALift, AScale, Sc, AKeepIn, AOnFloor);
  if Scene <> nil then
    SS := Scene.GetSceneScale
  else
    SS := 1;
  if SS <= 0 then
    SS := 1;
  // Pixel art em escala inteira de pixel físico: vizinho mais próximo (nítido). Senão, bilinear.
  Sc := Sc * SS;
  Exact := AAnim.Pixel and (Abs(Sc - Round(Sc)) < 0.01);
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
  G: TNecoActor;
  Lift, Period, Sc: Single;
begin
  if not FActive or not Shown or (Host.Player.Anim = nil) or (Host.Player.Anim.Sheet = nil) then
    Exit;
  if Assigned(FCanAnimate) and not FCanAnimate() then
    Exit;
  // As invocadas ficam atrás de todas.
  for I := 0 to FCast.Minions.Count - 1 do
  begin
    M := FCast.Minions[I];
    if M.DelayMs > 0 then
      Continue;
    Sc := FCast.ScaleFor(M.Char);
    Lift := 0;
    if M.HopH > 0 then
    begin
      // Um arco por passada da animação (o pulo do sprite casa com o do motor).
      Period := Max(200, M.Play.Anim.TotalMs);
      Lift := M.HopH * Sc * Abs(Sin(Pi * Frac(M.AgeMs / Period)));
    end;
    DrawActor(M.Play.Anim, M.Play.Cell, M.X, M.Face, Lift, Sc, False, True);
  end;
  // Visitantes atrás da dona.
  for I := 0 to FCast.GuestCount - 1 do
  begin
    G := FCast.Guests[I];
    if not G.Gone then
      DrawActor(G.Player.Anim, G.Player.Cell, G.X, G.Face, 0, G.Scale);
  end;
  DrawActor(Host.Player.Anim, Host.Player.Cell, Host.X, Host.Face, 0, Host.Scale, KeepHostIn);
end;

end.
