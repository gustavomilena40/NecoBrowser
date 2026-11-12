package io.github.gustavomilena40.necobrowser;

import android.annotation.SuppressLint;
import android.app.Activity;
import android.app.DownloadManager;
import android.content.ActivityNotFoundException;
import android.content.Context;
import android.content.Intent;
import android.content.pm.PackageInfo;
import android.content.res.Configuration;
import android.graphics.Canvas;
import android.os.Handler;
import android.database.Cursor;
import android.graphics.Bitmap;
import android.net.Uri;
import android.net.http.SslError;
import android.os.Build;
import android.os.Debug;
import android.os.Environment;
import android.os.Looper;
import android.os.Message;
import android.util.Base64;
import android.util.Log;
import android.view.ContextThemeWrapper;
import android.view.KeyEvent;
import android.view.View;
import android.view.ViewGroup;
import android.view.WindowInsets;
import android.view.inputmethod.InputMethodManager;
import android.webkit.ConsoleMessage;
import android.webkit.CookieManager;
import android.webkit.DownloadListener;
import android.webkit.SslErrorHandler;
import android.webkit.URLUtil;
import android.webkit.WebChromeClient;
import android.webkit.WebResourceError;
import android.webkit.WebResourceRequest;
import android.webkit.WebResourceResponse;
import android.webkit.WebSettings;
import android.webkit.WebView;
import android.webkit.WebViewClient;
import android.widget.FrameLayout;
import android.widget.Toast;

import java.io.ByteArrayInputStream;
import java.io.ByteArrayOutputStream;
import java.util.ArrayList;

/**
 * Um WebView do NecoBrowser. O Delphi não implementa classes Java, só interfaces: por isso o
 * WebViewClient e o WebChromeClient ficam aqui, e cada evento vai ao Delphi pelo NecoWebListener.
 *
 * Os métodos públicos podem ser chamados de qualquer thread: o que mexe no WebView vai para a
 * thread de interface. Os getters leem o último estado conhecido, guardado pelos eventos.
 * Toda API nova do Android fica aqui, conferindo Build.VERSION.SDK_INT.
 *
 * Java 8 sem lambdas: o android.jar não traz o LambdaMetafactory e o dexer do Delphi não faz
 * desugaring. Por isso as classes anônimas.
 *
 * Achados da prova técnica (docs/2026-11-12_14-55-00_claude_prova-android-etapa1.md):
 * a camada fica no layout do form do FMX; o teclado encolhe o WebView; o som da página só
 * para com pauseMedia; o tema escuro vem do Context do WebView.
 */
public class NecoWebView {
    public static final int EV_READY = 1;
    public static final int EV_PAGE_STARTED = 2;   // text = url
    public static final int EV_PAGE_FINISHED = 3;  // text = url
    public static final int EV_PROGRESS = 4;       // value = 0..100
    public static final int EV_TITLE = 5;          // text = título
    public static final int EV_URL = 6;            // text = url (histórico mudou)
    public static final int EV_ERROR = 7;          // value = código do WebViewClient, text = descrição
    public static final int EV_CONSOLE = 8;        // text = mensagem do console da página
    public static final int EV_KEYBOARD = 9;       // value = px do teclado cobrindo a camada (0 = fechado)
    public static final int EV_NEW_WINDOW = 10;    // text = url (pop-up ou link com target)
    public static final int EV_DOWNLOAD = 11;      // text = id \n url \n nome do arquivo; value = 0 ok, 1 falhou
    public static final int EV_FULLSCREEN = 12;    // value = 1 entrou, 0 saiu
    public static final int EV_FAVICON = 13;       // text = PNG em Base64
    public static final int EV_FOCUS = 14;         // a página ganhou o foco
    public static final int EV_EXTERNAL = 15;      // text = endereço entregue a outro app (intent:, tel:...)
    public static final int EV_CONTEXT = 16;       // toque longo: text = link \n imagem (um dos dois pode vir vazio)

    /** Código de erro próprio: certificado inválido (onReceivedSslError). */
    public static final int ERROR_SSL = -1000;

    private static final String TAG = "NecoWeb";
    private static FrameLayout sLayer;
    private static Activity sActivity;
    // Qualquer WebView vivo: pauseTimers e resumeTimers valem para todos.
    private static WebView sAny;
    private static int sBackground = 0xFFFFFFFF;
    private static volatile boolean sDarkTheme;

    // Medição do bloqueador (todas as abas): chamadas ao Delphi e tempo gasto nelas.
    private static final Object sStatsLock = new Object();
    private static long sFilterCalls, sFilterBlocked, sFilterNanos, sFilterMaxNanos, sFilterErrors;

    // Teclado virtual: o FMX não encolhe a janela, então cada WebView encolhe sozinho até o
    // topo do teclado (senão o teclado cobre o campo onde se digita).
    private static final ArrayList<NecoWebView> sViews = new ArrayList<NecoWebView>();
    private static int sKeyboard = -1;

    // Tela cheia de vídeo: só uma por vez, por cima de tudo.
    private static FrameLayout sFull;
    private static WebChromeClient.CustomViewCallback sFullCallback;
    private static NecoWebView sFullOwner;

