package io.github.gustavomilena40.necobrowser;

/**
 * O que o NecoWebView avisa ao Delphi. O Delphi implementa esta interface (TJavaLocal).
 *
 * shouldBlock roda numa thread de fundo do WebView, centenas de vezes por página.
 * onEvent e onKey rodam na thread de interface do Android (a mesma do Delphi).
 */
public interface NecoWebListener {
    /** true = a requisição é bloqueada (resposta vazia). */
    boolean shouldBlock(int id, String url);

    /** kind: uma das constantes EV_ do NecoWebView. */
    void onEvent(int id, int kind, String text, int value);

    /**
     * Tecla de teclado físico com Ctrl ou Alt, F1 a F12 ou Esc, com a página em foco.
     * keyCode e meta são os do KeyEvent do Android. true = o Delphi tratou (a página não recebe).
     */
    boolean onKey(int id, int keyCode, int meta);
}
