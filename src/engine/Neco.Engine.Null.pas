unit Neco.Engine.Null;

{ Motor vazio: cumpre o INecoEngine sem mostrar página nenhuma.
  Serve à plataforma que ainda não tem motor (Android, até a etapa 2 da fase 2) e a testes da
  tela. Navigate só guarda o endereço; nenhum evento dispara. }

interface

uses
  System.SysUtils, System.Types, Neco.Engine.Intf;

type
  TNecoNullEngine = class(TNecoEngineBase, INecoEngine)
  private
    FUrl: string;
    FClosed: Boolean;
  public
    procedure Navigate(const AUrl: string);
    procedure GoBack;
    procedure GoForward;
    procedure Reload;
    procedure Stop;
    function CanGoBack: Boolean;
    function CanGoForward: Boolean;
    function IsReady: Boolean;
    function IsLoading: Boolean;
    function GetUrl: string;
    function GetTitle: string;
    procedure SetBounds(const ARect: TRect);
    procedure SetVisible(AVisible: Boolean);
    procedure Focus;
    procedure Blur;
    procedure ExecuteScript(const AScript: string);
    procedure SetDarkMode(ADark: Boolean);
    procedure SetAutofill(AForms, APasswords: Boolean);
    procedure OpenTaskManager;
    procedure Close;
    procedure SetParentWindow(AWnd: NativeUInt);
    procedure CapturePreview(AMaxWidth: Integer; const ADone: TNecoCaptureProc);
    procedure DownloadUrl(const AUrl: string);
  end;

implementation

{ TNecoNullEngine }

procedure TNecoNullEngine.Navigate(const AUrl: string);
begin
  if not FClosed then
    FUrl := AUrl;
end;

procedure TNecoNullEngine.GoBack;
begin
end;

procedure TNecoNullEngine.GoForward;
begin
end;

procedure TNecoNullEngine.Reload;
begin
end;

procedure TNecoNullEngine.Stop;
begin
end;

function TNecoNullEngine.CanGoBack: Boolean;
begin
  Result := False;
end;

function TNecoNullEngine.CanGoForward: Boolean;
begin
  Result := False;
end;

function TNecoNullEngine.IsReady: Boolean;
begin
  Result := not FClosed;
end;

function TNecoNullEngine.IsLoading: Boolean;
begin
  Result := False;
end;

function TNecoNullEngine.GetUrl: string;
begin
  Result := FUrl;
end;

function TNecoNullEngine.GetTitle: string;
begin
  Result := '';
end;

procedure TNecoNullEngine.SetBounds(const ARect: TRect);
begin
end;

procedure TNecoNullEngine.SetVisible(AVisible: Boolean);
begin
end;

procedure TNecoNullEngine.Focus;
begin
end;

procedure TNecoNullEngine.Blur;
begin
end;

procedure TNecoNullEngine.ExecuteScript(const AScript: string);
begin
end;

procedure TNecoNullEngine.SetDarkMode(ADark: Boolean);
begin
end;

procedure TNecoNullEngine.SetAutofill(AForms, APasswords: Boolean);
begin
end;

procedure TNecoNullEngine.OpenTaskManager;
begin
end;

procedure TNecoNullEngine.Close;
begin
  FClosed := True;
  ClearEvents;
end;

procedure TNecoNullEngine.SetParentWindow(AWnd: NativeUInt);
begin
end;

procedure TNecoNullEngine.CapturePreview(AMaxWidth: Integer; const ADone: TNecoCaptureProc);
begin
  if Assigned(ADone) then
    ADone(nil);
end;

procedure TNecoNullEngine.DownloadUrl(const AUrl: string);
begin
end;

end.