    private final Activity mActivity;
    private final int mId;
    private final NecoWebListener mListener;
    private ContextThemeWrapper mTheme;
    private WebView mView;
    // Lugar pedido pelo Delphi; a altura aplicada pode ser menor (teclado aberto).
    private int mX, mY, mW = 1, mH = 1;
    private volatile boolean mFilterOn = true;
    private volatile boolean mDestroyed;
    private volatile String mUrl = "";
    private volatile String mTitle = "";
    private volatile boolean mLoading, mCanBack, mCanForward;

    public NecoWebView(Activity activity, int id, NecoWebListener listener) {
        mActivity = activity;
        mId = id;
        mListener = listener;
        sActivity = activity;
        ui(new Runnable() { public void run() { create(); } });
    }

    // ---- utilidades ----

    public static void log(String text) {
        Log.i(TAG, text);
    }

    public static boolean isUiThread() {
        return Looper.myLooper() == Looper.getMainLooper();
    }

    /** Versão do WebView do sistema ("" se não der para saber). */
    public static String providerVersion() {
        if (Build.VERSION.SDK_INT >= 26) {
            PackageInfo p = WebView.getCurrentWebViewPackage();
            if (p != null) return p.packageName + " " + p.versionName;
        }
        return "";
    }

    /** "chamadas;bloqueadas;ms total;ms maior;erros" e zera os contadores. */
    public static String takeFilterStats() {
        synchronized (sStatsLock) {
            String s = sFilterCalls + ";" + sFilterBlocked + ";" + (sFilterNanos / 1000000.0) + ";"
                    + (sFilterMaxNanos / 1000000.0) + ";" + sFilterErrors;
            sFilterCalls = sFilterBlocked = sFilterNanos = sFilterMaxNanos = sFilterErrors = 0;
            return s;
        }
    }

    /** Memória do próprio processo do app (PSS, bytes). O processo da página não dá para medir. */
    public static long appPss() {
        return Debug.getPss() * 1024L;
    }

    /** Cor $AARRGGBB pintada antes da página (WebViews novos). */
    public static void setBackground(int argb) {
        sBackground = argb;
    }

    /** Tema dos WebViews novos (os vivos mudam com setDarkMode). */
    public static void setDarkTheme(boolean dark) {
        sDarkTheme = dark;
    }

    /** Para os timers de JavaScript de todos os WebViews (app no fundo). */
    public static void pauseAll() {
        uiStatic(new Runnable() { public void run() { if (sAny != null) sAny.pauseTimers(); } });
    }

    public static void resumeAll() {
        uiStatic(new Runnable() { public void run() { if (sAny != null) sAny.resumeTimers(); } });
    }

    /** Há um teclado físico ligado (a tela de atalhos só aparece com ele). */
    public static boolean hasHardwareKeyboard() {
        if (sActivity == null) return false;
        Configuration c = sActivity.getResources().getConfiguration();
        return c.keyboard == Configuration.KEYBOARD_QWERTY
                && c.hardKeyboardHidden == Configuration.HARDKEYBOARDHIDDEN_NO;
    }

    /** Aviso curto do sistema, no pé da tela (por cima de tudo, até da página). */
    public static void toast(final String text) {
        uiStatic(new Runnable() { public void run() {
            if (sActivity != null) Toast.makeText(sActivity, text, Toast.LENGTH_SHORT).show();
        } });
    }

    /** Manda o app para o fundo sem fechar (o botão voltar sem nada para voltar, como no Chrome). */
    public static void toBack() {
        uiStatic(new Runnable() { public void run() {
            if (sActivity != null) sActivity.moveTaskToBack(true);
        } });
    }

    private void ui(Runnable r) {
        if (isUiThread()) r.run(); else mActivity.runOnUiThread(r);
    }

    private static void uiStatic(Runnable r) {
        if (isUiThread()) r.run(); else if (sActivity != null) sActivity.runOnUiThread(r);
    }

    private void event(int kind, String text, int value) {
        if (mDestroyed) return;
        try {
            mListener.onEvent(mId, kind, text == null ? "" : text, value);
        } catch (Throwable t) {
            Log.e(TAG, "onEvent " + kind, t);
        }
    }

    // ---- camada sobre o FMX ----

    /**
     * Camada onde ficam os WebViews. O lugar certo é o RelativeLayout do form do FMX (tag
     * "FMXForm"), logo depois do FormView (a SurfaceView onde o FMX desenha): é onde o próprio
     * Delphi põe os controles nativos. Esse layout só existe depois que o form aparece; até lá
     * a camada espera no android:id/content e muda de lugar em layerToFront.
     */
    private static FrameLayout layer(Activity a) {
        if (sLayer == null) {
            sLayer = new FrameLayout(a);
            a.addContentView(sLayer, new ViewGroup.LayoutParams(
                    ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.MATCH_PARENT));
            // Android 11+: o inset do teclado chega aqui mesmo com adjustNothing (o FMX não
            // redimensiona a janela). Antes do 11, a área visível da janela (layout global).
            sLayer.setOnApplyWindowInsetsListener(new View.OnApplyWindowInsetsListener() {
                public WindowInsets onApplyWindowInsets(View v, WindowInsets in) {
                    checkKeyboard();
                    return in;
                }
            });
            a.getWindow().getDecorView().getViewTreeObserver().addOnGlobalLayoutListener(
                    new android.view.ViewTreeObserver.OnGlobalLayoutListener() {
                        public void onGlobalLayout() { checkKeyboard(); }
                    });
        }
        return sLayer;
    }

