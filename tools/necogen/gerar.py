"""Gera a .res de uma personagem (ver o formato em necogen/__init__.py)."""
import os
import tempfile

from PIL import Image

from .res import CABECALHO, entrada_res, folha, png, recorte
from .sons import Sons

SAIDA = os.path.join('src', 'mascot')


def gerar(p):
    """p = módulo da personagem (necogen/personagens/*.py). Devolve o caminho da .res."""
    prefixo = f'NECO_{p.ID.upper()}_'
    fs = p.fontes()
    sons = Sons(prefixo, p.pasta_sons())
    indice = ['@versao|2',
              f'@personagem|{p.ID}|{p.NOME}|pixel={int(p.PIXEL)}',
              '# nome|res|celulas|largura|altura|ancoraX|chaoY|colunas|repete|passos|ms|voltaPara|fundo|sons']
    entradas = [CABECALHO]
    previa = []
    for nome, d in p.ANIMS.items():
        tipo = d[0]
        op = d[2] if tipo == 'seq' else {}
        if tipo == 'zip':
            r = fs['zip'].anim(*d[1:], sons=sons)
        else:
            r = fs[tipo].anim(d[1], op, sons)
        ims, passos, ms, volta, repete, txt, (ax, ay) = r
        if not ims:
            print(f'{nome}: sem imagem, ficou de fora')
            continue
        l, t, rr, b = recorte(ims)
        if 'teto' in op:
            t = max(t, ay - op['teto'])
        cels = [im.crop((l, t, rr, b)) for im in ims]
        fo, cols = folha(cels)
        res = prefixo + nome.upper()
        entradas.append(entrada_res(res, png(fo)))
        indice.append('|'.join(str(x) for x in (
            nome, res, len(cels), rr - l, b - t, ax - l, ay - t, cols, int(repete),
            ','.join(map(str, passos)), ','.join(map(str, ms)), volta, op.get('fundo', 0), txt)))
        previa.append((nome, fo))
        print(f'{nome:9s} {len(cels):3d} células {len(passos):3d} passos {sum(ms):6d} ms  '
              f'{rr - l}x{b - t}  pés em ({ax - l},{ay - t})  sons: {txt.count(":") // 2}')
    indice += sons.linhas
    entradas.insert(1, entrada_res(prefixo + 'INDEX', ('\r\n'.join(indice) + '\r\n').encode('utf-8')))
    entradas += sons.entradas
    os.makedirs(SAIDA, exist_ok=True)
    destino = os.path.join(SAIDA, f'Neco{p.ID.upper()}.res')
    with open(destino, 'wb') as f:
        f.write(b''.join(entradas))
    print('gravado', destino, os.path.getsize(destino), 'bytes;', len(sons.res), 'sons')

    if hasattr(p, 'icone'):
        print('gravado', p.icone(fs))

    # Prévia para conferência, fora do projeto.
    larg = min(4096, max(f.width for _, f in previa))
    alt = sum(f.height + 6 for _, f in previa)
    im = Image.new('RGBA', (larg, alt), (30, 31, 34, 255))
    y = 0
    for _, f in previa:
        im.paste(f, (0, y), f)
        y += f.height + 6
    pv = os.path.join(os.environ.get('TEMP', tempfile.gettempdir()), 'NecoBuild', f'neco-previa-{p.ID}.png')
    os.makedirs(os.path.dirname(pv), exist_ok=True)
    im.save(pv)
    print('prévia', pv)
    return destino
