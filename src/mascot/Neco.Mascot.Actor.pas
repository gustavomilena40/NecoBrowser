unit Neco.Mascot.Actor;

{ Atores e elenco: quem está na faixa e o que cada um está fazendo. Sem FMX: o palco
  (Neco.Mascot.Stage) dá a geometria, o relógio e desenha.

  TNecoActor segue um roteiro (fila de passos):
  - parada (nmStay), atravessando a faixa (nmCross), indo até um ponto (nmGoto, olhando
    para onde vai) ou voando depois de arremessada (nmFly, quica nas bordas);
  - ações conjuntas: nmWait segura o ator até outro dar o sinal (nmCue / TNecoCast.Cue).
  A dona da faixa (Host) volta para o assento quando o roteiro acaba; uma visitante
  (Guest) vai embora (some) quando o roteiro dela acaba.

  TNecoCast é a cena: a dona, as visitantes (atores completos, de outra personagem ou da
  mesma), as invocadas (TNecoMinion: só enfeite, andam sozinhas e somem) e os sinais. }

interface

uses
  System.SysUtils, System.Classes, System.Types, System.Generics.Collections,
  Neco.Mascot.Anim, Neco.Mascot.Acts;

type
  TNecoMove = (nmStay, nmCross, nmGoto, nmFly, nmWait, nmCue);

  TNecoStep = record
    Anim: string;
    Move: TNecoMove;
    Speed: Single;    // px lógicos por segundo; nmFly: velocidade inicial, com sinal
    TargetX: Single;  // nmGoto
    MinMs: Integer;   // > 0: o passo dura isso (nmWait: desiste depois disso); 0: uma passada
    OnMove: TProc<Single>; // a cada quadro, com a posição dela (carregar uma aba)
    OnDone: TProc;
    Face: Integer;    // nmStay/nmWait: 1/-1 = vira para a direita/esquerda antes; 0 = como está
    HitMs: Integer;   // OnHit roda quando o passo chega a esse tempo (o golpe acerta)
    OnHit: TProc;
    Cue: string;      // nmWait: o sinal que espera; nmCue: o sinal que dá
  end;

  TNecoCast = class;

  TNecoActor = class
  private
    FCast: TNecoCast;
    FChar: TNecoCharacterBase;
    FGuest: Boolean;
    FPlay: TNecoPlayer;
    FX: Single;
    FFace: Integer; // 1 = olhando para a direita (o lado dos sprites), -1 = esquerda
    FStep: TNecoStep;
    FInStep: Boolean;
    FStepMs: Double;
    FFlyVel: Single;
    FQueue: TQueue<TNecoStep>;
    FCleanup: TProc;
    FHeld: Boolean;
    FGone: Boolean;
    FRest: string;
    procedure NextStep;
    procedure StepDone;
    function GetBusy: Boolean;
    function GetCrossing: Boolean;
  public
    constructor Create(ACast: TNecoCast; AChar: TNecoCharacterBase; AGuest: Boolean);
    destructor Destroy; override;
    /// Toca a animação agora (nome que não existe vira 'idle').
    procedure Play(const AName: string);
    /// Toca a animação de descanso (Rest).
    procedure PlayRest;
    /// Escala do desenho (a mesma em todas as animações da personagem).
    function Scale: Single;

    { Roteiro: enfileira passos e chama Go. Animação que não existe vira 'idle' (o OnDone
      roda do mesmo jeito). }
    procedure Add(const AAnim: string; AMinMs: Integer = 0; const AOnDone: TProc = nil);
    /// Uma ação da personagem (a animação é sorteada agora).
    procedure AddAct(AAct: TNecoAct; AMinMs: Integer = 0; const AOnDone: TProc = nil);
    /// Golpe no lugar, virada para AFace (1 = direita, -1 = esquerda, 0 = como está). AOnHit
    /// roda AHitMs depois do início, no instante em que o golpe acerta.
    procedure AddAttack(const AAnim: string; AFace, AHitMs: Integer; const AOnHit: TProc);
    /// Golpe de uma ação: o instante do acerto vem da personagem (HitMs da ação).
    procedure AddActAttack(AAct: TNecoAct; AFace: Integer; const AOnHit: TProc);
    /// Vai até AX andando (ou correndo), olhando para onde vai. AAnim troca a animação
    /// (ex.: carregando algo). AOnMove recebe a posição a cada quadro.
    procedure AddGoto(AX: Single; ARun: Boolean; const AOnMove: TProc<Single> = nil;
      const AOnDone: TProc = nil; const AAnim: string = '');
    /// Como AddGoto, mas pode ir além do assento (até os botões da janela).
    procedure AddRunTo(AX: Single; ARun: Boolean = True);
    /// Atravessa a faixa da esquerda para a direita (a dona reaparece no assento).
    procedure AddCross(const AAnim: string; ASpeed: Single);
    /// Voa (arremessada) com a velocidade AVel, freando e quicando nas bordas.
    procedure AddFly(AVel: Single);
    /// Mergulha no chão onde está e sai em AX (sem as animações de mergulho: vai correndo).
    procedure AddDive(AX: Single);
    /// Ação conjunta: espera o sinal ACue (dado por outro ator) tocando AAnim ('' = Rest),
    /// virada para AFace; desiste depois de ATimeoutMs (0 = espera para sempre).
    procedure AddWait(const ACue: string; const AAnim: string = ''; AFace: Integer = 0;
      ATimeoutMs: Integer = 8000);
    /// Ação conjunta: dá o sinal ACue (quem espera por ele segue). Passo instantâneo.
    procedure AddCue(const ACue: string);
    /// Visitante: sai da faixa pelo lado mais perto (ou por ADir: -1/1), andando ou correndo.
    procedure AddLeave(ARun: Boolean = False; ADir: Integer = 0);
    /// Começa o roteiro (se não estiver no meio de um passo).
    procedure Go;
    /// Para o roteiro na hora e desfaz a pegadinha em andamento (Cleanup).
    procedure Interrupt;
    /// Avança ADt ms (movimento, animação, fim do passo). True se precisa redesenhar.
    function Tick(ADt: Double; ASound: Boolean): Boolean;

    property Character: TNecoCharacterBase read FChar write FChar;
    property Player: TNecoPlayer read FPlay;
    property X: Single read FX write FX;
    property Face: Integer read FFace write FFace;
    property Guest: Boolean read FGuest;
    /// Visitante que já foi embora (o elenco tira da cena).
    property Gone: Boolean read FGone;
    /// Pendurada no mouse (o roteiro fica parado).
    property Held: Boolean read FHeld write FHeld;
    property InStep: Boolean read FInStep;
    /// Atravessando a faixa (não leva clique).
    property Crossing: Boolean read GetCrossing;
    /// Roteiro em andamento ou na fila.
    property Busy: Boolean read GetBusy;
    /// Animação de quando não está fazendo nada (parada, carregando, deitada).
    property Rest: string read FRest write FRest;
    /// Como desfazer a pegadinha em andamento (chamado no Interrupt). Some sozinho quando
    /// o roteiro termina e ela volta ao assento.
    property Cleanup: TProc read FCleanup write FCleanup;
  end;

  /// Uma Neco invocada: só enfeite (não leva clique), anda sozinha e some.
  TNecoMinion = record
    Char: TNecoCharacterBase;
    Play: TNecoPlayer;
    X: Single;
    Speed: Single;     // px lógicos por segundo, com sinal (0 = fica parada)
    Face: Integer;
    DelayMs: Double;   // > 0: ainda não apareceu
    LifeMs: Double;    // parada: some quando acaba; andando: some ao sair da faixa
    HopH: Single;      // > 0: vai pulando em arcos dessa altura (px lógicos)
    AgeMs: Double;
  end;

  TNecoCast = class
  private
    FHost: TNecoActor;
    FGuests: TObjectList<TNecoActor>;
    FMinions: TList<TNecoMinion>;
    FCues: TList<string>;
    FTicking: Boolean;
    FOnChanged: TProc;
    FCanSound: TFunc<Boolean>;
    function GetGuestCount: Integer;
    function GetGuest(AIndex: Integer): TNecoActor;
  public
    /// Geometria da faixa (o palco atualiza): largura, base do desenho, assento.
    Width: Single;
    Height: Single;
    FloorLine: Single;
    SeatX: Single;
    /// Ligado (a dona tem sprites e a Neco está à mostra): sem isso não invoca nem recebe visita.
    Enabled: Boolean;
    constructor Create(AHostChar: TNecoCharacterBase);
    destructor Destroy; override;
    /// Até onde se anda: depois do assento ficam os botões da janela.
    function RightLimit: Single;
    /// Escala da personagem na faixa: a parada dela cabe na altura do chão.
    function ScaleFor(AChar: TNecoCharacterBase): Single;
    /// Pede redesenho.
    procedure Changed;
    function CanSound: Boolean;

    /// Traz uma visitante: a personagem AId aparece em AX (pés), olhando para AFace. Monte o
    /// roteiro dela com o ator devolvido; quando acaba, ela some. nil se a personagem não
    /// existe ou está sem sprites (a aparição tem de seguir sem ela).
    function Visit(const AId: string; AX: Single; AFace: Integer = 1): TNecoActor;
    /// Chama outra Neco (enfeite): aparece em AX (pés) daqui a ADelayMs e anda com ASpeed
    /// (px/s, com sinal; 0 = fica parada, olhando para AFace). Andando, some ao sair da faixa;
    /// parada, some depois de ALifeMs (0 = uma passada da animação). AChar nil = a da dona.
    /// Não para com o Interrupt.
    procedure Summon(const AAnim: string; AX, ASpeed: Single; AFace: Integer = 1;
      ADelayMs: Integer = 0; ALifeMs: Integer = 0; AHop: Single = 0;
      AChar: TNecoCharacterBase = nil);
    /// Ação conjunta: dá o sinal (quem está esperando por ele com AddWait segue).
    procedure Cue(const ACue: string);
    function Cued(const ACue: string): Boolean;
    /// Fim da cena: as visitantes somem e os sinais se apagam (a dona fica).
    procedure EndScene;
    /// Some com as Necos invocadas.
    procedure ClearSummons;
    /// Avança as visitantes e as invocadas. True se precisa redesenhar.
    function Tick(ADt: Double): Boolean;

    property Host: TNecoActor read FHost;
    property GuestCount: Integer read GetGuestCount;
    property Guests[AIndex: Integer]: TNecoActor read GetGuest;
    property Minions: TList<TNecoMinion> read FMinions;
    property OnChanged: TProc read FOnChanged write FOnChanged;
    property OnCanSound: TFunc<Boolean> read FCanSound write FCanSound;
  end;

