"""Sons embutidos: WAV com o volume reduzido, um recurso por arquivo usado."""
import io
import os
import wave
from array import array

from .res import entrada_res

VOLUME = 0.6  # os sons do jogo são altos para um navegador


def som_wav(caminho, volume=VOLUME):
    """O WAV com o volume reduzido (mesmo formato). Devolve (bytes, ms)."""
    w = wave.open(caminho)
    canais, larg, taxa, n = w.getnchannels(), w.getsampwidth(), w.getframerate(), w.getnframes()
    dados = w.readframes(n)
    w.close()
    if larg == 2:
        a = array('h', dados)
        for k in range(len(a)):
            a[k] = int(a[k] * volume)
        dados = a.tobytes()
    elif larg == 1:
        a = array('B', dados)
        for k in range(len(a)):
            a[k] = max(0, min(255, int(128 + (a[k] - 128) * volume)))
        dados = a.tobytes()
    s = io.BytesIO()
    o = wave.open(s, 'wb')
    o.setnchannels(canais)
    o.setsampwidth(larg)
    o.setframerate(taxa)
    o.writeframes(dados)
    o.close()
    return s.getvalue(), int(n * 1000 / taxa)


class Sons:
    """Os sons usados por uma personagem. prefixo = 'NECO_AACC_' etc.; pasta = de onde os
    caminhos dos manifestos são relativos."""

    def __init__(self, prefixo, pasta):
        self.prefixo = prefixo
        self.pasta = pasta
        self.res = {}      # caminho -> nome do recurso
        self.linhas = []
        self.entradas = []

    def nome(self, caminho):
        if caminho not in self.res:
            dados, ms = som_wav(os.path.join(self.pasta, caminho))
            r = f'{self.prefixo}S{len(self.res)}'
            self.res[caminho] = r
            self.entradas.append(entrada_res(r, dados))
            self.linhas.append(f'@som|{r}|{ms}')
        return self.res[caminho]
