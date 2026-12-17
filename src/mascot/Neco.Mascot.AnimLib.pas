unit Neco.Mascot.AnimLib;

{ As animações de uma personagem, lidas dos recursos do exe que o tools/neco_sprites.py
  gera (src/mascot/Neco<ID>.res; formato do índice em tools/necogen/__init__.py).

  Carga preguiçosa: as folhas só vão para a memória na primeira vez que alguém pede uma
  animação da personagem (a que mora na faixa, ou uma visitante). }

interface

uses
  System.SysUtils, System.Classes, System.Generics.Collections,
  Neco.Mascot.Anim;

type
  TNecoLibrary = class
  private
    FId: string;
    FPrefix: string;
    FName: string;
    FPixel: Boolean;
    FLoaded: Boolean;
    FAnims: TObjectDictionary<string, TNecoAnim>;
    FOrder: TArray<string>;
    procedure Load;
    function GetName: string;
  public
    constructor Create(const AId: string);
    destructor Destroy; override;
    /// A animação (nil se a personagem não tem).
    function Anim(const AName: string): TNecoAnim;
    function Has(const AName: string): Boolean;
    /// Nomes das animações, na ordem do gerador.
    function Names: TArray<string>;
    /// Os bytes de um recurso da personagem (a folha PNG, para o script da página).
    function ResourceBytes(const ARes: string): TBytes;
    /// Os sprites carregaram? (o exe tem o índice da personagem e a animação 'idle')
    function Available: Boolean;
    property Id: string read FId;
    /// Nome que o gerador gravou no índice.
    property Name: string read GetName;
    property Pixel: Boolean read FPixel;
  end;

/// Um recurso RCDATA do exe, ou nil.
function NecoResourceStream(const AName: string): TResourceStream;

implementation

uses
  System.Types, {$IFDEF MSWINDOWS}Winapi.Windows,{$ENDIF} System.Math, FMX.Graphics, Neco.Mascot.Sound;

function NecoResourceStream(const AName: string): TResourceStream;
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

{ TNecoLibrary }

constructor TNecoLibrary.Create(const AId: string);
begin
  inherited Create;
  FId := AId;
  FPrefix := 'NECO_' + AId.ToUpper + '_';
  FPixel := True;
  FAnims := TObjectDictionary<string, TNecoAnim>.Create([doOwnsValues]);
end;

destructor TNecoLibrary.Destroy;
begin
  FAnims.Free;
  inherited;
end;

procedure TNecoLibrary.Load;
var
  RS: TResourceStream;
  Lines: TStringList;
  Line: string;
  F: TArray<string>;
  A: TNecoAnim;
  I: Integer;
begin
  if FLoaded then
    Exit;
  FLoaded := True;
  Lines := TStringList.Create;
  try
    RS := NecoResourceStream(FPrefix + 'INDEX');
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
      if Line.StartsWith('@') then
      begin
        if (F[0] = '@som') and (Length(F) >= 3) then
          NecoSoundRegister(F[1], StrToIntDef(F[2], 0))
        else if (F[0] = '@personagem') and (Length(F) >= 4) then
        begin
          FName := F[2];
          FPixel := F[3] <> 'pixel=0';
        end;
        Continue;
      end;
      // nome|res|células|larg|alt|ancoraX|chaoY|colunas|repete|passos|ms|voltaPara|fundo|sons
      // O Split pode deixar de fora o último campo vazio (sem sons).
      if Length(F) < 13 then
        Continue;
      RS := NecoResourceStream(F[1]);
      if RS = nil then
        Continue;
      A := TNecoAnim.Create;
      try
        A.Name := F[0];
        A.ResName := F[1];
        A.Pixel := FPixel;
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
        A.Deep := EnsureRange(StrToIntDef(F[12], 0), 0, 3);
        if (Length(A.Steps) = 0) or (Length(A.Steps) <> Length(A.StepMs)) then
          Abort;
        for I := 0 to High(A.Steps) do
        begin
          if A.Steps[I] >= A.Cells then
            A.Steps[I] := -1;
          A.StepMs[I] := Max(17, A.StepMs[I]);
        end;
        if Length(F) > 13 then
          ParseSounds(A, F[13])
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
      begin
        if not FAnims.ContainsKey(A.Name) then
          FOrder := FOrder + [A.Name];
        FAnims.AddOrSetValue(A.Name, A);
      end;
    end;
  finally
    Lines.Free;
  end;
end;

function TNecoLibrary.Anim(const AName: string): TNecoAnim;
begin
  Load;
  if not FAnims.TryGetValue(AName, Result) then
    Result := nil;
end;

function TNecoLibrary.Has(const AName: string): Boolean;
begin
  Result := Anim(AName) <> nil;
end;

function TNecoLibrary.Names: TArray<string>;
begin
  Load;
  Result := Copy(FOrder);
end;

function TNecoLibrary.Available: Boolean;
begin
  Result := Has('idle');
end;

function TNecoLibrary.GetName: string;
begin
  Load;
  Result := FName;
end;

function TNecoLibrary.ResourceBytes(const ARes: string): TBytes;
var
  RS: TResourceStream;
begin
  Result := nil;
  RS := NecoResourceStream(ARes);
  if RS = nil then
    Exit;
  try
    SetLength(Result, RS.Size);
    if RS.Size > 0 then
      RS.ReadBuffer(Result[0], RS.Size);
  finally
    RS.Free;
  end;
end;

end.