    private static ViewGroup fmxFormLayout() {
        if (sActivity == null) return null;
        View c = sActivity.findViewById(android.R.id.content);
        if (!(c instanceof ViewGroup)) return null;
        View f = c.findViewWithTag("FMXForm");
        return (f instanceof ViewGroup) ? (ViewGroup) f : null;
    }

    private static void layerToFront() {
        if (sLayer == null) return;
        ViewGroup form = fmxFormLayout();
        ViewGroup parent = (ViewGroup) sLayer.getParent();
        if (form != null && parent != form) {
            if (parent != null) parent.removeView(sLayer);
            form.addView(sLayer, new ViewGroup.LayoutParams(
                    ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.MATCH_PARENT));
        } else {
            sLayer.bringToFront();
        }
    }

    /** Quanto da camada o teclado cobre, em px (0 = teclado fechado). */
    private static int keyboardCover() {
        if (sLayer == null || sLayer.getHeight() == 0) return 0;
        int[] loc = new int[2];
        sLayer.getLocationOnScreen(loc);
        int layerBottom = loc[1] + sLayer.getHeight();
        int imeTop;
        if (Build.VERSION.SDK_INT >= 30) {
            WindowInsets in = sLayer.getRootWindowInsets();
            if (in == null) return 0;
            int ime = in.getInsets(WindowInsets.Type.ime()).bottom;
            if (ime == 0) return 0;
            // O inset é contado a partir do pé da tela.
            int[] root = new int[2];
            sLayer.getRootView().getLocationOnScreen(root);
            imeTop = root[1] + sLayer.getRootView().getHeight() - ime;
        } else {
            android.graphics.Rect r = new android.graphics.Rect();
            sLayer.getWindowVisibleDisplayFrame(r);
            imeTop = r.bottom;
        }
        return Math.max(0, layerBottom - imeTop);
    }

    private static void checkKeyboard() {
        int k = keyboardCover();
        // Menos de 100 px é barra de navegação ou ruído, não teclado.
        if (k < 100) k = 0;
        if (k == sKeyboard) return;
        sKeyboard = k;
        for (NecoWebView v : sViews) {
            v.applyBounds();
            v.event(EV_KEYBOARD, "", k);
        }
    }

    private void applyBounds() {
        if (mView == null) return;
        int h = mH;
        if (sKeyboard > 0 && sLayer != null) {
            int livre = sLayer.getHeight() - sKeyboard - mY;
            if (livre < h) h = livre;
        }
        FrameLayout.LayoutParams lp = new FrameLayout.LayoutParams(Math.max(mW, 1), Math.max(h, 1));
        lp.leftMargin = mX;
        lp.topMargin = mY;
        mView.setLayoutParams(lp);
    }

    // ---- criação ----

    private static int themeRes(boolean dark) {
        return dark ? android.R.style.Theme_DeviceDefault : android.R.style.Theme_DeviceDefault_Light;
    }

    @SuppressLint("SetJavaScriptEnabled")
    private void create() {
        // Android 13+: o WebView só manda prefers-color-scheme: dark se o tema do Context dele
        // for escuro. O tema do FMX é claro, então o WebView tem um Context com tema próprio.
        mTheme = new ContextThemeWrapper(mActivity, themeRes(sDarkTheme));
        // O WebView manda as teclas direto ao Chromium e nunca chama o OnKeyListener:
        // os atalhos são pegos aqui, antes dele.
        WebView v = new WebView(mTheme) {
            @Override
            public boolean dispatchKeyEvent(KeyEvent e) {
                if (keyFromPage(e.getKeyCode(), e)) return true;
                return super.dispatchKeyEvent(e);
            }
        };
        WebSettings s = v.getSettings();
        s.setJavaScriptEnabled(true);
        s.setDomStorageEnabled(true);
        s.setLoadWithOverviewMode(true);
        s.setUseWideViewPort(true);
        s.setBuiltInZoomControls(true);
        s.setDisplayZoomControls(false);
        s.setSupportMultipleWindows(true);
        s.setJavaScriptCanOpenWindowsAutomatically(false);
        s.setMediaPlaybackRequiresUserGesture(true);
        // Como no Windows: o escuro só pede prefers-color-scheme; não pinta sites sem tema escuro.
        if (Build.VERSION.SDK_INT >= 33) s.setAlgorithmicDarkeningAllowed(false);
        v.setBackgroundColor(sBackground);
        v.setWebViewClient(new Client());
        v.setWebChromeClient(new Chrome());
        v.setDownloadListener(new Downloads());
        v.setOnFocusChangeListener(new View.OnFocusChangeListener() {
            public void onFocusChange(View view, boolean hasFocus) {
                if (hasFocus) event(EV_FOCUS, "", 0);
            }
        });
        v.setOnLongClickListener(new View.OnLongClickListener() {
            public boolean onLongClick(View view) {
                return longPress((WebView) view);
            }
        });
        v.setVisibility(View.GONE);
        layer(mActivity).addView(v, new FrameLayout.LayoutParams(1, 1));
        mView = v;
        sAny = v;
        sViews.add(this);
        event(EV_READY, "", 0);
    }

