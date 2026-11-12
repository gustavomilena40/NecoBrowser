unit Neco.Engine.AndroidBridge;

{ Importação JNI da ponte Java do NecoBrowser (java\...\NecoWebView.java, em lib\necoweb.jar).
  Só estas duas classes: o resto da API do WebView fica no Java, que confere a versão do Android.
  O Delphi implementa o NecoWebListener com um TJavaLocal (ver Neco.Engine.AndroidWebView). }

interface

{$IFDEF ANDROID}

uses
  Androidapi.JNIBridge, Androidapi.JNI.JavaTypes, Androidapi.JNI.App;

const
  // Mesmos valores das constantes EV_ do NecoWebView.java.
  NWV_READY = 1;
  NWV_PAGE_STARTED = 2;
  NWV_PAGE_FINISHED = 3;
  NWV_PROGRESS = 4;
  NWV_TITLE = 5;
  NWV_URL = 6;
  NWV_ERROR = 7;
  NWV_CONSOLE = 8;
  NWV_KEYBOARD = 9;
  NWV_NEW_WINDOW = 10;
  NWV_DOWNLOAD = 11;
  NWV_FULLSCREEN = 12;
  NWV_FAVICON = 13;
  NWV_FOCUS = 14;
  NWV_EXTERNAL = 15;
  NWV_CONTEXT = 16;
  /// KeyEvent.KEYCODE_BACK: o botão voltar, repassado pelo onKey quando a página tem o foco.
  NWV_KEYCODE_BACK = 4;
  /// Erro próprio do NecoWebView: certificado inválido.
  NWV_ERROR_SSL = -1000;

type
  JNecoWebListener = interface;
  JNecoWebView = interface;

  JNecoWebListenerClass = interface(IJavaClass)
    ['{2E4B1C55-7A0B-4E5B-9B0C-5D1F0E7C4A11}']
  end;

  [JavaSignature('io/github/gustavomilena40/necobrowser/NecoWebListener')]
  JNecoWebListener = interface(IJavaInstance)
    ['{8C3D2B6A-1F47-4C3E-A6B2-7E9D5A0C1B22}']
    /// Thread de fundo do WebView. True = bloquear.
    function shouldBlock(id: Integer; url: JString): Boolean; cdecl;
    /// Thread de interface do Android (a mesma do Delphi).
    procedure onEvent(id: Integer; kind: Integer; text: JString; value: Integer); cdecl;
    /// Tecla de teclado físico com Ctrl/Alt, F1 a F12 ou Esc. True = tratada.
    function onKey(id: Integer; keyCode: Integer; meta: Integer): Boolean; cdecl;
  end;
  TJNecoWebListener = class(TJavaGenericImport<JNecoWebListenerClass, JNecoWebListener>) end;

  JNecoWebViewClass = interface(JObjectClass)
    ['{5A9E7F31-3C28-4D6B-8E15-2B4C6D8F0A33}']
    {class} function init(activity: JActivity; id: Integer; listener: JNecoWebListener): JNecoWebView; cdecl;
    {class} procedure log(text: JString); cdecl;
    {class} function isUiThread: Boolean; cdecl;
    {class} function providerVersion: JString; cdecl;
    {class} function takeFilterStats: JString; cdecl;
    {class} function appPss: Int64; cdecl;
    {class} procedure setBackground(argb: Integer); cdecl;
    {class} procedure setDarkTheme(dark: Boolean); cdecl;
    {class} procedure pauseAll; cdecl;
    {class} procedure resumeAll; cdecl;
    {class} function queryDownload(id: Int64): JString; cdecl;
    {class} procedure cancelDownload(id: Int64); cdecl;
    {class} function openDownloaded(localUri: JString): Boolean; cdecl;
    {class} procedure showDownloads; cdecl;
    {class} function hasHardwareKeyboard: Boolean; cdecl;
    {class} procedure toast(text: JString); cdecl;
    {class} procedure toBack; cdecl;
  end;

  [JavaSignature('io/github/gustavomilena40/necobrowser/NecoWebView')]
  JNecoWebView = interface(JObject)
    ['{9B1F3E57-6D4A-4F2C-B7E3-1A5C8D9E2B44}']
    procedure setBounds(x, y, w, h: Integer); cdecl;
    procedure setVisible(visible: Boolean); cdecl;
    procedure loadUrl(url: JString); cdecl;
    procedure loadHtml(html, baseUrl: JString); cdecl;
    procedure goBack; cdecl;
    procedure goForward; cdecl;
    procedure reload; cdecl;
    procedure stop; cdecl;
    procedure evaluate(script: JString); cdecl;
    procedure focus; cdecl;
    procedure blur; cdecl;
    procedure setFilterOn(on: Boolean); cdecl;
    procedure setAutofill(on: Boolean); cdecl;
    procedure pause; cdecl;
    procedure pauseMedia; cdecl;
    procedure resume; cdecl;
    procedure setDarkMode(dark: Boolean); cdecl;
    procedure exitFullScreen; cdecl;
    function capture(maxWidth: Integer): JString; cdecl;
    procedure download(url: JString); cdecl;
    procedure destroy; cdecl;
    function getUrl: JString; cdecl;
    function getTitle: JString; cdecl;
    function isLoading: Boolean; cdecl;
    function canGoBack: Boolean; cdecl;
    function canGoForward: Boolean; cdecl;
  end;
  TJNecoWebView = class(TJavaGenericImport<JNecoWebViewClass, JNecoWebView>) end;

/// Escreve no logcat (etiqueta NecoWeb).
procedure NecoAndroidLog(const AText: string);
/// Aviso curto do sistema no pé da tela (fica por cima da página).
procedure NecoAndroidToast(const AText: string);
/// Há teclado físico ligado?
function NecoAndroidHardwareKeyboard: Boolean;
/// Manda o app para o fundo, sem fechar.
procedure NecoAndroidToBack;

{$ENDIF}

implementation

{$IFDEF ANDROID}

uses
  Androidapi.Helpers;

procedure NecoAndroidLog(const AText: string);
begin
  TJNecoWebView.JavaClass.log(StringToJString(AText));
end;

procedure NecoAndroidToast(const AText: string);
begin
  TJNecoWebView.JavaClass.toast(StringToJString(AText));
end;

function NecoAndroidHardwareKeyboard: Boolean;
begin
  Result := TJNecoWebView.JavaClass.hasHardwareKeyboard;
end;

procedure NecoAndroidToBack;
begin
  TJNecoWebView.JavaClass.toBack;
end;

procedure RegisterTypes;
begin
  TRegTypes.RegisterType('Neco.Engine.AndroidBridge.JNecoWebListener', TypeInfo(JNecoWebListener));
  TRegTypes.RegisterType('Neco.Engine.AndroidBridge.JNecoWebView', TypeInfo(JNecoWebView));
end;

initialization
  RegisterTypes;
{$ENDIF}

end.
