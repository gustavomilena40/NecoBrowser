"""Monta o laser dos olhos da Neco a partir do laser REAL do jogo (as partes do neco.pat).

No MBAACC o laser não é sprite do .cg: os quadros da seq 94 apontam para conjuntos de partes do
neco.pat (AFGP tipo 1). Outro agente extraiu e renderizou essas partes, a meia escala, num atlas
(toolkit do artefato "Dossiê Neco-Arc"). Copie para Sprites/mbaacc/pat/:
    neco_guia.json      o neco.json do toolkit (traz efeitos_pat.atlas e a seq 94)
    neco_pat_NN.png     as folhas do atlas

Lê   Sprites/mbaacc/pat/
Grava Sprites/mbaacc/laser/laser.json + laser_NNN.png, no formato que o tools/neco_sprites.py lê
      (opção efeito_json da animação 'beam'): x/y 0..255 coincidem com o quadro 256x256 da Neco.

No jogo os dois feixes sobem (14 e 6 graus). No navegador ela atira na aba que está na altura dela,
então cada feixe é girado em torno dos olhos até ficar na horizontal (ROT_CIMA / ROT_BAIXO).
Depois rode tools/neco_sprites.py.
"""
import json
import math
import os
import sys

from PIL import Image

MBAACC = os.path.join('Sprites', 'mbaacc')
PAT = os.path.join(MBAACC, 'pat')
SAIDA = os.path.join(MBAACC, 'laser')
ANCORA = (129, 222)      # pés no quadro de 256 px
SEQ_CORPO, QUADRO_CORPO, SEQ_LASER = 90, 1, 94
# No jogo são dois feixes (um por olho) que sobem 14,0 e 6,1 graus. Cada um é girado em torno dos
# olhos até ficar na horizontal: os dois correm juntos, retos, na altura dos olhos (e da aba).
# A imagem é dividida na reta de CORTE graus; acima dela gira ROT_CIMA, abaixo ROT_BAIXO.
# Para o ângulo original do jogo: ROT_CIMA = ROT_BAIXO = 0.
CORTE = 10.0
ROT_CIMA = 14.0
ROT_BAIXO = 6.1
ALTURA = 256


def endireita(t, cx, cy):
    """Separa os dois feixes pela reta de CORTE graus que passa pelos olhos (cx, cy) e gira cada
    metade em torno dos olhos até o feixe dela ficar na horizontal."""
    k = math.tan(math.radians(CORTE))
    cima = Image.new('L', t.size, 0)
    cima.putdata([255 if (cy - y) > k * (x - cx) else 0
                  for y in range(t.height) for x in range(t.width)])
    baixo = cima.point(lambda v: 255 - v)
    out = Image.new('RGBA', t.size, (0, 0, 0, 0))
    for mascara, ang in ((cima, ROT_CIMA), (baixo, ROT_BAIXO)):
        parte = Image.new('RGBA', t.size, (0, 0, 0, 0))
        parte.paste(t, (0, 0), mascara)
        out.alpha_composite(parte.rotate(-ang, resample=Image.BICUBIC, center=(cx, cy)))
    return out


def main():
    with open(os.path.join(PAT, 'neco_guia.json'), encoding='utf-8') as f:
        m = json.load(f)
    atlas = m['efeitos_pat']['atlas']
    folhas = {}
    corpo = m['sequencias'][str(SEQ_CORPO)]['quadros'][QUADRO_CORPO]
    ef = next(e for e in corpo['efeitos'] if e['seq'] == SEQ_LASER)
    # P = pés + params do quadro que criou o efeito (é onde ficam os olhos)
    px, py = ANCORA[0] + ef['params'][0], ANCORA[1] + ef['params'][1]

    quadros = []
    for q in m['sequencias'][str(SEQ_LASER)]['quadros']:
        nome = q.get('sprite')
        if not nome or q.get('ms') is None:
            continue
        fo, x, y, w, h, ox, oy = atlas[nome]
        if fo not in folhas:
            folhas[fo] = Image.open(os.path.join(PAT, f'neco_pat_{fo:02d}.png')).convert('RGBA')
        im = folhas[fo].crop((x, y, x + w, y + h))
        dx, dy = q.get('deslocamento') or [0, 0]
        quadros.append((q, im, px + ox + dx, py + oy + dy))

    # Tela: larga o bastante para o feixe girado; o ponto (0, 0) é o do quadro de 256 px.
    largura = 256
    telas = []
    for q, im, x, y in quadros:
        t = Image.new('RGBA', (1024, ALTURA), (0, 0, 0, 0))
        t.alpha_composite(im, (x, y))
        if ROT_CIMA or ROT_BAIXO:
            t = endireita(t, px, py + q['deslocamento'][1])
        bb = t.getbbox()
        if bb:
            largura = max(largura, bb[2])
        telas.append((q, t))

    os.makedirs(SAIDA, exist_ok=True)
    for nome in os.listdir(SAIDA):
        if nome.startswith('laser_') and nome.endswith('.png'):
            os.remove(os.path.join(SAIDA, nome))
    saida, impacto = [], 0
    for k, (q, t) in enumerate(telas):
        t = t.crop((0, 0, largura, ALTURA))
        arq = f'laser_{k:03d}.png'
        t.save(os.path.join(SAIDA, arq), optimize=True)
        bb = t.getbbox()
        impacto = max(impacto, bb[2] if bb else 0)
        saida.append({'i': k, 'png': f'laser/{arq}', 'origem': q['sprite'], 'ticks': q.get('ticks'),
                      'ms': q.get('ms'), 'mistura': q.get('mistura') or [2, 255]})
    j = {
        'descricao': 'Laser pelos olhos REAL do MBAACC (seq 94, partes do neco.pat), montado por tools/laser_pat.py',
        'tamanho': [largura, ALTURA],
        'alinhamento': 'x/y 0..255 coincidem com o quadro 256x256 da Neco',
        'olhos': [px, py],
        'rotacao_graus': {'corte': CORTE, 'cima': ROT_CIMA, 'baixo': ROT_BAIXO},
        'impacto_x': impacto,
        'alcance_px': impacto - ANCORA[0],
        'quadros': saida,
    }
    with open(os.path.join(SAIDA, 'laser.json'), 'w', encoding='utf-8') as f:
        json.dump(j, f, ensure_ascii=False, indent=1)
    print(f'{len(saida)} quadros, {largura}x{ALTURA}, alcance {impacto - ANCORA[0]} px a partir dos pés')


if __name__ == '__main__':
    sys.exit(main())
