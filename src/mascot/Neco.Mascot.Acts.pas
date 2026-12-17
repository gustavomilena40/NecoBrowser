unit Neco.Mascot.Acts;

{ Ações: o que o motor e o navegador pedem a uma Neco, sem saber o nome das animações.

  Cada personagem diz qual animação (ou quais, sorteadas) faz cada ação; a que ela não tem
  fica vazia (Can = False) e quem pede decide o que fazer (a pegadinha do laser some, por
  exemplo). Dados de golpe que dependem do sprite também ficam aqui: o instante em que o
  golpe acerta (HitMs) e o alcance (ReachPx, em px do sprite).

  Esta unit tem a parte "de dados" da personagem, que o ator usa. As aparições, o menu e os
  rótulos do catálogo ficam em Neco.Mascot.Character (TNecoCharacter herda desta). }

interface

uses
  System.SysUtils, Neco.Mascot.Anim, Neco.Mascot.AnimLib;

type
  TNecoAct = (
    naNone,        // nenhuma (sprite vazio)
    // Estados de fundo e movimento (o motor usa)
    naIdle, naLoading, naLazy, naWalk, naRun, naHeld, naBlown, naGetUp, naDiveIn, naDiveOut,
    // Reações (o motor usa)
    naPoke1,       // primeiro clique
    naPoke2,       // segundo e terceiro cliques seguidos
    naPoke3,       // quarto clique
    naCharge,      // junta energia antes da vingança
    naRevenge,     // clicaram demais
    naCaught,      // pegaram no flagra (clique no meio da pegadinha)
    naDropped,     // soltaram do arrasto sem arremessar
    naCelebrate,   // algo bom aconteceu
    // Golpes e gestos (o navegador usa nas pegadinhas e nos avisos)
    naGrab, naThrow, naBeam, naGuard, naPunch, naKick, naTaunt, naFlop, naNap, naSummon,
    naPoint, naKiai, naVictory, naLookback, naGloat, naPhone, naTurn, naFlip, naDance, naAngry,
    // Decorativas (painéis, página de erro, joguinho, chuva na página)
    naOffline, naNotFound, naShowcase, naEmpty, naEmptyLazy, naEmptyBookmarks, naEmptyHistory,
    naGameStand, naGameRun, naGameJump, naGameOver, naGameBall, naRain);

  TNecoActDef = record
    Anims: TArray<string>;  // sorteia uma (repetir um nome dá mais peso a ele)
    HitMs: Integer;         // golpe: quando acerta, desde o começo da animação
    ReachPx: Integer;       // golpe à distância: alcance a partir dos pés, em px do sprite
  end;

  TNecoCharacterBase = class
  private
    FId: string;
    FLib: TNecoLibrary;
    FActs: array[TNecoAct] of TNecoActDef;
  protected
    FDisplayName: string;
    /// AAct faz uma destas animações (sorteada). Para a personagem preencher no construtor.
    procedure Map(AAct: TNecoAct; const AAnims: array of string; AHitMs: Integer = 0;
      AReachPx: Integer = 0);
  public
    WalkSpeed: Single;  // px lógicos por segundo
    RunSpeed: Single;
    constructor Create(const AId: string); virtual;
    destructor Destroy; override;
    /// A personagem tem animação para a ação?
    function Can(AAct: TNecoAct): Boolean;
    /// Uma animação da ação, sorteada entre as que existem ('' = a personagem não faz).
    function AnimFor(AAct: TNecoAct): string;
    /// A animação (já carregada) sorteada para a ação, ou nil.
    function ActAnim(AAct: TNecoAct): TNecoAnim;
    function Act(AAct: TNecoAct): TNecoActDef;
    function Anim(const AName: string): TNecoAnim;
    /// Os sprites existem no exe?
    function Available: Boolean;
    property Id: string read FId;
    property Lib: TNecoLibrary read FLib;
    function DisplayName: string;
  end;

  TNecoCharacterFactory = TFunc<TNecoCharacterBase>;