    /** Tecla cujo "apertar" o Delphi tratou: o "soltar" dela também não vai para a página. */
    private int mSwallowUp = -1;

    private boolean keyFromPage(int keyCode, KeyEvent e) {
        if (mDestroyed) return false;
        // Botão voltar com a página em foco: o Delphi decide (fechar o que está aberto,
        // voltar na página ou ir para o fundo), no soltar, como o FMX faz com o vkHardwareBack.
        if (keyCode == KeyEvent.KEYCODE_BACK) {
            if (e.getAction() == KeyEvent.ACTION_UP && !e.isCanceled()) {
                try {
                    mListener.onKey(mId, keyCode, 0);
                } catch (Throwable t) {
                    Log.e(TAG, "onKey voltar", t);
                }
            }
            return true;
        }
        if (e.getAction() == KeyEvent.ACTION_UP && keyCode == mSwallowUp) {
            mSwallowUp = -1;
            return true;
        }
        if (e.getAction() != KeyEvent.ACTION_DOWN) return false;
        boolean fn = (keyCode >= KeyEvent.KEYCODE_F1 && keyCode <= KeyEvent.KEYCODE_F12)
                || keyCode == KeyEvent.KEYCODE_ESCAPE;
        if (!fn && !e.isCtrlPressed() && !e.isAltPressed()) return false;
        try {
            boolean handled = mListener.onKey(mId, keyCode, e.getMetaState());
            if (handled) mSwallowUp = keyCode;
            return handled;
        } catch (Throwable t) {
            Log.e(TAG, "onKey", t);
            return false;
        }
    }

    // ---- comandos ----

    public void setBounds(final int x, final int y, final int w, final int h) {
        ui(new Runnable() { public void run() {
            mX = x;
            mY = y;
            mW = w;
            mH = h;
            applyBounds();
        } });
    }

    public void setVisible(final boolean visible) {
        ui(new Runnable() { public void run() {
            if (mView == null) return;
            mView.setVisibility(visible ? View.VISIBLE : View.GONE);
            if (visible) layerToFront();
        } });
    }

    public void loadUrl(final String url) {
        ui(new Runnable() { public void run() { if (mView != null) mView.loadUrl(url); } });
    }

    public void loadHtml(final String html, final String baseUrl) {
        ui(new Runnable() { public void run() {
            if (mView != null) mView.loadDataWithBaseURL(baseUrl, html, "text/html", "utf-8", null);
        } });
    }

    public void goBack() {
        ui(new Runnable() { public void run() {
            if (mView != null && mView.canGoBack()) mView.goBack();
        } });
    }

    public void goForward() {
        ui(new Runnable() { public void run() {
            if (mView != null && mView.canGoForward()) mView.goForward();
        } });
    }

    public void reload() {
        ui(new Runnable() { public void run() { if (mView != null) mView.reload(); } });
    }

    public void stop() {
        ui(new Runnable() { public void run() { if (mView != null) mView.stopLoading(); } });
    }

    public void evaluate(final String script) {
        ui(new Runnable() { public void run() {
            if (mView != null) mView.evaluateJavascript(script, null);
        } });
    }

    public void focus() {
        ui(new Runnable() { public void run() { if (mView != null) mView.requestFocus(); } });
    }

    /** Tira o foco da página e fecha o teclado virtual. */
    public void blur() {
        ui(new Runnable() { public void run() {
            if (mView == null) return;
            mView.clearFocus();
            InputMethodManager imm = (InputMethodManager) mActivity.getSystemService(Context.INPUT_METHOD_SERVICE);
            if (imm != null) imm.hideSoftInputFromWindow(mView.getWindowToken(), 0);
        } });
    }

    public void setFilterOn(boolean on) { mFilterOn = on; }

    /** Preenchimento automático do sistema (Google, Samsung...): ligado ou fora desta página. */
    public void setAutofill(final boolean on) {
        ui(new Runnable() { public void run() {
            if (mView == null || Build.VERSION.SDK_INT < 26) return;
            mView.setImportantForAutofill(on ? View.IMPORTANT_FOR_AUTOFILL_AUTO
                    : View.IMPORTANT_FOR_AUTOFILL_NO_EXCLUDE_DESCENDANTS);
        } });
    }

    // Registra cada AudioContext criado pela página, para o pauseMedia achar. Vai no começo de
    // cada página (onPageStarted); com o androidx.webkit, viraria addDocumentStartJavaScript.
    private static final String JS_TRACK_AUDIO =
            "(function(){var A=window.AudioContext||window.webkitAudioContext;if(!A||A.__neco)return;"
          + "var L=window.__necoCtx=[];function N(o){var c=new A(o);L.push(c);return c}"
          + "N.prototype=A.prototype;N.__neco=1;window.AudioContext=N;window.webkitAudioContext=N})()";

