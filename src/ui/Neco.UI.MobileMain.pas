unit Neco.UI.MobileMain;

{ Tela do NecoBrowser no celular (fase 2).
  Etapa 0: só a faixa com a Neco e um texto, sobre o motor vazio. A barra de endereço, os
  botões, a grade de abas e os painéis entram na etapa 3. A tela é montada em código, como a
  do Windows (Neco.UI.Main), e as cores vêm de Neco.UI.Theme. }

interface

uses
  System.SysUtils, System.Classes, System.Types, System.UITypes,
  FMX.Types, FMX.Controls, FMX.Forms, FMX.Graphics, FMX.Objects, FMX.StdCtrls, FMX.Layouts,
  Neco.Engine.Intf, Neco.UI.Theme, Neco.UI.Neco;

type
  TFormMobile = class(TForm)
  private
    FStrip: TRectangle;
    FStage: TNecoStage;
    FBody: TLayout;
    FInfo: TLabel;
    FEngine: INecoEngine;
    procedure BuildUI;
    procedure FormResized(Sender: TObject);
    procedure StripTap(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Single);
    procedure FormClose(Sender: TObject; var Action: TCloseAction);
    function ScreenText: string;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
  end;

var
  FormMobile: TFormMobile;

implementation

uses
  FMX.Platform, Neco.Core.Settings, Neco.Engine.Factory;

{ TFormMobile }

constructor TFormMobile.Create(AOwner: TComponent);
begin
  // A tela não tem .fmx: tudo é montado em BuildUI.
  inherited CreateNew(AOwner);
  Caption := 'NecoBrowser';
  NecoSetTheme(ntDark);
  Fill.Kind := TBrushKind.Solid;
  Fill.Color := Palette.Toolbar;
  OnClose := FormClose;
  BuildUI;
  FEngine := NecoCreateEngine(Self);
end;

destructor TFormMobile.Destroy;
begin
  if FEngine <> nil then
    FEngine.Close;
  FEngine := nil;
  inherited;
end;

procedure TFormMobile.BuildUI;
begin
  FStrip := TRectangle.Create(Self);
  FStrip.Parent := Self;
  FStrip.Align := TAlignLayout.Top;
  FStrip.Height := CTabStripHeight;
  FStrip.Fill.Color := Palette.Window;
  FStrip.Stroke.Kind := TBrushKind.None;
  FStrip.OnMouseDown := StripTap;

  // A Neco não recebe toque (HitTest falso); a faixa confere se o toque foi nela.
  // O assento acompanha a largura do form (abrir e girar a tela): o OnResized de um
  // controle com Align = Contents não dispara no Android.
  FStage := TNecoStage.Create(Self);
  FStage.Parent := FStrip;
  FStage.Align := TAlignLayout.Contents;
  OnResize := FormResized;

  FBody := TLayout.Create(Self);
  FBody.Parent := Self;
  FBody.Align := TAlignLayout.Client;
  FBody.Padding.Rect := TRectF.Create(16, 24, 16, 16);

  NecoNewLabel(Self, FBody, 'NecoBrowser no Android', 20, Palette.Text).Align :=
    TAlignLayout.Top;
  FInfo := NecoNewLabel(Self, FBody, '', CFontSize, Palette.TextMuted);
  // Os alinhados em cima seguem a ordem do Y: este fica abaixo do título.
  FInfo.Position.Y := 1000;
  FInfo.Align := TAlignLayout.Top;
  FInfo.Margins.Top := 12;
  FInfo.WordWrap := True;
  FInfo.AutoSize := True;
  FInfo.Text := 'Etapa 0: a base do projeto. As páginas chegam na etapa 1.' + sLineBreak +
    sLineBreak + ScreenText + sLineBreak + sLineBreak +
    'Toque na Neco. O botão voltar fecha o app.';
end;

function TFormMobile.ScreenText: string;
var
  S: IFMXScreenService;
  Sz: TPointF;
begin
  Result := '';
  if TPlatformServices.Current.SupportsPlatformService(IFMXScreenService, S) then
  begin
    Sz := S.GetScreenSize;
    Result := Format('Tela: %.0f x %.0f (escala %.2f)', [Sz.X, Sz.Y, S.GetScreenScale]);
  end;
end;

procedure TFormMobile.FormResized(Sender: TObject);
begin
  FStage.SeatX := ClientWidth / 2;
end;

procedure TFormMobile.StripTap(Sender: TObject; Button: TMouseButton; Shift: TShiftState;
  X, Y: Single);
begin
  if FStage.HitActor(FStage.AbsoluteToLocal(FStrip.LocalToAbsolute(TPointF.Create(X, Y)))) then
    FStage.Poke;
end;

procedure TFormMobile.FormClose(Sender: TObject; var Action: TCloseAction);
begin
  FStage.Stop;
end;

end.
