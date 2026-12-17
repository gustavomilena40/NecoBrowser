unit Neco.Mascot.Config;

{ Configurações das Necos (valem para todas as janelas) e os ganchos que o hospedeiro
  (o navegador) dá ao motor. O módulo src/mascot não conhece o navegador: quem sabe há
  quanto tempo o computador está sem uso, ou se o botão do mouse está apertado, é o
  hospedeiro, que preenche NecoHost na partida. }

interface

uses
  System.SysUtils;

type
  TNecoHost = record
    /// Há quanto tempo o computador está sem uso (ms). nil = nunca está ocioso.
    SystemIdleMs: TFunc<Cardinal>;
    /// O botão esquerdo do mouse está apertado? nil = não dá para saber (conta como apertado,
    /// para não soltar a Neco do arrasto sozinha).
    LeftButtonDown: TFunc<Boolean>;
  end;

var
  NecoHost: TNecoHost;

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
/// A personagem que mora na faixa (Id registrado em Neco.Mascot.Character; ex.: 'aacc').
procedure NecoSetCharacterId(const AValue: string);
function NecoCharacterId: string;

function NecoHostIdleMs: Cardinal;
function NecoHostButtonDown: Boolean;

implementation

uses
  System.Math, Neco.Mascot.Sound;

var
  GShown: Boolean = True;
  GSound: Boolean = True;
  GChaos: Integer = 2;
  GCharId: string = 'aacc';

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
  if not AValue then
    NecoSoundStop;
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

procedure NecoSetCharacterId(const AValue: string);
begin
  GCharId := AValue.ToLower;
end;

function NecoCharacterId: string;
begin
  Result := GCharId;
end;

function NecoHostIdleMs: Cardinal;
begin
  if Assigned(NecoHost.SystemIdleMs) then
    Result := NecoHost.SystemIdleMs()
  else
    Result := 0;
end;

function NecoHostButtonDown: Boolean;
begin
  Result := not Assigned(NecoHost.LeftButtonDown) or NecoHost.LeftButtonDown();
end;

end.