/// Registra uma personagem (chamado na initialization da unit dela). A instância só nasce
/// quando alguém pede.
procedure NecoRegisterCharacter(const AId: string; const AFactory: TNecoCharacterFactory);
/// A personagem registrada com esse Id (nil se não há).
function NecoFindCharacter(const AId: string): TNecoCharacterBase;
/// Ids registrados, na ordem do registro.
function NecoCharacterIds: TArray<string>;

implementation

type
  TNecoRegEntry = record
    Id: string;
    Factory: TNecoCharacterFactory;
    Instance: TNecoCharacterBase;
  end;

var
  GReg: TArray<TNecoRegEntry>;

procedure NecoRegisterCharacter(const AId: string; const AFactory: TNecoCharacterFactory);
var
  E: TNecoRegEntry;
begin
  E := Default(TNecoRegEntry);
  E.Id := AId.ToLower;
  E.Factory := AFactory;
  GReg := GReg + [E];
end;

function NecoFindCharacter(const AId: string): TNecoCharacterBase;
var
  I: Integer;
  K: string;
begin
  K := AId.ToLower;
  for I := 0 to High(GReg) do
    if GReg[I].Id = K then
    begin
      if GReg[I].Instance = nil then
        GReg[I].Instance := GReg[I].Factory();
      Exit(GReg[I].Instance);
    end;
  Result := nil;
end;

function NecoCharacterIds: TArray<string>;
var
  I: Integer;
begin
  SetLength(Result, Length(GReg));
  for I := 0 to High(GReg) do
    Result[I] := GReg[I].Id;
end;

{ TNecoCharacterBase }

constructor TNecoCharacterBase.Create(const AId: string);
begin
  inherited Create;
  FId := AId.ToLower;
  FLib := TNecoLibrary.Create(FId);
  WalkSpeed := 60;
  RunSpeed := 260;
end;

destructor TNecoCharacterBase.Destroy;
begin
  FLib.Free;
  inherited;
end;

procedure TNecoCharacterBase.Map(AAct: TNecoAct; const AAnims: array of string; AHitMs,
  AReachPx: Integer);
var
  I: Integer;
begin
  SetLength(FActs[AAct].Anims, Length(AAnims));
  for I := 0 to High(AAnims) do
    FActs[AAct].Anims[I] := AAnims[I];
  FActs[AAct].HitMs := AHitMs;
  FActs[AAct].ReachPx := AReachPx;
end;

function TNecoCharacterBase.Act(AAct: TNecoAct): TNecoActDef;
begin
  Result := FActs[AAct];
end;

function TNecoCharacterBase.AnimFor(AAct: TNecoAct): string;
var
  Have: TArray<string>;
  N: string;
begin
  Have := nil;
  for N in FActs[AAct].Anims do
    if FLib.Has(N) then
      Have := Have + [N];
  if Length(Have) = 0 then
    Result := ''
  else
    Result := Have[Random(Length(Have))];
end;

function TNecoCharacterBase.ActAnim(AAct: TNecoAct): TNecoAnim;
var
  N: string;
begin
  N := AnimFor(AAct);
  if N = '' then
    Result := nil
  else
    Result := FLib.Anim(N);
end;

function TNecoCharacterBase.Anim(const AName: string): TNecoAnim;
begin
  Result := FLib.Anim(AName);
end;

function TNecoCharacterBase.Can(AAct: TNecoAct): Boolean;
var
  N: string;
begin
  for N in FActs[AAct].Anims do
    if FLib.Has(N) then
      Exit(True);
  Result := False;
end;

function TNecoCharacterBase.Available: Boolean;
begin
  Result := FLib.Available;
end;

function TNecoCharacterBase.DisplayName: string;
begin
  Result := FDisplayName;
  if Result = '' then
    Result := FLib.Name;
  if Result = '' then
    Result := FId;
end;

procedure FreeRegistry;
var
  I: Integer;
begin
  for I := 0 to High(GReg) do
    FreeAndNil(GReg[I].Instance);
  GReg := nil;
end;

initialization

finalization
  FreeRegistry;

end.
