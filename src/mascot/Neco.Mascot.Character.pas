unit Neco.Mascot.Character;

{ Uma personagem completa: as ações (Neco.Mascot.Acts) mais o repertório dela.

  Para acrescentar uma personagem:
  1. tools/necogen/personagens/<id>.py com a tabela ANIMS, e rodar tools/neco_sprites.py;
  2. uma unit Neco.Mascot.Char.<Id>.pas com a diretiva $R da Neco<ID>.res, uma classe filha desta que no
     construtor mapeia as ações (Map), cadastra as aparições (Event), o menu (MenuItem) e os
     rótulos e grupos do catálogo (SetAnimLabel), e se registra na initialization (NecoRegisterCharacter);
  3. pôr a unit nos .dpr/.dproj.
  O motor e o navegador não mudam: pedem ações, e a aparição monta o roteiro com o elenco.

  Aparições conjuntas: o Build recebe o elenco; Cast.Visit('chaos', ...) traz outra
  personagem com roteiro próprio, e AddWait/AddCue sincronizam as duas. Declare em ANeeds
  as personagens de que a aparição precisa: sem elas, a aparição sai do sorteio. }

interface

uses
  System.SysUtils, System.Generics.Collections,
  Neco.Mascot.Acts, Neco.Mascot.Actor;

type
  /// Onde a aparição acontece, calculado na hora.
  TNecoEventCtx = record
    Spot: Single;   // um ponto qualquer em cima das abas
    X0: Single;     // onde a dona está
    Dir: Integer;   // para o lado das abas (-1/1): o assento fica na ponta direita
    Sc: Single;     // escala da dona
  end;

  /// Monta o roteiro: AHost é a dona da faixa; o elenco traz visitantes e invocadas.
  TNecoEventBuild = reference to procedure(const ACast: TNecoCast; const AHost: TNecoActor;
    const C: TNecoEventCtx);

  TNecoEventDef = record
    Caption: string;
    Group: string;            // seção no painel da Neco (ex.: 'Passeios', 'Golpes')
    Preview: string;          // animação que representa a aparição na prévia do painel
    Weight: Integer;          // peso no sorteio das aparições sozinhas (0 = só pelo catálogo)
    Needs: TArray<string>;    // personagens que vêm de visita
    Build: TNecoEventBuild;
  end;

  TNecoMenuItem = record
    Caption: string;
    Icon: string;             // dica para o navegador: 'estrela', 'lua'...
    Build: TNecoEventBuild;
  end;

  TNecoCharacter = class(TNecoCharacterBase)
  private
    FEvents: TArray<TNecoEventDef>;
    FMenu: TArray<TNecoMenuItem>;
    FLabels: TDictionary<string, string>;
    FAnimGroups: TDictionary<string, string>;
  protected
    procedure Event(const ACaption, AGroup, APreview: string; AWeight: Integer;
      const ABuild: TNecoEventBuild;
      const ANeeds: array of string);
    procedure MenuItem(const ACaption, AIcon: string; const ABuild: TNecoEventBuild);
    procedure SetAnimLabel(const AName, ALabel: string; const AGroup: string = '');
  public
    constructor Create(const AId: string); override;
    destructor Destroy; override;
    function EventCount: Integer;
    function EventDef(AIndex: Integer): TNecoEventDef;
    function EventLabel(AIndex: Integer): string;
    /// As personagens de que a aparição precisa estão aqui?
    function EventReady(AIndex: Integer): Boolean;
    function MenuCount: Integer;
    function Menu(AIndex: Integer): TNecoMenuItem;
    /// Rótulo de uma animação no catálogo (o próprio nome, se não tem).
    function AnimLabel(const AName: string): string;
    /// Seção da animação no painel da Neco ('Outras' se a personagem não disse).
    function AnimGroup(const AName: string): string;
    /// As seções das aparições e das animações, na ordem em que aparecem.
    function EventGroups: TArray<string>;
    function AnimGroups: TArray<string>;
    function AnimNames: TArray<string>;
    /// Pegadinhas só desta personagem (ainda nenhuma). Contrato para quando houver: Ids que o
    /// navegador conhece e sabe executar; o navegador sorteia entre as comuns e estas. As
    /// pegadinhas continuam no navegador (mexem nas abas); aqui só se diz quais ela faz.
    function ExclusivePranks: TArray<string>; virtual;
  end;

/// A personagem registrada com esse Id (nil se não há ou não é completa).
function NecoCharacter(const AId: string): TNecoCharacter;
/// A que mora na faixa (configuração); se ela não existir, a primeira registrada.
function NecoCurrentCharacter: TNecoCharacter;

