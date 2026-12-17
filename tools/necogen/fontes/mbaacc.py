"""Fonte: as sequências do MBAACC (animacoes.json, animacoes_nechaos.json...), gravadas pelo
Sprites/mbaacc/tools/ha6_anim.py (ver Sprites/mbaacc/LEIA-ME-ANIMACOES.md).

Serve para qualquer personagem do MBAACC: o quadro é 256x256 com os pés em `ancora`
(129, 222 na Neco-Arc e na Chaos) e os efeitos comuns vêm do effect.cg, centrados em (128, 128).

Opções de cada animação (terceiro item da tabela ANIMS da personagem):
  vezes=N  quantas passadas do laço antes de terminar (padrão 1)
  repete   laço infinito (o padrão é terminar)
  mudo     sem os sons da sequência
  saida=N  depois das passadas do laço, segue no quadro N (em vez de terminar)
  inicio=N começa no quadro N (sequência com ramos: o golpe que erra e o que acerta)
  efeito=(dx, dy) desenha junto os efeitos que o jogo cria (o fogo, o raio), na posição do
           jogo mais (dx, dy) px; (0, 0) = exatamente como no jogo
  quadros=[i, ...] toca só esses quadros, nessa ordem (ignora os saltos do jogo)
  ms=N     cada quadro dura N ms (no lugar do tempo do jogo)
  efeito_sempre  com efeito: o quadro cria o efeito toda vez que aparece (laço)
  efeito_pula={seq: N} com efeito: pula os N primeiros quadros daquele efeito
  teto=N   corta o que passar de N px acima dos pés (efeito alto que a faixa cortaria de
           qualquer jeito: a folha fica menor)
  efeito_json=(arquivo, N) no lugar dos efeitos do jogo, desenha os quadros do json
           (<pasta>/<arquivo>) a partir do quadro N do corpo; as imagens têm x/y 0..255
           alinhados ao quadro 256x256 da personagem e podem passar dele
  fundo=1/2/3 animação grande demais para a faixa (vai para o índice; ver necogen/__init__.py)
  brilho=True|'tudo' contorno branco nos poderes (efeitos e bichos), para destacar sprite escuro
           do fundo escuro do navegador; True deixa o corpo (perto dos pés) sem contorno,
           'tudo' contorna o desenho inteiro (bicho invocado)
"""
import json
import os

from PIL import Image, ImageFilter

from ..res import aditivo

# Efeitos: o desenho passa do quadro de 256 px, então as animações com efeito são montadas
# numa tela maior, com a mesma folga em volta.
FOLGA = 256

# Brilho: o corpo da personagem fica numa caixa em volta dos pés (px do quadro), sem contorno.
CORPO = (22, 52, 6)   # meia largura, altura acima dos pés, abaixo dos pés
BRILHO_RAIO = 1       # px de contorno
BRILHO_ALFA = 0.5     # opacidade do contorno


def brilho(im, ax, ay, tudo):
    """Contorno branco suave em volta do que é desenhado (menos o corpo, perto dos pés)."""
    a = im.getchannel('A')
    if not tudo:
        a = a.copy()
        a.paste(0, (ax - CORPO[0], ay - CORPO[1], ax + CORPO[0], ay + CORPO[2]))
    a = a.point(lambda v: 255 if v > 40 else 0)
    if not a.getbbox():
        return im
    g = a.filter(ImageFilter.MaxFilter(2 * BRILHO_RAIO + 1)).filter(ImageFilter.GaussianBlur(1))
    g = g.point(lambda v: int(v * BRILHO_ALFA))
    out = Image.new('RGBA', im.size, (255, 255, 255, 0))
    out.putalpha(g)
    out.alpha_composite(im)
    return out