    // Pausa o que estiver tocando: vídeo, áudio e AudioContext. Nada recomeça sozinho depois.
    private static final String JS_PAUSE_MEDIA =
            "(function(){document.querySelectorAll('video,audio').forEach(function(m){"
          + "if(!m.paused)m.pause()});(window.__necoCtx||[]).forEach(function(c){"
          + "if(c.state=='running')c.suspend()})})()";

    /**
     * Página no fundo (aba escondida ou app no fundo). O onPause do WebView não para o som da
     * página: pauseMedia para vídeo, áudio e AudioContext (app no fundo; chamar antes do pause).
     */
    public void pause() {
        ui(new Runnable() { public void run() { if (mView != null) mView.onPause(); } });
    }

    public void pauseMedia() {
        ui(new Runnable() { public void run() {
            if (mView != null) mView.evaluateJavascript(JS_PAUSE_MEDIA, null);
        } });
    }

    public void resume() {
        ui(new Runnable() { public void run() { if (mView != null) mView.onResume(); } });
    }

    /**
     * Esquema de cor pedido aos sites. Troca o tema do Context do WebView vivo e avisa o
     * WebView de que a configuração mudou, para ele reler o tema.
     */
    public void setDarkMode(final boolean dark) {
        ui(new Runnable() { public void run() {
            if (mView == null) return;
            mTheme.setTheme(themeRes(dark));
            mView.dispatchConfigurationChanged(mActivity.getResources().getConfiguration());
        } });
    }

    /** Sai da tela cheia de vídeo, se esta página estiver nela. */
    public void exitFullScreen() {
        ui(new Runnable() { public void run() {
            if (sFullOwner == NecoWebView.this) hideFull(true);
        } });
    }

    /**
     * Toque longo: num link ou numa imagem, avisa o Delphi (que mostra o menu) e consome o
     * toque; em texto, deixa o WebView selecionar. Imagem dentro de link: o endereço do link
     * vem depois, por mensagem (requestFocusNodeHref).
     */
    private boolean longPress(final WebView v) {
        WebView.HitTestResult r = v.getHitTestResult();
        if (r == null) return false;
        final String extra = r.getExtra() == null ? "" : r.getExtra();
        switch (r.getType()) {
            case WebView.HitTestResult.SRC_ANCHOR_TYPE:
                event(EV_CONTEXT, extra + "\n", 0);
                return true;
            case WebView.HitTestResult.IMAGE_TYPE:
                event(EV_CONTEXT, "\n" + extra, 0);
                return true;
            case WebView.HitTestResult.SRC_IMAGE_ANCHOR_TYPE:
                Handler h = new Handler(Looper.getMainLooper()) {
                    @Override
                    public void handleMessage(Message m) {
                        String href = m.getData().getString("url");
                        event(EV_CONTEXT, (href == null ? "" : href) + "\n" + extra, 0);
                    }
                };
                v.requestFocusNodeHref(h.obtainMessage());
                return true;
            default:
                return false;
        }
    }

    /**
     * Foto da parte visível da página em JPEG (Base64), com no máximo maxWidth pixels de
     * largura. Só na thread de interface (a do Delphi) e com o WebView já medido; senão, "".
     */
    public String capture(int maxWidth) {
        if (!isUiThread() || mView == null || mView.getWidth() <= 0 || mView.getHeight() <= 0)
            return "";
        try {
            float k = Math.min(1f, (float) maxWidth / mView.getWidth());
            int w = Math.max(1, Math.round(mView.getWidth() * k));
            int h = Math.max(1, Math.round(mView.getHeight() * k));
            Bitmap b = Bitmap.createBitmap(w, h, Bitmap.Config.RGB_565);
            Canvas c = new Canvas(b);
            c.scale(k, k);
            // O draw desenha a partir do topo da página: desfaz a rolagem.
            c.translate(-mView.getScrollX(), -mView.getScrollY());
            mView.draw(c);
            ByteArrayOutputStream out = new ByteArrayOutputStream();
            b.compress(Bitmap.CompressFormat.JPEG, 75, out);
            b.recycle();
            return Base64.encodeToString(out.toByteArray(), Base64.NO_WRAP);
        } catch (Throwable t) {
            Log.e(TAG, "capture", t);
            return "";
        }
    }

    /** Baixa o endereço como arquivo ("baixar imagem"), pelo mesmo caminho dos downloads da página. */
    public void download(final String url) {
        ui(new Runnable() { public void run() {
            if (mView == null) return;
            startDownload(url, mView.getSettings().getUserAgentString(), null, null);
        } });
    }

    public void destroy() {
        mDestroyed = true;
        ui(new Runnable() { public void run() {
            if (sFullOwner == NecoWebView.this) hideFull(true);
            if (mView == null) return;
            WebView v = mView;
            mView = null;
            sViews.remove(NecoWebView.this);
            if (sAny == v) sAny = sViews.isEmpty() ? null : sViews.get(0).mView;
            ViewGroup p = (ViewGroup) v.getParent();
            if (p != null) p.removeView(v);
            v.stopLoading();
            v.destroy();
        } });
    }

