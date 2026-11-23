"""Gera os sprites (e os sons) da Neco-Arc para o NecoBrowser.

    python -I tools/neco_sprites.py            (rodar da raiz do projeto)

Lê   Sprites/Neco Arc Sprites.zip      animações antigas (as primeiras, escolhidas à mão)
     Sprites/mbaacc/animacoes.json     as sequências do jogo, quadro a quadro, com sons
                                       (ver Sprites/mbaacc/LEIA-ME-ANIMACOES.md)
     Os dois ficam fora do Git: são do usuário.
Gera src/ui/NecoSprites.res            RCDATA: NECO_INDEX (texto), uma folha PNG por
                                       animação e um WAV por som usado
     data/neco.ico                     ícone do exe (rosto da nek00)
     %TEMP%/NecoBuild/neco-previa.png  todas as animações, para conferir

Para trocar ou acrescentar animações, mexa só na tabela ANIMS. O Pascal só conhece os
nomes da tabela (idle, sink, ouch...).

Folha: as imagens distintas da animação (células), todas do mesmo tamanho (o recorte que
cobre todas), em grade, com 2 px transparentes entre elas para o filtro bilinear não
vazar de uma para a outra. A ordem de exibição vem à parte, no índice: a mesma célula
pode aparecer várias vezes, cada passo com o seu tempo (é assim no jogo).

Índice (uma linha por animação; '#' é comentário):
  nome|res|células|larg|alt|ancoraX|chaoY|colunas|repete|passos|ms|voltaPara|sons
    passos     células na ordem de exibição, separadas por vírgula (-1 = passo sem imagem)
    ms         duração de cada passo
    voltaPara  com repete=1: passo para onde o laço volta
    sons       passo:tipo:RES1/RES2;...  tipo V (voz: sorteia uma) ou E (efeito)
  @som|RES|ms                           um som embutido e a sua duração
"""
import io
import json
import os
import random
import struct
import sys
import tempfile
import wave
import zipfile
from array import array

from PIL import Image

ZIP = os.path.join('Sprites', 'Neco Arc Sprites.zip')
MBAACC = os.path.join('Sprites', 'mbaacc')
RES = os.path.join('src', 'ui', 'NecoSprites.res')
ICO = os.path.join('data', 'neco.ico')
ANCORA_X = 129   # centro do corpo no quadro 256x256
CHAO = 222       # linha dos pés no quadro 256x256
VAO = 2
LARGURA_MAX = 4096  # folha mais larga que isso quebra em linhas (limite de textura)
VOLUME = 0.6        # os sons do jogo são altos para um navegador