def linear(seq, vezes, repete, inicio=0, saida=None):
    """Percorre a sequência como o jogo (LEIA-ME, "Regras de reprodução").

    Devolve (passos, volta): passos = índices de quadro na ordem de exibição; volta = passo
    para onde o laço volta (repete) ou -1. Pulos (ao_tocar_chao) pousam depois de duas
    voltas no ar; laço comum dá `vezes` passadas e termina (ou fica em laço, com repete).

    saltar_para negativo é relativo ao quadro (-7 = sete quadros antes): é assim que os
    laços do jogo fecham (ex.: seq 419, laço 10..17). Ausente = quadro 0."""
    q = seq['quadros']
    passos, primeiro, cont = [], {}, {}
    volta = -1
    i = inicio
    while 0 <= i < len(q) and len(passos) < 600:
        f = q[i]
        if f.get('ticks') is None:
            break
        primeiro.setdefault(i, len(passos))
        passos.append(i)
        dep = f.get('depois')
        if dep == 'proximo':
            i += 1
        elif dep == 'saltar':
            t = f.get('saltar_para')
            t = 0 if t is None else (i + t if t < 0 else t)
            rep = f.get('repeticoes')
            if rep:
                c = cont.get(('r', i), 0)
                if c < rep:
                    cont[('r', i)] = c + 1
                    i = t
                else:
                    cont[('r', i)] = 0
                    i += 1
                continue
            # No ar: o laço do pulo é o do próprio quadro com ao_tocar_chao; pousa uma vez só.
            pouso = f.get('ao_tocar_chao')
            if pouso is not None and ('pousou', i) not in cont:
                c = cont.get(('p', i), 0)
                if c < 2:
                    cont[('p', i)] = c + 1
                    i = t
                else:
                    cont[('pousou', i)] = True
                    i = pouso
                continue
            c = cont.get(('l', i), 0)
            if c < vezes - 1:
                cont[('l', i)] = c + 1
                i = t
                continue
            if repete:
                volta = primeiro.get(t, 0)
            elif saida is not None and ('saiu', i) not in cont:
                cont[('saiu', i)] = True
                i = saida
                continue
            break
        else:
            break
    return passos, volta