implementation

uses
  System.Math;

{ TNecoActor }

constructor TNecoActor.Create(ACast: TNecoCast; AChar: TNecoCharacterBase; AGuest: Boolean);
begin
  inherited Create;
  FCast := ACast;
  FChar := AChar;
  FGuest := AGuest;
  FQueue := TQueue<TNecoStep>.Create;
  FFace := 1;
  FRest := 'idle';
end;

destructor TNecoActor.Destroy;
begin
  FQueue.Free;
  inherited;
end;

function TNecoActor.Scale: Single;
begin
  Result := FCast.ScaleFor(FChar);
end;

function TNecoActor.GetBusy: Boolean;
begin
  Result := FInStep or FHeld or (FQueue.Count > 0);
end;

function TNecoActor.GetCrossing: Boolean;
begin
  Result := FInStep and (FStep.Move = nmCross);
end;

procedure TNecoActor.Play(const AName: string);
var
  A: TNecoAnim;
begin
  A := FChar.Anim(AName);
  if A = nil then
    A := FChar.Anim('idle');
  FPlay.Start(A, FCast.CanSound);
  FCast.Changed;
end;

procedure TNecoActor.PlayRest;
begin
  Play(FRest);
end;

procedure TNecoActor.Add(const AAnim: string; AMinMs: Integer; const AOnDone: TProc);
var
  S: TNecoStep;
