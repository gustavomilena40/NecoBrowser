"""Neco Chaos (MBAACC): a segunda personagem da Neco no NecoBrowser.

Lê   Sprites/mbaacc/animacoes_nechaos.json   as 383 sequências do jogo, quadro a quadro, com sons
     Sprites/mbaacc/laser_chaos/laser.json   o laser real dos olhos (tools/laser_pat_chaos.py)
Os nomes da tabela são o que o Pascal conhece (Neco.Mascot.Char.Chaos mapeia as ações neles).
Onde o papel é o mesmo, os nomes repetem os da Neco-Arc (aacc.py).
"""
import os

from ..fontes.mbaacc import FonteMBAACC

ID = 'chaos'
NOME = 'Neco Chaos'
PIXEL = True          # pixel art: escala inteira desenha nítido
ANCORA = (129, 222)   # pés no quadro 256x256

MBAACC = os.path.join('Sprites', 'mbaacc')

# nome: ('seq', número da sequência, opções)  (opções: ver fontes/mbaacc.py)
ANIMS = {
    # Básicas
    'idle':     ('seq', 0, {'repete': True}),      # parada, respirando
    'hop':      ('seq', 707, {'repete': True}),    # balança sem parar (carregando página)
    'walk':     ('seq', 10, {'repete': True}),     # anda
    'run':      ('seq', 63, {'repete': True}),     # corre
    'held':     ('seq', 709, {'repete': True}),    # tremendo (pendurada no mouse)
    'blown':    ('seq', 26, {}),                   # cai de costas
    'getup':    ('seq', 21, {}),                   # levanta do chão
    'jump':     ('seq', 36, {}),                   # pulo
    'nap':      ('seq', 13, {'repete': True}),     # agachada (cochilo)
    'lazy':     ('seq', 143, {'quadros': [0, 1], 'ms': 400, 'repete': True}),  # deitada de bruços
    'sulk':     ('seq', 718, {'repete': True}),    # "acho que vou morrer": deitada
    'dive':     ('seq', 109, {}),                  # mergulha no chão e volta
    'divein':   ('seq', 109, {'quadros': list(range(7))}),      # mergulha (some no chão)
    'diveout':  ('seq', 109, {'quadros': list(range(7, 15))}),  # sai do chão
    'flip':     ('seq', 538, {}),                  # pirueta para trás
    'dodge':    ('seq', 56, {}),                   # esquiva
    'tumble':   ('seq', 30, {'repete': True}),     # tombo: site não encontrado
    # Reações
    'ouch':     ('seq', 23, {}),                   # tapa na cabeça
    'ouch2':    ('seq', 24, {}),                   # soco na barriga
    'guard':    ('seq', 17, {'vezes': 8, 'saida': 2}),  # se defende
    'victory':  ('seq', 52, {'vezes': 2}),         # pose de vitória
    'grin':     ('seq', 716, {'vezes': 3}),        # sorriso de canto
    'fight':    ('seq', 715, {'vezes': 3}),        # "Fight!"
    'charge':   ('seq', 265, {'vezes': 3}),        # junta energia
    'glare':    ('seq', 725, {}),                  # encara
    'babaan':   ('seq', 717, {'vezes': 2}),        # "babaan!"
    'entrance': ('seq', 50, {}),                   # entrada da luta
    # Golpes
    'punch':    ('seq', 1, {}),                    # soco fraco
    'jab':      ('seq', 2, {'brilho': True}),                    # golpe médio
    'kick':     ('seq', 3, {'brilho': True}),                    # golpe forte
    'low':      ('seq', 6, {'brilho': True}),                    # golpe forte agachada
    'beam':     ('seq', 90, {'efeito_json': ('laser_chaos/laser.json', 1)}),  # laser pelos olhos
    'fire':     ('seq', 112, {'efeito': (0, 0), 'teto': 45}),  # cospe fogo
    'bigface':  ('seq', 169, {'efeito': (0, 0)}),  # shield bunker
    'kicks':    ('seq', 174, {'efeito': (0, 0)}),  # rajada de patadas (EX)
    'grab':     ('seq', 500, {'inicio': 7, 'efeito': (0, 0)}),  # agarrão estilo Nero (com os corvos)
    'throw':    ('seq', 272, {}),                  # arremesso no ar
    'flop':     ('seq', 29, {}),                   # cai de cara
    'croc':     ('seq', 496, {'quadros': [4, 5, 6, 7, 20, 21], 'efeito': (0, 0), 'brilho': True}),  # crocodilo
    # Diversão
    'shubaba':  ('seq', 704, {'vezes': 3}),        # socos rápidos (conversa)
    'buun':     ('seq', 705, {'vezes': 2}),        # "buuun": aviãozinho
    'rampage':  ('seq', 706, {'vezes': 3}),        # gato furioso
    'sway':     ('seq', 707, {'vezes': 3}),        # balança
    'pose':     ('seq', 708, {'vezes': 2}),        # pose de luta
    'cheer':    ('seq', 160, {'quadros': [0, 1, 0, 1, 0, 1, 0, 1], 'ms': 120}),  # braços para cima
    # Invocações: ela chama, e os bichos (TNecoCast.Summon) fazem o resto
    'calldeer': ('seq', 450, {}),                  # chama o cervo
    'catgen':   ('seq', 213, {}),                  # gerador de gatos
    'adcall':   ('seq', 228, {}),                  # chamada do Arc Drive
    'm_deer':   ('seq', 451, {'fundo': 3, 'brilho': 'tudo'}),        # o cervo
    'm_horde':  ('seq', 235, {'mudo': True, 'repete': True}),   # bando de gatos
    'm_horde2': ('seq', 233, {'mudo': True, 'repete': True, 'fundo': 1}),  # desfile das feras
    'm_cat':    ('seq', 214, {'fundo': 1}),        # Chaos gigante que brota
    'm_fly':    ('seq', 153, {'mudo': True, 'quadros': list(range(10)), 'ms': 60,
                              'repete': True}),     # Chaos pulando (o motor faz o arco)
}


def fontes():
    """As fontes desta personagem, pelo tipo usado na tabela."""
    return {'seq': FonteMBAACC(MBAACC, 'animacoes_nechaos.json', ANCORA)}


def pasta_sons():
    return MBAACC
