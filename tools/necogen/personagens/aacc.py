"""Neco-Arc (MBAACC): a Neco do NecoBrowser desde o começo.

Lê   Sprites/Neco Arc Sprites.zip      animações antigas (as primeiras, escolhidas à mão)
     Sprites/mbaacc/animacoes.json     as sequências do jogo, quadro a quadro, com sons
Os nomes da tabela são o que o Pascal conhece (Neco.Mascot.Char.AACC mapeia as ações neles).
"""
import os

from PIL import Image

from ..fontes.mbaacc import FonteMBAACC
from ..fontes.zip_antigo import FonteZip

ID = 'aacc'
NOME = 'Neco-Arc'
PIXEL = True          # pixel art: escala inteira desenha nítido
ANCORA = (129, 222)   # pés no quadro 256x256 (o mesmo no zip e no jogo)
ICONE = os.path.join('data', 'neco.ico')

ZIP = os.path.join('Sprites', 'Neco Arc Sprites.zip')
MBAACC = os.path.join('Sprites', 'mbaacc')

# Do zip: nome: ('zip', prefixo, quadros na ordem de exibição, ms por quadro, repete)
# Do jogo: nome: ('seq', número da sequência, opções)  (opções: ver fontes/mbaacc.py)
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
    # Página de erro (sobre a área da página)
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
    'beam':     ('seq', 90, {'efeito_json': ('laser/laser.json', 1)}),  # laser pelos olhos
    'fire':     ('seq', 112, {'efeito': (0, 0), 'teto': 45}),  # cospe fogo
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
    # Especiais (com os efeitos do jogo montados junto)
    'roll':     ('seq', 80, {'efeito': (0, 0), 'fundo': 1}),   # Nyampsey Roll: gira num tornado
    'fire2':    ('seq', 150, {'efeito': (0, 0), 'teto': 45}),  # labareda comprida (22A)
    'bigface':  ('seq', 168, {'efeito': (0, 0), 'fundo': 1}),  # cabeçona da Neco (shield bunker)
    'kicks':    ('seq', 174, {'efeito': (0, 0)}),  # rajada de patinhas (623C)
    'dive':     ('seq', 109, {}),                  # mergulha no chão e volta
    'divein':   ('seq', 109, {'quadros': list(range(7))}),      # mergulha (some no chão)
    'diveout':  ('seq', 109, {'quadros': list(range(7, 15))}),  # sai do chão
    'catpunch': ('seq', 193, {}),                  # soco de gato 3
    # Invocações: ela chama, e as outras Necos (TNecoStage.Summon) fazem o resto
    'summon':   ('seq', 152, {}),                  # "chegou a vez de vocês!" + continência
    'phoneex':  ('seq', 412, {}),                  # telefone: chama reforço
    'callfly':  ('seq', 120, {}),                  # chama o gato voador
    # As Necos invocadas (sem som: quem fala é ela)
    'm_run':    ('seq', 420, {'mudo': True, 'inicio': 0, 'vezes': 3}),  # Neco correndo
    'm_rocket': ('seq', 154, {'mudo': True, 'efeito': (0, 0), 'quadros': [1, 2], 'repete': True,
                              'efeito_sempre': True}),  # Neco-foguete, com o fogo no pé
    'm_fly':    ('seq', 153, {'mudo': True, 'quadros': list(range(10)), 'ms': 60,
                              'repete': True}),  # Neco pulando (o motor faz o arco)
    'm_pop':    ('seq', 125, {'mudo': True}),      # Neco que brota do chão e festeja
    'm_earth':  ('seq', 422, {'efeito': (0, 0), 'efeito_pula': {424: 4}, 'teto': 140,
                              'fundo': 2}),        # Archetype: Earth e a luz
    'm_shadow': ('seq', 417, {'mudo': True}),      # pano-fantasma voando
    'm_giant':  ('seq', 204, {'fundo': 1}),        # Neco gigante (com o grito)
}


def fontes():
    """As fontes desta personagem, pelo tipo usado na tabela."""
    return {
        'zip': FonteZip(ZIP, ANCORA),
        'seq': FonteMBAACC(MBAACC, 'animacoes.json', ANCORA),
    }


def pasta_sons():
    return MBAACC


def icone(fs):
    """Ícone do exe: o rosto da nek00 num quadrado, ampliado sem suavizar."""
    rosto = fs['zip'].quadros('nek00', [0])[0].crop((112, 175, 146, 209))
    grande = rosto.resize((256, 256), Image.NEAREST)
    grande.save(ICONE, sizes=[(16, 16), (24, 24), (32, 32), (48, 48), (64, 64), (128, 128), (256, 256)])
    return ICONE