    // ---- estado ----

    public String getUrl() { return mUrl; }
    public String getTitle() { return mTitle; }
    public boolean isLoading() { return mLoading; }
    public boolean canGoBack() { return mCanBack; }
    public boolean canGoForward() { return mCanForward; }

    private void updateHistory(WebView v) {
        mCanBack = v.canGoBack();
        mCanForward = v.canGoForward();
    }

    // ---- endereços que não são da web ----

    /**
     * intent:, market:, tel:, mailto:, whatsapp: e afins vão para o app que os abre. Um intent:
     * sem app instalado cai no browser_fallback_url, se a página mandou um. Devolve true se o
     * endereço não é para o WebView carregar.
     */
    private boolean handleExternal(WebView view, String url) {
        Uri u = Uri.parse(url);
        String scheme = u.getScheme() == null ? "" : u.getScheme().toLowerCase();
        if (scheme.equals("http") || scheme.equals("https") || scheme.equals("about")
                || scheme.equals("data") || scheme.equals("blob") || scheme.equals("file")
                || scheme.equals("javascript") || scheme.equals("content")) return false;
        try {
            Intent i;
            if (scheme.equals("intent")) {
                i = Intent.parseUri(url, Intent.URI_INTENT_SCHEME);
                // Nada de abrir componente interno de outro app pelo nome.
                i.addCategory(Intent.CATEGORY_BROWSABLE);
                i.setComponent(null);
                i.setSelector(null);
                try {
                    mActivity.startActivity(i);
                    event(EV_EXTERNAL, url, 0);
                } catch (ActivityNotFoundException e) {
                    String fb = i.getStringExtra("browser_fallback_url");
                    if (fb != null && (fb.startsWith("http://") || fb.startsWith("https://")))
                        view.loadUrl(fb);
                }
                return true;
            }
            i = new Intent(Intent.ACTION_VIEW, u);
            i.addCategory(Intent.CATEGORY_BROWSABLE);
            mActivity.startActivity(i);
            event(EV_EXTERNAL, url, 0);
        } catch (Throwable t) {
            Log.i(TAG, "sem app para " + scheme + ": " + t);
        }
        return true;
    }

    // ---- WebViewClient ----

    private class Client extends WebViewClient {
        @Override
        public WebResourceResponse shouldInterceptRequest(WebView view, WebResourceRequest request) {
            if (!mFilterOn || mDestroyed) return null;
            String url = request.getUrl().toString();
            if (!url.startsWith("http")) return null;
            long t0 = System.nanoTime();
            boolean block = false;
            boolean erro = false;
            try {
                block = mListener.shouldBlock(mId, url);
            } catch (Throwable t) {
                erro = true;
                Log.e(TAG, "shouldBlock", t);
            }
            long dt = System.nanoTime() - t0;
            synchronized (sStatsLock) {
                sFilterCalls++;
                if (block) sFilterBlocked++;
                if (erro) sFilterErrors++;
                sFilterNanos += dt;
                if (dt > sFilterMaxNanos) sFilterMaxNanos = dt;
            }
            if (!block) return null;
            // Cada resposta precisa do próprio stream.
            return new WebResourceResponse("text/plain", "utf-8", new ByteArrayInputStream(new byte[0]));
        }

        @Override
        public boolean shouldOverrideUrlLoading(WebView view, WebResourceRequest request) {
            return handleExternal(view, request.getUrl().toString());
        }

        @Override
        public void onPageStarted(WebView view, String url, Bitmap favicon) {
            mLoading = true;
            mUrl = url;
            view.evaluateJavascript(JS_TRACK_AUDIO, null);
            event(EV_PAGE_STARTED, url, 0);
        }

        @Override
        public void onPageFinished(WebView view, String url) {
            mLoading = false;
            mUrl = url;
            updateHistory(view);
            event(EV_PAGE_FINISHED, url, 0);
        }

        @Override
        public void doUpdateVisitedHistory(WebView view, String url, boolean isReload) {
            mUrl = url;
            updateHistory(view);
            event(EV_URL, url, 0);
        }

        @Override
        public void onReceivedError(WebView view, WebResourceRequest request, WebResourceError error) {
            if (request.isForMainFrame())
                event(EV_ERROR, String.valueOf(error.getDescription()), error.getErrorCode());
        }

        @Override
        public void onReceivedSslError(WebView view, SslErrorHandler handler, SslError error) {
            // Nunca seguir com certificado inválido. Só a página principal vira erro.
            handler.cancel();
            String u = error.getUrl();
            if (u != null && u.equals(mUrl))
                event(EV_ERROR, "certificado: " + error.getPrimaryError(), ERROR_SSL);
        }
    }

    // ---- WebChromeClient ----

    private class Chrome extends WebChromeClient {
        @Override
        public void onProgressChanged(WebView view, int newProgress) {
            event(EV_PROGRESS, "", newProgress);
        }