# Do zip: nome: ('zip', prefixo, quadros na ordem de exibição, ms por quadro, repete)
# Do jogo: nome: ('seq', número da sequência, opções)
#   opções: vezes=N  quantas passadas do laço antes de terminar (padrão 1)
#           repete   laço infinito (o padrão é terminar)
#           mudo     sem os sons da sequência
#           saida=N  depois das passadas do laço, segue no quadro N (em vez de terminar)
#           inicio=N começa no quadro N (sequência com ramos: o golpe que erra e o que acerta)
ANIMS = {
    'idle':   ('zip', 'nek00', [0, 1, 2, 3, 4, 3, 2, 1], 150, True),    # parada, respirando
    'hop':    ('zip', 'nek14', [6, 7, 8, 9, 10, 11, 12, 13], 90, True),  # carregando página
    'sink':   ('zip', 'nek51', [0, 1, 2, 3, 4, 5, 6], 70, False),       # afunda no chão
    'emerge': ('zip', 'nek51', [7, 8, 9, 10, 11, 12, 13], 80, False),   # brota do chão
    'slide':  ('zip', 'nek69', [2, 3, 4, 5, 6, 7, 8, 9, 10], 60, True),  # atravessa deslizando
    'dash':   ('zip', 'nek14', [2, 3], 50, True),                        # atravessa num borrão
    'shadow': ('zip', 'nek67', list(range(21)), 60, True),               # gato-sombra (raro)
    'flip':   ('zip', 'nek16', list(range(17)), 70, False),              # pula e dá cambalhota
    'dance':  ('zip', 'ner92', list(range(53)), 80, False),              # dancinha
    'turn':   ('zip', 'nek45', list(range(11)), 90, False),              # vira e faz pose
    'lazy':   ('zip', 'nek68', list(range(10)), 130, True),              # deitada (ociosa)
    'cheer':  ('zip', 'nek81', [0, 1, 2, 3, 4, 3, 2, 3, 4], 100, False),  # comemora
    'taunt':  ('zip', 'nek80', [0, 1, 2, 1, 2, 1, 0], 120, False),       # ri (clique nela)
    # Página de erro (Neco.UI.Main, sobre a área da página)
    'stretcher': ('zip', 'nek88', [0, 1, 2, 1], 420, True),             # na maca: sem internet
    'tumble': ('zip', 'nek24', list(range(19)), 85, True),               # tombo: site não encontrado

    # Do jogo (MBAACC), com os sons
    'walk':     ('seq', 10, {'repete': True}),     # anda (de frente para onde vai)
    'run':      ('seq', 63, {'repete': True}),     # corre
    'ouch':     ('seq', 23, {}),                   # tapa na cabeça
    'ouch2':    ('seq', 24, {}),                   # soco na barriga
    'guard':    ('seq', 17, {'vezes': 8, 'saida': 2}),         # se defende
    'point':    ('seq', 783, {'vezes': 2}),        # aponta: "é você!"
    'punch':    ('seq', 191, {}),                  # soco de gato
    'kick':     ('seq', 3, {}),                    # chute de perna esticada
    'shubaba':  ('seq', 704, {'vezes': 3}),        # socos rápidos
    'held':     ('seq', 709, {'repete': True}),    # esmagada (pendurada no mouse)
    'blown':    ('seq', 421, {}),                  # sai rodopiando e cai
    'getup':    ('seq', 21, {}),                   # levanta do chão
    'victory':  ('seq', 52, {'vezes': 2}),         # vitória, braços abertos
    'dance2':   ('seq', 419, {}),                  # dança do jogo
    'beam':     ('seq', 90, {}),                   # raio dos olhos
    'fire':     ('seq', 112, {}),                  # cospe fogo
    'crab':     ('seq', 712, {'vezes': 8}),        # come caranguejo
    'phone':    ('seq', 410, {'vezes': 3}),        # fala no telefone
    'loaf':     ('seq', 706, {'vezes': 3}),        # bolinha de gato se debatendo
    'loaf2':    ('seq', 775, {}),                  # bolinha de gato (mais longa)
    'sway':     ('seq', 707, {'vezes': 3}),        # balança de braços abertos
    'pose':     ('seq', 708, {'vezes': 2}),        # pose de luta
    'flop':     ('seq', 190, {}),                  # barrigada
    'popup':    ('seq', 122, {}),                  # brota do chão (gato voador)
    'entrance': ('seq', 50, {}),                   # entrada da luta
    'grab':     ('seq', 100, {'inicio': 4}),       # agarra, gira e arremessa
    'throw':    ('seq', 45, {}),                   # arremesso no ar
    'jump':     ('seq', 36, {}),                   # pulo
    'kiai':     ('seq', 771, {}),                  # grito
    'charge':   ('seq', 265, {'vezes': 3}),        # junta energia
    'salute':   ('seq', 157, {}),                  # "sir, yes, sir!"
    'hooray':   ('seq', 715, {'vezes': 3}),        # festeja e cai
    'nap':      ('seq', 13, {'repete': True}),     # dorme agachada (rabo mexendo)
    'lookback': ('seq', 770, {}),                  # olha para trás
}


def quadros_zip(z, prefixo, idx):
    """idx = posição na lista ordenada dos arquivos da animação (a numeração no zip tem buracos)."""
    nomes = sorted(n for n in z.namelist()
                   if n.startswith(f'neco/{prefixo}_') and n.count('/') == 1 and n.endswith('.png'))
    return [Image.open(io.BytesIO(z.read(nomes[i]))).convert('RGBA') for i in idx]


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