begin
  S := Default(TNecoStep);
  S.Anim := AAnim;
  S.Move := nmStay;
  S.MinMs := AMinMs;
  S.OnDone := AOnDone;
  FQueue.Enqueue(S);
end;

procedure TNecoActor.AddAct(AAct: TNecoAct; AMinMs: Integer; const AOnDone: TProc);
begin
  Add(FChar.AnimFor(AAct), AMinMs, AOnDone);
end;

procedure TNecoActor.AddAttack(const AAnim: string; AFace, AHitMs: Integer; const AOnHit: TProc);
var
  S: TNecoStep;
begin
  S := Default(TNecoStep);
  S.Anim := AAnim;
  S.Move := nmStay;
  S.Face := AFace;
  S.HitMs := AHitMs;
  S.OnHit := AOnHit;
  FQueue.Enqueue(S);
end;

procedure TNecoActor.AddActAttack(AAct: TNecoAct; AFace: Integer; const AOnHit: TProc);
begin
  AddAttack(FChar.AnimFor(AAct), AFace, FChar.Act(AAct).HitMs, AOnHit);
end;

procedure TNecoActor.AddGoto(AX: Single; ARun: Boolean; const AOnMove: TProc<Single>;
  const AOnDone: TProc; const AAnim: string);
var
  S: TNecoStep;
