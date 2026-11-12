package io.github.gustavomilena40.necobrowser;

/**
 * O que o NecoWebView avisa ao Delphi. O Delphi implementa esta interface (TJavaLocal).
 *
 * shouldBlock roda numa thread de fundo do WebView, centenas de vezes por página.
 * onEvent roda na thread de interface do Android.
 */
public interface NecoWebListener {
    /** true = a requisição é bloqueada (resposta vazia). */
    boolean shouldBlock(int id, String url);

    /** kind: uma das constantes EV_ do NecoWebView. */
    void onEvent(int id, int kind, String text, int value);
}
