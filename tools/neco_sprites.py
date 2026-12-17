"""Gera os sprites (e os sons) das personagens da Neco para o NecoBrowser.

    python -I tools/neco_sprites.py [id ...]      (rodar da raiz do projeto; sem id = todas)

Cada personagem fica em tools/necogen/personagens/<id>.py (a tabela ANIMS dela) e vira
src/mascot/Neco<ID>.res. O formato do índice, as fontes e como acrescentar uma personagem
estão em tools/necogen/__init__.py.
"""
import os
import random
import sys

# Com -I o Python não põe a pasta do script no sys.path.
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

from necogen.gerar import gerar  # noqa: E402
from necogen.personagens import TODAS  # noqa: E402


def main(args):
    ids = [a.lower() for a in args if a.lower() != 'todas'] or list(TODAS)
    for i in ids:
        if i not in TODAS:
            print('personagem desconhecida:', i, '(conheço:', ', '.join(TODAS) + ')')
            return 1
    for i in ids:
        random.seed(1)
        print(f'== {i} ==')
        gerar(TODAS[i])
    return 0


if __name__ == '__main__':
    os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
    sys.exit(main(sys.argv[1:]))