class FonteMBAACC:
    def __init__(self, pasta, arquivo_json, ancora):
        self.pasta = pasta
        self.ancora = ancora
        # Origem de cada arquivo de imagem do jogo no quadro de 256 px: os da personagem nos
        # pés, os do effect.cg comum no meio.
        self.origem = {0: ancora, 1: (128, 128)}
        self.cache = {}
        with open(os.path.join(pasta, arquivo_json), encoding='utf-8') as f:
            self.seqs = {s['seq']: s for s in json.load(f)['sequencias']}

    def imagem(self, f):
        """A imagem do quadro, ou None."""
        caminho = f.get('png')
        if not caminho or not os.path.exists(os.path.join(self.pasta, caminho)):
            return None
        chave = (caminho, tuple(f.get('mistura') or ()))
        if chave not in self.cache:
            im = Image.open(os.path.join(self.pasta, caminho)).convert('RGBA')
            if (f.get('mistura') or [0])[0] == 2:
                im = aditivo(im)
            self.cache[chave] = im
        return self.cache[chave]

    def anim(self, n, op, sons):
        """Devolve (imagens, passos, ms, volta, repete, sons, (ancoraX, chaoY))."""
        ancx, chao = self.ancora
        seqs = self.seqs
        seq = seqs[n]
        repete = op.get('repete', False)
        if 'quadros' in op:
            passos_q, volta = list(op['quadros']), (0 if repete else -1)
        else:
            passos_q, volta = linear(seq, op.get('vezes', 1), repete, op.get('inicio', 0), op.get('saida'))
        q = seq['quadros']

        # Linha do tempo do corpo: (início em ms, duração, quadro)
        corpo, t = [], 0
        for i in passos_q:
            d = op.get('ms') or max(17, int(q[i].get('ms') or 17))
            corpo.append((t, d, i))
            t += d
        total = t

        # Efeitos criados pelo corpo (só na primeira vez que o quadro aparece)
        efeitos = []
        if 'efeito' in op:
            ajx, ajy = op['efeito']
            vistos = set()
            for t0, d, i in corpo:
                for e in q[i].get('efeitos') or []:
                    if (i in vistos and not op.get('efeito_sempre')) or e['seq'] not in seqs:
                        continue
                    es = seqs[e['seq']]
                    eq = es['quadros']
                    ex, ey = (e['params'] + [0, 0])[:2]
                    tt = t0
                    pula = op.get('efeito_pula', {}).get(e['seq'], 0)
                    for k in linear(es, 1, False)[0]:
                        if k < pula:
                            continue
                        ed = max(17, int(eq[k].get('ms') or 17))
                        if tt >= total:
                            break
                        efeitos.append((tt, min(ed, total - tt), eq[k], ex + ajx, ey + ajy))
                        tt += ed
                vistos.add(i)
        largura = 256
        if 'efeito_json' in op:
            arq, quadro_corpo = op['efeito_json']
            with open(os.path.join(self.pasta, arq), encoding='utf-8') as fj:
                ej = json.load(fj)
            largura = max(largura, ej['tamanho'][0])
            tt = next(c[0] for c in corpo if c[2] == quadro_corpo)
            for fq in ej['quadros']:
                if tt >= total:
                    break
                ed = max(17, int(fq.get('ms') or 17))
                efeitos.append((tt, min(ed, total - tt), dict(fq, alinhado=True), 0, 0))
                tt += ed
        folga = FOLGA if efeitos else 0

        # Cortes: onde muda o quadro do corpo ou o do efeito
        cortes = sorted({c[0] for c in corpo} | {e[0] for e in efeitos} |
                        {e[0] + e[1] for e in efeitos if e[0] + e[1] < total})
        cache, ims, passos, ms, txt = {}, [], [], [], []
        ci = 0
        for k, c0 in enumerate(cortes):
            c1 = cortes[k + 1] if k + 1 < len(cortes) else total
            while ci + 1 < len(corpo) and corpo[ci + 1][0] <= c0:
                ci += 1
            t0, d, i = corpo[ci]
            f = q[i]
            ef = next((e for e in efeitos if e[0] <= c0 < e[0] + e[1]), None)
            dx, dy = (f.get('deslocamento') or [0, 4])
            chave = (f.get('png'), dx, dy, ef and ef[2].get('png'), ef and tuple(ef[2].get('deslocamento') or ()))
            if chave not in cache:
                base = self.imagem(f)
                efim = ef and self.imagem(ef[2])
                if base is None and efim is None:
                    cache[chave] = -1
                else:
                    tela = Image.new('RGBA', (largura + 2 * folga, 256 + 2 * folga), (0, 0, 0, 0))
                    if base is not None:
                        tela.alpha_composite(base, (folga + dx, folga + dy - 4))
                    if efim is not None and ef[2].get('alinhado'):
                        tela.alpha_composite(efim, (folga, folga))
                    elif efim is not None:
                        ox, oy = self.origem.get(ef[2].get('camada', 0), self.origem[0])
                        edx, edy = (ef[2].get('deslocamento') or [0, 4])
                        tela.alpha_composite(efim, (folga + ancx - ox + ef[3] + edx,
                                                    folga + chao - oy + ef[4] + edy - 4))
                    cache[chave] = len(ims)
                    ims.append(tela)
            passos.append(cache[chave])
            ms.append(c1 - c0)
            p = len(passos) - 1
            novos = []
            if c0 == t0:
                novos.append(f)
            if ef is not None and ef[0] == c0:
                novos.append(ef[2])
            if not op.get('mudo'):
                for g in novos:
                    vozes = [sons.nome(x['wav']) for x in g.get('sons') or []
                             if x.get('tipo') == 'voz' and x.get('wav')]
                    efs = [sons.nome(x['wav']) for x in g.get('sons') or []
                           if x.get('tipo') != 'voz' and x.get('wav')]
                    if vozes:
                        txt.append(f'{p}:V:' + '/'.join(dict.fromkeys(vozes)))
                    for e in dict.fromkeys(efs):
                        txt.append(f'{p}:E:{e}')
        if volta >= 0:
            # O laço volta para o passo do corpo: acha o trecho que começa nele.
            volta = next(k for k, c0 in enumerate(cortes) if c0 == corpo[volta][0])
        if op.get('brilho'):
            ims = [brilho(im, ancx + folga, chao + folga, op['brilho'] == 'tudo') for im in ims]
        return ims, passos, ms, volta, repete, ';'.join(txt), (ancx + folga, chao + folga)