def recorte(ims):
    l = t = 10 ** 6
    r = b = -1
    for im in ims:
        bb = im.getbbox()
        if bb:
            l, t, r, b = min(l, bb[0]), min(t, bb[1]), max(r, bb[2]), max(b, bb[3])
    if r < 0:
        return 0, 0, 1, 1
    return l, t, r, b


def png(im):
    s = io.BytesIO()
    im.save(s, 'PNG', optimize=True)
    return s.getvalue()


def entrada_res(nome, dados, tipo=10):
    """Uma entrada de .res (formato Win32). tipo 10 = RT_RCDATA; nome em texto."""
    def ident(v):
        if isinstance(v, int):
            return struct.pack('<HH', 0xFFFF, v)
        return (v.upper() + '\0').encode('utf-16-le')
    cab = ident(tipo) + ident(nome)
    if len(cab) % 4:
        cab += b'\0' * (4 - len(cab) % 4)
    cab += struct.pack('<IHHII', 0, 0x0030, 0x0416, 0, 0)  # versão, flags, pt-BR, versão, caract.
    cab = struct.pack('<II', len(dados), 8 + len(cab)) + cab
    corpo = dados + b'\0' * ((4 - len(dados) % 4) % 4)
    return cab + corpo


def som_wav(caminho):
    """O WAV com o volume reduzido (mesmo formato). Devolve (bytes, ms)."""
    w = wave.open(caminho)
    canais, larg, taxa, n = w.getnchannels(), w.getsampwidth(), w.getframerate(), w.getnframes()
    dados = w.readframes(n)
    w.close()
    if larg == 2:
        a = array('h', dados)
        for k in range(len(a)):
            a[k] = int(a[k] * VOLUME)
        dados = a.tobytes()
    elif larg == 1:
        a = array('B', dados)
        for k in range(len(a)):
            a[k] = max(0, min(255, int(128 + (a[k] - 128) * VOLUME)))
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
    def __init__(self):
        self.res = {}      # caminho -> nome do recurso
        self.linhas = []
        self.entradas = []

    def nome(self, caminho):
        if caminho not in self.res:
            dados, ms = som_wav(os.path.join(MBAACC, caminho))
            r = f'NECO_S{len(self.res)}'
            self.res[caminho] = r
            self.entradas.append(entrada_res(r, dados))
            self.linhas.append(f'@som|{r}|{ms}')
        return self.res[caminho]