implementation

uses
  System.StrUtils, Neco.Mascot.Config;

function NecoCharacter(const AId: string): TNecoCharacter;
var
  B: TNecoCharacterBase;
begin
  B := NecoFindCharacter(AId);
  if B is TNecoCharacter then
    Result := TNecoCharacter(B)
  else
    Result := nil;
end;

function NecoCurrentCharacter: TNecoCharacter;
var
  Id: string;
begin
  Result := NecoCharacter(NecoCharacterId);
  if Result = nil then
    for Id in NecoCharacterIds do
    begin
      Result := NecoCharacter(Id);
      if Result <> nil then
        Exit;
    end;
end;

{ TNecoCharacter }

constructor TNecoCharacter.Create(const AId: string);
begin
  inherited Create(AId);
  FLabels := TDictionary<string, string>.Create;
  FAnimGroups := TDictionary<string, string>.Create;
end;

destructor TNecoCharacter.Destroy;
begin
  FLabels.Free;
  FAnimGroups.Free;
  inherited;
end;

procedure TNecoCharacter.Event(const ACaption, AGroup, APreview: string; AWeight: Integer;
  const ABuild: TNecoEventBuild; const ANeeds: array of string);
var
  E: TNecoEventDef;
  I: Integer;
begin
  E := Default(TNecoEventDef);
  E.Caption := ACaption;
  E.Group := AGroup;
  E.Preview := APreview;
  E.Weight := AWeight;
  E.Build := ABuild;
  SetLength(E.Needs, Length(ANeeds));
  for I := 0 to High(ANeeds) do
    E.Needs[I] := ANeeds[I];
  FEvents := FEvents + [E];
end;

procedure TNecoCharacter.MenuItem(const ACaption, AIcon: string; const ABuild: TNecoEventBuild);
var
  M: TNecoMenuItem;
begin
  M.Caption := ACaption;
  M.Icon := AIcon;
  M.Build := ABuild;
  FMenu := FMenu + [M];
end;

procedure TNecoCharacter.SetAnimLabel(const AName, ALabel, AGroup: string);
begin
  FLabels.AddOrSetValue(AName, ALabel);
  if AGroup <> '' then
    FAnimGroups.AddOrSetValue(AName, AGroup);
end;

function TNecoCharacter.AnimGroup(const AName: string): string;
begin
  if not FAnimGroups.TryGetValue(AName, Result) then
    Result := 'Outras';
end;

function TNecoCharacter.EventGroups: TArray<string>;
var
  E: TNecoEventDef;
  G: string;
begin
  Result := nil;
  for E in FEvents do
  begin
    G := E.Group;
    if G = '' then
      G := 'Outras';
    if IndexStr(G, Result) < 0 then
      Result := Result + [G];
  end;
end;

function TNecoCharacter.AnimGroups: TArray<string>;
var
  N, G: string;
begin
  Result := nil;
  for N in AnimNames do
  begin
    G := AnimGroup(N);
    if IndexStr(G, Result) < 0 then
      Result := Result + [G];
  end;
end;

function TNecoCharacter.AnimLabel(const AName: string): string;
begin
  if not FLabels.TryGetValue(AName, Result) then
    Result := AName;
end;

function TNecoCharacter.AnimNames: TArray<string>;
begin
  Result := Lib.Names;
end;

function TNecoCharacter.EventCount: Integer;
begin
  Result := Length(FEvents);
end;

function TNecoCharacter.EventDef(AIndex: Integer): TNecoEventDef;
begin
  Result := FEvents[AIndex];
end;

function TNecoCharacter.EventLabel(AIndex: Integer): string;
begin
  if (AIndex >= 0) and (AIndex < Length(FEvents)) then
    Result := FEvents[AIndex].Caption
  else
    Result := '';
end;

function TNecoCharacter.EventReady(AIndex: Integer): Boolean;
var
  Id: string;
  C: TNecoCharacterBase;
begin
  Result := (AIndex >= 0) and (AIndex < Length(FEvents));
  if Result then
    for Id in FEvents[AIndex].Needs do
    begin
      C := NecoFindCharacter(Id);
      if (C = nil) or not C.Available then
        Exit(False);
    end;
end;

function TNecoCharacter.MenuCount: Integer;
begin
  Result := Length(FMenu);
end;

function TNecoCharacter.Menu(AIndex: Integer): TNecoMenuItem;
begin
  Result := FMenu[AIndex];
end;

function TNecoCharacter.ExclusivePranks: TArray<string>;
begin
  Result := nil;
end;

end.
