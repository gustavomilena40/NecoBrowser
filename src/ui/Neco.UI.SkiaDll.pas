unit Neco.UI.SkiaDll;

{ A sk4d.dll (Skia, ligado no .dpr com GlobalUseSkia) vai embutida no exe, comprimida
  (tools\neco_embutidos.py). O Skia carrega a DLL pelo nome na inicialização das units do FMX;
  numa máquina sem Delphi ela não está nem ao lado do exe nem no PATH, e o exe morria com
  "Runtime error 217" antes de abrir a janela.

  Esta unit vem antes do FMX no .dpr e só usa a RTL: se não houver sk4d.dll ao lado do exe,
  extrai a embutida para %LOCALAPPDATA%\NecoBrowser\bin\<x64|x86> e carrega a DLL de lá. O
  LoadLibrary('sk4d.dll') do Skia então acha a DLL já carregada. }

interface

implementation

{$IFDEF MSWINDOWS}
uses
  Winapi.Windows, System.SysUtils, System.Classes, System.IOUtils, System.ZLib;

{$IFDEF WIN64}
{$R NecoSkia64.res}
{$ELSE}
{$R NecoSkia32.res}
{$ENDIF}

const
  CDllName = 'sk4d.dll';
  CResName = 'NECO_SK4D';

/// Pasta da cópia extraída (a mesma em que a WebView2Loader.dll embutida é extraída).
function SkiaFolder: string;
begin
  Result := TPath.Combine(TPath.Combine(TPath.GetCachePath, 'NecoBrowser'),
    'bin' + PathDelim + {$IFDEF WIN64}'x64'{$ELSE}'x86'{$ENDIF});
end;

/// Extrai a DLL embutida para APath, se ainda não estiver lá com o mesmo tamanho. O recurso
/// começa com o tamanho original (8 bytes) e segue com a DLL comprimida em zlib.
function ExtractSkia(const APath: string): Boolean;
var
  RS: TResourceStream;
  Z: TZDecompressionStream;
  F: TFileStream;
  Size: Int64;
  Tmp: string;
begin
  Result := False;
  if FindResource(HInstance, CResName, RT_RCDATA) = 0 then
    Exit;
  RS := TResourceStream.Create(HInstance, CResName, RT_RCDATA);
  try
    RS.ReadBuffer(Size, SizeOf(Size));
    if TFile.Exists(APath) and (TFile.GetSize(APath) = Size) then
      Exit(True);
    ForceDirectories(ExtractFilePath(APath));
    // Grava ao lado e troca de uma vez: outra instância pode estar usando a antiga.
    Tmp := APath + '.' + IntToStr(GetCurrentProcessId) + '.tmp';
    Z := TZDecompressionStream.Create(RS);
    try
      F := TFileStream.Create(Tmp, fmCreate);
      try
        F.CopyFrom(Z, Size);
      finally
        F.Free;
      end;
    finally
      Z.Free;
    end;
    if MoveFileEx(PChar(Tmp), PChar(APath), MOVEFILE_REPLACE_EXISTING) then
      Result := True
    else
    begin
      System.SysUtils.DeleteFile(Tmp);
      Result := TFile.Exists(APath) and (TFile.GetSize(APath) = Size);
    end;
  finally
    RS.Free;
  end;
end;

procedure PrepareSkia;
var
  P: string;
  Ok: Boolean;
  FilePart: PChar;
begin
  // A do lado do exe ganha: o Skia a acha sozinho.
  if FileExists(ExtractFilePath(ParamStr(0)) + CDllName) then
    Exit;
  P := TPath.Combine(SkiaFolder, CDllName);
  try
    Ok := ExtractSkia(P) and (LoadLibrary(PChar(P)) <> 0);
  except
    Ok := False;
  end;
  // Se falhou, o Skia ainda tenta pelo PATH (máquina com Delphi). Sem ela, avisa e sai em vez
  // do "Runtime error 217" sem explicação.
  if not Ok and (SearchPath(nil, CDllName, nil, 0, nil, FilePart) = 0) then
  begin
    MessageBox(0, PChar('O NecoBrowser não conseguiu preparar a sk4d.dll em ' + SkiaFolder +
      '.'#13#10#13#10'Confira se há espaço em disco e permissão de escrita nessa pasta, ou ' +
      'coloque a sk4d.dll ao lado do NecoBrowser.exe.'), 'NecoBrowser', MB_ICONERROR or MB_OK);
    ExitProcess(1);
  end;
end;

initialization
  PrepareSkia;
{$ENDIF}

end.