def folha(cels):
    """Células (já recortadas, mesmo tamanho) numa grade. Devolve (imagem, colunas)."""
    w, h = cels[0].size
    cols = max(1, min(len(cels), LARGURA_MAX // (w + VAO)))
    linhas = (len(cels) + cols - 1) // cols
    f = Image.new('RGBA', (cols * (w + VAO) - VAO, linhas * (h + VAO) - VAO), (0, 0, 0, 0))
    for k, c in enumerate(cels):
        f.paste(c, ((k % cols) * (w + VAO), (k // cols) * (h + VAO)))
    return f, cols


def anim_zip(z, prefixo, idx, ms, repete):
    ims = quadros_zip(z, prefixo, idx)
    passos = list(range(len(ims)))
    return ims, passos, [ms] * len(ims), (0 if repete else -1), repete, ''


def anim_seq(seqs, sons, n, op):
    seq = seqs[n]
    repete = op.get('repete', False)
    passos_q, volta = linear(seq, op.get('vezes', 1), repete, op.get('inicio', 0), op.get('saida'))
    q = seq['quadros']
    cache, ims, passos, ms, txt = {}, [], [], [], []
    for p, i in enumerate(passos_q):
        f = q[i]
        ms.append(max(17, int(f.get('ms') or 17)))
        caminho = f.get('png')
        if not caminho or not os.path.exists(os.path.join(MBAACC, caminho)):
            passos.append(-1)
        else:
            dx, dy = (f.get('deslocamento') or [0, 4])
            chave = (caminho, dx, dy)
            if chave not in cache:
                im = Image.open(os.path.join(MBAACC, caminho)).convert('RGBA')
                if (dx, dy) != (0, 4):
                    im2 = Image.new('RGBA', im.size, (0, 0, 0, 0))
                    im2.paste(im, (dx, dy - 4))
                    im = im2
                cache[chave] = len(ims)
                ims.append(im)
            passos.append(cache[chave])
        if not op.get('mudo'):
            vozes = [sons.nome(s['wav']) for s in f.get('sons') or [] if s.get('tipo') == 'voz' and s.get('wav')]
            efeitos = [sons.nome(s['wav']) for s in f.get('sons') or [] if s.get('tipo') != 'voz' and s.get('wav')]
            if vozes:
                txt.append(f'{p}:V:' + '/'.join(dict.fromkeys(vozes)))
            for e in dict.fromkeys(efeitos):
                txt.append(f'{p}:E:{e}')
    return ims, passos, ms, volta, repete, ';'.join(txt)


def main():
    z = zipfile.ZipFile(ZIP)
    with open(os.path.join(MBAACC, 'animacoes.json'), encoding='utf-8') as f:
        seqs = {s['seq']: s for s in json.load(f)['sequencias']}
    sons = Sons()
    indice = ['# nome|res|celulas|largura|altura|ancoraX|chaoY|colunas|repete|passos|ms|voltaPara|sons']
    entradas = [b'\0\0\0\0\x20\0\0\0\xff\xff\0\0\xff\xff\0\0' + b'\0' * 16]
    previa = []
    for nome, d in ANIMS.items():
        if d[0] == 'zip':
            ims, passos, ms, volta, repete, txt = anim_zip(z, *d[1:])
        else:
            ims, passos, ms, volta, repete, txt = anim_seq(seqs, sons, d[1], d[2])
        if not ims:
            print(f'{nome}: sem imagem, ficou de fora')
            continue
        l, t, r, b = recorte(ims)
        cels = [im.crop((l, t, r, b)) for im in ims]
        fo, cols = folha(cels)
        res = 'NECO_' + nome.upper()
        entradas.append(entrada_res(res, png(fo)))
        indice.append('|'.join(str(x) for x in (
            nome, res, len(cels), r - l, b - t, ANCORA_X - l, CHAO - t, cols, int(repete),
            ','.join(map(str, passos)), ','.join(map(str, ms)), volta, txt)))
        previa.append((nome, fo))
        print(f'{nome:9s} {len(cels):3d} células {len(passos):3d} passos {sum(ms):6d} ms  '
              f'{r - l}x{b - t}  pés em ({ANCORA_X - l},{CHAO - t})  sons: {txt.count(":") // 2}')
    indice += sons.linhas
    entradas.insert(1, entrada_res('NECO_INDEX', ('\r\n'.join(indice) + '\r\n').encode('utf-8')))
    entradas += sons.entradas
    with open(RES, 'wb') as f:
        f.write(b''.join(entradas))
    print('gravado', RES, os.path.getsize(RES), 'bytes;', len(sons.res), 'sons')

    # Ícone: o rosto da nek00 num quadrado, ampliado sem suavizar.
    rosto = quadros_zip(z, 'nek00', [0])[0].crop((112, 175, 146, 209))
    grande = rosto.resize((256, 256), Image.NEAREST)
    grande.save(ICO, sizes=[(16, 16), (24, 24), (32, 32), (48, 48), (64, 64), (128, 128), (256, 256)])
    print('gravado', ICO)

    # Prévia para conferência, fora do projeto.
    larg = min(4096, max(f.width for _, f in previa))
    alt = sum(f.height + 6 for _, f in previa)
    p = Image.new('RGBA', (larg, alt), (30, 31, 34, 255))
    y = 0
    for _, f in previa:
        p.paste(f, (0, y), f)
        y += f.height + 6
    destino = os.path.join(os.environ.get('TEMP', tempfile.gettempdir()), 'NecoBuild', 'neco-previa.png')
    os.makedirs(os.path.dirname(destino), exist_ok=True)
    p.save(destino)
    print('prévia', destino)


if __name__ == '__main__':
    os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
    random.seed(1)
    sys.exit(main())
