package io.github.gustavomilena40.necobrowser;

import android.annotation.SuppressLint;
import android.app.Activity;
import android.content.pm.PackageInfo;
import android.graphics.Bitmap;
import android.graphics.Color;
import android.os.Build;
import android.os.Looper;
import android.util.Log;
import android.view.View;
import android.view.ViewGroup;
import android.webkit.ConsoleMessage;
import android.webkit.WebChromeClient;
import android.webkit.WebResourceError;
import android.webkit.WebResourceRequest;
import android.webkit.WebResourceResponse;
import android.webkit.WebSettings;
import android.webkit.WebView;
import android.webkit.WebViewClient;
import android.widget.FrameLayout;

import java.io.ByteArrayInputStream;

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

    private static final String TAG = "NecoWeb";
    private static FrameLayout sLayer;
    private static Activity sActivity;
    // Qualquer WebView vivo: pauseTimers e resumeTimers valem para todos.
    private static WebView sAny;

    // Medição do bloqueador (todas as abas): chamadas ao Delphi e tempo gasto nelas.
    private static final Object sStatsLock = new Object();
    private static long sFilterCalls, sFilterBlocked, sFilterNanos, sFilterMaxNanos, sFilterErrors;

    // Teclado virtual: o FMX não encolhe a janela, então cada WebView encolhe sozinho até o
    // topo do teclado (senão o teclado cobre o campo onde se digita).
    private static final java.util.ArrayList<NecoWebView> sViews = new java.util.ArrayList<NecoWebView>();
    private static int sKeyboard = -1;

    private final Activity mActivity;
    private final int mId;
    private final NecoWebListener mListener;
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

    /** Para os timers de JavaScript de todos os WebViews (app no fundo). */
    public static void pauseAll() {
        uiStatic(new Runnable() { public void run() { if (sAny != null) sAny.pauseTimers(); } });
    }

    public static void resumeAll() {
        uiStatic(new Runnable() { public void run() { if (sAny != null) sAny.resumeTimers(); } });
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

    // ---- criação ----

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
                public android.view.WindowInsets onApplyWindowInsets(View v, android.view.WindowInsets in) {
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

    /** Quanto da camada o teclado cobre, em px (0 = teclado fechado). */
    private static int keyboardCover() {
        if (sLayer == null || sLayer.getHeight() == 0) return 0;
        int[] loc = new int[2];
        sLayer.getLocationOnScreen(loc);
        int layerBottom = loc[1] + sLayer.getHeight();
        int imeTop;
        if (Build.VERSION.SDK_INT >= 30) {
            android.view.WindowInsets in = sLayer.getRootWindowInsets();
            if (in == null) return 0;
            int ime = in.getInsets(android.view.WindowInsets.Type.ime()).bottom;
            if (ime == 0) return 0;
            // O inset é contado a partir do pé da tela.
            imeTop = sLayer.getRootView().getHeight() - ime;
            int[] root = new int[2];
            sLayer.getRootView().getLocationOnScreen(root);
            imeTop += root[1];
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
        log("teclado cobre " + k + " px da camada");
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

    // Android 13+: o WebView só escurece a página (e só manda prefers-color-scheme: dark) se o
    // tema do Context dele for escuro. O tema do FMX é claro: o WebView nasce com um tema
    // escuro ou claro conforme isto, sem mexer no tema do app.
    private static volatile boolean sDarkTheme;

    public static void setDarkTheme(boolean dark) { sDarkTheme = dark; }

    @SuppressLint("SetJavaScriptEnabled")
    private void create() {
        android.content.Context ctx = new android.view.ContextThemeWrapper(mActivity, sDarkTheme
                ? android.R.style.Theme_DeviceDefault : android.R.style.Theme_DeviceDefault_Light);
        WebView v = new WebView(ctx);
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
        v.setBackgroundColor(Color.WHITE);
        v.setWebViewClient(new Client());
        v.setWebChromeClient(new Chrome());
        v.setVisibility(View.GONE);
        layer(mActivity).addView(v, new FrameLayout.LayoutParams(1, 1));
        mView = v;
        sAny = v;
        sViews.add(this);
        event(EV_READY, "", 0);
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

    public void setFilterOn(boolean on) { mFilterOn = on; }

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
     * Modo escuro da página. Android 13+: escurecimento automático (só vale com o tema do app
     * escuro). Android 10 a 12: force dark (obsoleto a partir do 13, por isso só lá).
     */
    public void setDarkMode(final boolean dark) {
        ui(new Runnable() {
            @SuppressWarnings("deprecation")
            public void run() {
                if (mView == null) return;
                WebSettings s = mView.getSettings();
                String how;
                if (Build.VERSION.SDK_INT >= 33) {
                    s.setAlgorithmicDarkeningAllowed(dark);
                    how = "algorithmicDarkening=" + s.isAlgorithmicDarkeningAllowed();
                } else if (Build.VERSION.SDK_INT >= 29) {
                    s.setForceDark(dark ? WebSettings.FORCE_DARK_ON : WebSettings.FORCE_DARK_OFF);
                    how = "forceDark=" + s.getForceDark();
                } else {
                    how = "sem suporte";
                }
                log("setDarkMode " + dark + ": " + how);
            }
        });
    }

    public void destroy() {
        mDestroyed = true;
        ui(new Runnable() { public void run() {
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
        public boolean onConsoleMessage(ConsoleMessage m) {
            event(EV_CONSOLE, m.message(), m.lineNumber());
            return true;
        }
    }
}