begin
  S := Default(TNecoStep);
  S.Move := nmGoto;
  S.TargetX := EnsureRange(AX, 8, FCast.RightLimit);
  if ARun then
  begin
    S.Anim := FChar.AnimFor(naRun);
    S.Speed := FChar.RunSpeed;
  end
  else
  begin
    S.Anim := FChar.AnimFor(naWalk);
    S.Speed := FChar.WalkSpeed;
  end;
  if AAnim <> '' then
    S.Anim := AAnim;
  S.OnMove := AOnMove;
  S.OnDone := AOnDone;
  FQueue.Enqueue(S);
end;

procedure TNecoActor.AddRunTo(AX: Single; ARun: Boolean);
var
  S: TNecoStep;
begin
  S := Default(TNecoStep);
  S.Move := nmGoto;
  S.TargetX := EnsureRange(AX, 8, Max(8, FCast.Width - 8));
  if ARun then
  begin
    S.Anim := FChar.AnimFor(naRun);
    S.Speed := FChar.RunSpeed;
  end
  else
  begin
    S.Anim := FChar.AnimFor(naWalk);
    S.Speed := FChar.WalkSpeed;
  end;
  FQueue.Enqueue(S);
end;

procedure TNecoActor.AddCross(const AAnim: string; ASpeed: Single);
var
  S: TNecoStep;
begin
  S := Default(TNecoStep);
  S.Anim := AAnim;
  S.Move := nmCross;
  S.Speed := ASpeed;
  FQueue.Enqueue(S);
end;

procedure TNecoActor.AddFly(AVel: Single);
var
  S: TNecoStep;
begin
  S := Default(TNecoStep);
  S.Anim := FChar.AnimFor(naBlown);
  S.Move := nmFly;
  S.Speed := EnsureRange(AVel, -1600, 1600);
  FQueue.Enqueue(S);
end;

procedure TNecoActor.AddDive(AX: Single);
var
  S: TNecoStep;
  T: Single;
begin
  if not FChar.Can(naDiveIn) or not FChar.Can(naDiveOut) then
  begin
    AddGoto(AX, True);
    Exit;
  end;
  T := EnsureRange(AX, 8, FCast.RightLimit);
  S := Default(TNecoStep);
  S.Anim := FChar.AnimFor(naDiveIn);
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
  FQueue.Enqueue(S);
  S := Default(TNecoStep);
  S.Anim := FChar.AnimFor(naDiveOut);
  S.Move := nmStay;
  FQueue.Enqueue(S);
end;

procedure TNecoActor.AddWait(const ACue, AAnim: string; AFace, ATimeoutMs: Integer);
var
  S: TNecoStep;
begin
  S := Default(TNecoStep);
  S.Move := nmWait;
  S.Cue := ACue;
  S.Anim := AAnim;
  S.Face := AFace;
  S.MinMs := ATimeoutMs;
  FQueue.Enqueue(S);
end;

procedure TNecoActor.AddCue(const ACue: string);
var
  S: TNecoStep;
begin
  S := Default(TNecoStep);
  S.Move := nmCue;
  S.Cue := ACue;
  FQueue.Enqueue(S);
end;

procedure TNecoActor.AddLeave(ARun: Boolean; ADir: Integer);
var
  S: TNecoStep;
  A: TNecoAnim;
  Margin: Single;
begin
  S := Default(TNecoStep);
  S.Move := nmGoto;
  if ARun then
  begin
    S.Anim := FChar.AnimFor(naRun);
    S.Speed := FChar.RunSpeed;
  end
  else
  begin
    S.Anim := FChar.AnimFor(naWalk);
    S.Speed := FChar.WalkSpeed;
  end;
  // O corpo inteiro tem de sair da faixa.
  A := FChar.Anim(S.Anim);
  if A <> nil then
    Margin := A.W * Scale + 4
  else
    Margin := 80;
  if ADir = 0 then
    if FX < FCast.Width / 2 then
      ADir := -1
    else
      ADir := 1;
  if ADir < 0 then
    S.TargetX := -Margin
  else
    S.TargetX := FCast.Width + Margin;
  FQueue.Enqueue(S);
end;