        @Override
        public void onReceivedTitle(WebView view, String title) {
            mTitle = title;
            event(EV_TITLE, title, 0);
        }

        @Override
        public void onReceivedIcon(WebView view, Bitmap icon) {
            if (icon == null) return;
            ByteArrayOutputStream b = new ByteArrayOutputStream();
            icon.compress(Bitmap.CompressFormat.PNG, 100, b);
            event(EV_FAVICON, Base64.encodeToString(b.toByteArray(), Base64.NO_WRAP), 0);
        }

        @Override
        public boolean onConsoleMessage(ConsoleMessage m) {
            event(EV_CONSOLE, m.message(), m.lineNumber());
            return true;
        }

        /**
         * window.open ou link com target: um WebView temporário só para descobrir o endereço,
         * que vai ao Delphi (vira aba nova). O temporário é destruído logo depois.
         */
        @Override
        public boolean onCreateWindow(WebView view, boolean isDialog, boolean isUserGesture, Message resultMsg) {
            final WebView temp = new WebView(mActivity);
            temp.setWebViewClient(new WebViewClient() {
                private boolean mDone;

                private void found(String url) {
                    if (mDone) return;
                    mDone = true;
                    if (!handleExternal(view, url)) event(EV_NEW_WINDOW, url, 0);
                    temp.post(new Runnable() { public void run() { temp.destroy(); } });
                }

                @Override
                public boolean shouldOverrideUrlLoading(WebView v, WebResourceRequest r) {
                    found(r.getUrl().toString());
                    return true;
                }

                @Override
                public void onPageStarted(WebView v, String url, Bitmap favicon) {
                    if (url != null && !url.equals("about:blank")) {
                        v.stopLoading();
                        found(url);
                    }
                }
            });
            WebView.WebViewTransport t = (WebView.WebViewTransport) resultMsg.obj;
            t.setWebView(temp);
            resultMsg.sendToTarget();
            return true;
        }

        @Override
        public void onShowCustomView(View view, CustomViewCallback callback) {
            if (sFull != null) hideFull(true);
            sFull = new FrameLayout(mActivity);
            sFull.setBackgroundColor(0xFF000000);
            sFull.addView(view, new FrameLayout.LayoutParams(
                    ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.MATCH_PARENT));
            ((ViewGroup) mActivity.getWindow().getDecorView()).addView(sFull, new FrameLayout.LayoutParams(
                    ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.MATCH_PARENT));
            sFullCallback = callback;
            sFullOwner = NecoWebView.this;
            systemBars(false);
            event(EV_FULLSCREEN, "", 1);
        }

        @Override
        public void onHideCustomView() {
            hideFull(false);
        }
    }

    /** Fecha a tela cheia. notifyPage: avisar a página (saída pedida pelo app, não por ela). */
    private static void hideFull(boolean notifyPage) {
        if (sFull == null) return;
        FrameLayout f = sFull;
        WebChromeClient.CustomViewCallback cb = sFullCallback;
        NecoWebView owner = sFullOwner;
        sFull = null;
        sFullCallback = null;
        sFullOwner = null;
        ViewGroup p = (ViewGroup) f.getParent();
        if (p != null) p.removeView(f);
        systemBars(true);
        if (notifyPage && cb != null) cb.onCustomViewHidden();
        if (owner != null) owner.event(EV_FULLSCREEN, "", 0);
    }

    @SuppressWarnings("deprecation")
    private static void systemBars(boolean show) {
        if (sActivity == null) return;
        if (Build.VERSION.SDK_INT >= 30) {
            android.view.WindowInsetsController c = sActivity.getWindow().getInsetsController();
            if (c == null) return;
            if (show) {
                c.show(WindowInsets.Type.systemBars());
            } else {
                c.setSystemBarsBehavior(android.view.WindowInsetsController.BEHAVIOR_SHOW_TRANSIENT_BARS_BY_SWIPE);
                c.hide(WindowInsets.Type.systemBars());
            }
        } else {
            View d = sActivity.getWindow().getDecorView();
            d.setSystemUiVisibility(show ? View.SYSTEM_UI_FLAG_VISIBLE
                    : View.SYSTEM_UI_FLAG_FULLSCREEN | View.SYSTEM_UI_FLAG_HIDE_NAVIGATION
                      | View.SYSTEM_UI_FLAG_IMMERSIVE_STICKY);
        }
    }

    // ---- downloads ----

    /**
     * O arquivo vai para o DownloadManager do sistema: pasta Downloads e notificação do Android
     * (quem notifica é o sistema; o app não precisa de permissão). Antes do Android 10, a pasta
     * pública pede permissão de armazenamento: lá o arquivo fica na pasta Downloads do app.
     */
    private class Downloads implements DownloadListener {
        @Override
        public void onDownloadStart(String url, String userAgent, String contentDisposition,
                                    String mimetype, long contentLength) {
            startDownload(url, userAgent, contentDisposition, mimetype);
        }
    }

