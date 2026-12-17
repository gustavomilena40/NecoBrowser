"""As personagens que o gerador conhece. Para acrescentar uma: um módulo aqui com
ID, NOME, PIXEL, ANIMS, fontes(), pasta_sons() e, se quiser, icone(fontes); depois a
unit Neco.Mascot.Char.<Id>.pas com o {$R Neco<ID>.res} e o mapa de ações."""
from . import aacc, chaos

TODAS = {m.ID: m for m in (aacc, chaos)}