procedure TNecoActor.Go;
begin
  if not FInStep and not FHeld then
    NextStep;
end;

procedure TNecoActor.NextStep;
var
  A: TNecoAnim;
begin
  if FQueue.Count = 0 then
  begin
    FInStep := False;
    if FGuest then
    begin
      // A visitante terminou: vai embora.
      FGone := True;
      FCast.Changed;
      Exit;
    end;
    if Abs(FX - FCast.SeatX) > 2 then
    begin
      // Acabou o roteiro longe do assento: volta andando (ou, de longe, mergulhando).
      if (Abs(FX - FCast.SeatX) > 120) and (Random(3) = 0) then
        AddDive(FCast.SeatX)
      else
        AddGoto(FCast.SeatX, False);
    end
    else
    begin
      FX := FCast.SeatX;
      FFace := 1;
      FCleanup := nil; // pegadinha terminada: não há mais o que desfazer
      if FCast.GuestCount = 0 then
        FCast.FCues.Clear; // cena acabou
      PlayRest;
      Exit;
    end;
  end;
  FStep := FQueue.Dequeue;
  FInStep := True;
  FStepMs := 0;
  if FStep.Move = nmCue then
  begin
    FCast.Cue(FStep.Cue);
    StepDone;
    Exit;
  end;
  if (FStep.Move = nmWait) and (FStep.Anim = '') then
    FStep.Anim := FRest;
  A := FChar.Anim(FStep.Anim);
  case FStep.Move of
    nmStay, nmWait:
      if FStep.Face <> 0 then
        FFace := FStep.Face;
    nmCross:
      begin
        FFace := 1;
        // Entra pela esquerda, com o corpo todo fora da faixa.
        if A <> nil then
          FX := -(A.W - A.AnchorX) * Scale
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

procedure TNecoActor.StepDone;
var
  Done: TProc;
begin
  Done := FStep.OnDone;
  FStep.OnDone := nil;
  FStep.OnMove := nil;
  FStep.OnHit := nil;
  if (FStep.Move = nmCross) and not FGuest then
    FX := FCast.SeatX; // atravessou: reaparece no assento
  FInStep := False;
  if Assigned(Done) then
    Done();
  // O OnDone pode ter começado outro roteiro (Go) ou interrompido tudo.
  if not FInStep and not FHeld then
    NextStep;
end;

procedure TNecoActor.Interrupt;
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

function TNecoActor.Tick(ADt: Double; ASound: Boolean): Boolean;
var
  D, Stp: Double;
  Move: TProc<Single>;
  Hit: TProc;
begin
  Result := False;
  if FPlay.Anim = nil then
    Exit;
  if FInStep and not FHeld then
  begin
    case FStep.Move of
      nmCross:
        begin
          FX := FX + FStep.Speed * ADt / 1000;
          Result := True;
          if FX - FPlay.Anim.AnchorX * Scale > FCast.Width then
          begin
            StepDone;
            Exit;
          end;
        end;
      nmGoto:
        begin
          D := FStep.TargetX - FX;
          Stp := FStep.Speed * ADt / 1000;
          Result := True;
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
          FX := FX + FFlyVel * ADt / 1000;
          FFlyVel := FFlyVel * Power(0.3, ADt / 1000); // freia
          // Quica nas pontas da faixa.
          if FX < 8 then
          begin
            FX := 8;
            FFlyVel := Abs(FFlyVel) * 0.6;
          end
          else if FX > FCast.RightLimit then
          begin
            FX := FCast.RightLimit;
            FFlyVel := -Abs(FFlyVel) * 0.6;
          end;
          Result := True;
        end;
      nmWait:
        if FCast.Cued(FStep.Cue) then
        begin
          StepDone;
          Exit(True);
        end;
    end;
    Move := FStep.OnMove;
    if Assigned(Move) then
      Move(FX);
  end;

  if FPlay.Advance(ADt, ASound) then
    Result := True;

  if FInStep and not FHeld then
  begin
    FStepMs := FStepMs + ADt;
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
end;

{ TNecoCast }

constructor TNecoCast.Create(AHostChar: TNecoCharacterBase);
begin
  inherited Create;
  FGuests := TObjectList<TNecoActor>.Create(True);
  FMinions := TList<TNecoMinion>.Create;
  FCues := TList<string>.Create;
  FHost := TNecoActor.Create(Self, AHostChar, False);
end;

destructor TNecoCast.Destroy;
begin
  FHost.Free;
  FGuests.Free;
  FMinions.Free;
  FCues.Free;
  inherited;