    private void startDownload(String url, String userAgent, String contentDisposition, String mimetype) {
        String nome = URLUtil.guessFileName(url, contentDisposition, mimetype);
        if (!url.startsWith("http://") && !url.startsWith("https://")) {
            // blob: e data: não passam pelo DownloadManager.
            event(EV_DOWNLOAD, "-1\n" + url + "\n" + nome, 1);
            return;
        }
        try {
            DownloadManager.Request r = new DownloadManager.Request(Uri.parse(url));
            String cookies = CookieManager.getInstance().getCookie(url);
            if (cookies != null) r.addRequestHeader("Cookie", cookies);
            if (userAgent != null) r.addRequestHeader("User-Agent", userAgent);
            if (mimetype != null) r.setMimeType(mimetype);
            r.setTitle(nome);
            r.setNotificationVisibility(DownloadManager.Request.VISIBILITY_VISIBLE_NOTIFY_COMPLETED);
            if (Build.VERSION.SDK_INT >= 29)
                r.setDestinationInExternalPublicDir(Environment.DIRECTORY_DOWNLOADS, nome);
            else
                r.setDestinationInExternalFilesDir(mActivity, Environment.DIRECTORY_DOWNLOADS, nome);
            DownloadManager dm = (DownloadManager) mActivity.getSystemService(Context.DOWNLOAD_SERVICE);
            long id = dm.enqueue(r);
            event(EV_DOWNLOAD, id + "\n" + url + "\n" + nome, 0);
        } catch (Throwable t) {
            Log.e(TAG, "download", t);
            event(EV_DOWNLOAD, "-1\n" + url + "\n" + nome, 1);
        }
    }

    /**
     * Estado de um download: "status;recebidos;total;endereço local". status é o do
     * DownloadManager (1 pendente, 2 baixando, 4 pausado, 8 concluído, 16 falhou) ou 0 se o
     * download não existe mais (cancelado ou apagado).
     */
    public static String queryDownload(long id) {
        if (sActivity == null) return "0;0;0;";
        DownloadManager dm = (DownloadManager) sActivity.getSystemService(Context.DOWNLOAD_SERVICE);
        Cursor c = null;
        try {
            c = dm.query(new DownloadManager.Query().setFilterById(id));
            if (c == null || !c.moveToFirst()) return "0;0;0;";
            int st = c.getInt(c.getColumnIndexOrThrow(DownloadManager.COLUMN_STATUS));
            long got = c.getLong(c.getColumnIndexOrThrow(DownloadManager.COLUMN_BYTES_DOWNLOADED_SO_FAR));
            long tot = c.getLong(c.getColumnIndexOrThrow(DownloadManager.COLUMN_TOTAL_SIZE_BYTES));
            String local = c.getString(c.getColumnIndexOrThrow(DownloadManager.COLUMN_LOCAL_URI));
            return st + ";" + got + ";" + tot + ";" + (local == null ? "" : local);
        } catch (Throwable t) {
            Log.e(TAG, "queryDownload", t);
            return "0;0;0;";
        } finally {
            if (c != null) c.close();
        }
    }

    /**
     * Abre um arquivo baixado no app que sabe abri-lo. localUri é o endereço local que o
     * queryDownload devolveu (file:///...): outro app não pode receber file://, então o
     * arquivo vai pela URI content:// do próprio DownloadManager. False = não achou ou não
     * há app para abrir.
     */
    public static boolean openDownloaded(String localUri) {
        if (sActivity == null || localUri == null || localUri.isEmpty()) return false;
        DownloadManager dm = (DownloadManager) sActivity.getSystemService(Context.DOWNLOAD_SERVICE);
        Cursor c = null;
        try {
            c = dm.query(new DownloadManager.Query().setFilterByStatus(DownloadManager.STATUS_SUCCESSFUL));
            if (c == null) return false;
            while (c.moveToNext()) {
                String l = c.getString(c.getColumnIndexOrThrow(DownloadManager.COLUMN_LOCAL_URI));
                if (!localUri.equals(l)) continue;
                long id = c.getLong(c.getColumnIndexOrThrow(DownloadManager.COLUMN_ID));
                Uri u = dm.getUriForDownloadedFile(id);
                if (u == null) return false;
                Intent i = new Intent(Intent.ACTION_VIEW);
                i.setDataAndType(u, dm.getMimeTypeForDownloadedFile(id));
                i.addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION | Intent.FLAG_ACTIVITY_NEW_TASK);
                sActivity.startActivity(i);
                return true;
            }
            return false;
        } catch (Throwable t) {
            Log.i(TAG, "openDownloaded: " + t);
            return false;
        } finally {
            if (c != null) c.close();
        }
    }

    /** Abre a tela de downloads do sistema. */
    public static void showDownloads() {
        if (sActivity == null) return;
        try {
            Intent i = new Intent(DownloadManager.ACTION_VIEW_DOWNLOADS);
            i.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK);
            sActivity.startActivity(i);
        } catch (Throwable t) {
            Log.i(TAG, "showDownloads: " + t);
        }
    }

    public static void cancelDownload(long id) {
        if (sActivity == null) return;
        DownloadManager dm = (DownloadManager) sActivity.getSystemService(Context.DOWNLOAD_SERVICE);
        dm.remove(id);
    }
}
