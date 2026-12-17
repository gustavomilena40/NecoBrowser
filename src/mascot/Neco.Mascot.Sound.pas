unit Neco.Mascot.Sound;

{ Som das Necos: um canal só (PlaySound do Windows), com a voz que está falando protegida —
  efeito não corta voz. Os sons são recursos RCDATA (WAV) do exe; a duração de cada um vem do
  índice da personagem (NecoSoundRegister). No Android não toca nada. }

interface

/// Duração (ms) de um som embutido, lida do índice da personagem.
procedure NecoSoundRegister(const ARes: string; AMs: Integer);
/// Toca um som embutido. Voz: guarda o canal até acabar; efeito: só se nenhuma voz estiver tocando.
procedure NecoSoundPlay(const ARes: string; AVoice: Boolean);
/// Os sons de um passo: uma voz sorteada e todos os efeitos.
procedure NecoSoundStep(const AVoices, AEffects: TArray<string>);
/// Corta o que estiver tocando.
procedure NecoSoundStop;

implementation

uses
  {$IFDEF MSWINDOWS}Winapi.Windows, Winapi.MMSystem,{$ENDIF}
  System.Classes, System.Generics.Collections, System.Diagnostics;

var
  GSounds: TDictionary<string, Integer>; // recurso -> duração em ms
  GSoundClock: TStopwatch;
  {$IFDEF MSWINDOWS}
  GVoiceUntil: Int64; // a voz que está falando termina aqui (GSoundClock)
  {$ENDIF}

procedure NecoSoundRegister(const ARes: string; AMs: Integer);
begin
  GSounds.AddOrSetValue(ARes, AMs);
end;

procedure NecoSoundPlay(const ARes: string; AVoice: Boolean);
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
    GSounds.TryGetValue(ARes, Ms) then
    GVoiceUntil := T + Ms;
end;
{$ELSE}
begin
end;
{$ENDIF}

procedure NecoSoundStep(const AVoices, AEffects: TArray<string>);
var
  E: string;
begin
  if Length(AVoices) > 0 then
    NecoSoundPlay(AVoices[Random(Length(AVoices))], True);
  for E in AEffects do
    NecoSoundPlay(E, False);
end;

procedure NecoSoundStop;
begin
  {$IFDEF MSWINDOWS}
  PlaySound(nil, 0, 0);
  {$ENDIF}
end;

initialization
  GSounds := TDictionary<string, Integer>.Create;
  GSoundClock := TStopwatch.StartNew;

finalization
  // O som tocando lê a memória do recurso: para antes de o exe descarregar.
  NecoSoundStop;
  GSounds.Free;

end.