end;

function TNecoCast.RightLimit: Single;
begin
  // Depois do assento ficam os botões da janela: ela não passa muito dele.
  Result := Max(20, SeatX + 16);
end;

function TNecoCast.ScaleFor(AChar: TNecoCharacterBase): Single;
var
  A: TNecoAnim;
begin
  // Todas na mesma escala (a da parada): o que passa da altura da faixa é cortado em
  // cima, em vez de a Neco encolher numa animação e crescer na outra.
  Result := 1;
  if AChar = nil then
    Exit;
  A := AChar.Anim('idle');
  if (A <> nil) and (A.FloorY > FloorLine) and (FloorLine > 0) then
    Result := FloorLine / A.FloorY;
end;

procedure TNecoCast.Changed;
begin
  if Assigned(FOnChanged) then
    FOnChanged();
end;

function TNecoCast.CanSound: Boolean;
begin
  Result := Assigned(FCanSound) and FCanSound();
end;

function TNecoCast.GetGuestCount: Integer;
begin
  Result := FGuests.Count;
end;

function TNecoCast.GetGuest(AIndex: Integer): TNecoActor;
begin
  Result := FGuests[AIndex];
end;

function TNecoCast.Visit(const AId: string; AX: Single; AFace: Integer): TNecoActor;
var
  C: TNecoCharacterBase;
begin
  Result := nil;
  C := NecoFindCharacter(AId);
  if not Enabled or (C = nil) or not C.Available or (FGuests.Count >= 3) then
    Exit;
  Result := TNecoActor.Create(Self, C, True);
  Result.X := AX;
  if AFace < 0 then
    Result.Face := -1
  else
    Result.Face := 1;
  Result.PlayRest;
  FGuests.Add(Result);
end;

procedure TNecoCast.Summon(const AAnim: string; AX, ASpeed: Single; AFace, ADelayMs,
  ALifeMs: Integer; AHop: Single; AChar: TNecoCharacterBase);
var
  M: TNecoMinion;
  A: TNecoAnim;
begin
  if AChar = nil then
    AChar := FHost.Character;
  A := AChar.Anim(AAnim);
  if (A = nil) or not Enabled or (FMinions.Count >= 12) then
    Exit;
  M := Default(TNecoMinion);
  M.Char := AChar;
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

procedure TNecoCast.Cue(const ACue: string);
begin
  if not FCues.Contains(ACue) then
    FCues.Add(ACue);
end;

function TNecoCast.Cued(const ACue: string): Boolean;
begin
  Result := FCues.Contains(ACue);
end;

procedure TNecoCast.EndScene;
var
  Had: Boolean;
  G: TNecoActor;
begin
  Had := FGuests.Count > 0;
  FCues.Clear;
  if FTicking then
  begin
    // Pedido de dentro do tique de uma visitante: não dá para destruí-la com ela na pilha.
    // Marca todas; o Tick tira da cena.
    for G in FGuests do
    begin
      G.Interrupt;
      G.FGone := True;
    end;
  end
  else
    FGuests.Clear;
  if Had then
    Changed;
end;

procedure TNecoCast.ClearSummons;
begin
  if FMinions.Count > 0 then
  begin
    FMinions.Clear;
    Changed;
  end;
end;

function TNecoCast.Tick(ADt: Double): Boolean;
var
  I: Integer;
  M: TNecoMinion;
  G: TNecoActor;
  Gone: Boolean;
  Sc: Single;
begin
  Result := (FMinions.Count > 0) or (FGuests.Count > 0);

  // Visitantes: começam o roteiro sozinhas no primeiro tique e saem quando acaba.
  FTicking := True;
  try
    for I := 0 to FGuests.Count - 1 do
    begin
      G := FGuests[I];
      if not G.Gone and not G.InStep and not G.Held then
        G.Go;
      if not G.Gone then
        G.Tick(ADt, CanSound);
    end;
  finally
    FTicking := False;
  end;
  for I := FGuests.Count - 1 downto 0 do
    if FGuests[I].Gone then
      FGuests.Delete(I);

  for I := FMinions.Count - 1 downto 0 do
  begin
    M := FMinions[I];
    if M.DelayMs > 0 then
    begin
      M.DelayMs := M.DelayMs - ADt;
      FMinions[I] := M;
      Continue;
    end;
    Sc := ScaleFor(M.Char);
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

end.
