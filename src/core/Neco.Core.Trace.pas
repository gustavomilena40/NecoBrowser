unit Neco.Core.Trace;

{ Rastro de tempos para diagnóstico. Desligado por padrão: só grava se a variável de
  ambiente NECO_TRACE apontar para um arquivo. Cada linha: milissegundos desde o início
  do processo, TAB, texto. No Android vai sempre para o logcat (etiqueta NecoWeb), porque
  lá não há como passar variável de ambiente ao app.
  Sem FMX e sem Winapi: compila em Windows e Android. }

interface

function NecoTraceOn: Boolean;
procedure NecoTrace(const AText: string);
/// Milissegundos desde o início do processo (relógio monotônico).
function NecoTraceMs: Double;

implementation

uses
  System.SysUtils, System.Classes, System.Diagnostics
  {$IFDEF ANDROID}, Androidapi.Log{$ENDIF};

var
  GFile: string;
  GWatch: TStopwatch;

function NecoTraceOn: Boolean;
begin
  Result := GFile <> '';
end;

function NecoTraceMs: Double;
begin
  Result := GWatch.Elapsed.TotalMilliseconds;
end;

procedure NecoTrace(const AText: string);
var
  F: TStreamWriter;
  {$IFDEF ANDROID}
  M: TMarshaller;
  {$ENDIF}
begin
  {$IFDEF ANDROID}
  __android_log_write(ANDROID_LOG_INFO, 'NecoWeb', M.AsUtf8(AText).ToPointer);
  {$ENDIF}
  if GFile = '' then
    Exit;
  try
    F := TStreamWriter.Create(GFile, True, TEncoding.UTF8);
    try
      F.WriteLine(FormatFloat('0.0', NecoTraceMs) + #9 + AText);
    finally
      F.Free;
    end;
  except
    // Diagnóstico nunca derruba o app.
  end;
end;

initialization
  GWatch := TStopwatch.StartNew;
  GFile := GetEnvironmentVariable('NECO_TRACE');

end.
