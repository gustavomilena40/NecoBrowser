"""Gerador dos sprites e sons das personagens da Neco (NecoBrowser).

Uso: python -I tools/neco_sprites.py [id ...|todas]   (rodar da raiz do projeto)

Organização
  res.py               formato .res do Win32, PNG, recorte e folha em grade (vão de 2 px)
  sons.py              WAV com volume reduzido, nomes de recurso por personagem
  fontes/              de onde vêm os quadros (cada formato de origem é uma fonte)
    zip_antigo.py        o zip das primeiras animações, escolhidas à mão
    mbaacc.py            sequências do MBAACC (animacoes*.json do ha6_anim.py): Neco-Arc e Chaos
  personagens/         uma personagem por módulo: id, nome, fontes e a tabela ANIMS
  gerar.py             monta a folha de cada animação, o índice e grava a .res da personagem

Contrato de uma fonte: para cada animação da tabela, devolve
  (imagens, passos, ms, volta, repete, sons, (ancoraX, chaoY))
  imagens  quadros RGBA do mesmo tamanho (a tela onde a animação foi montada)
  passos   índice da imagem de cada passo, na ordem de exibição (-1 = passo sem imagem)
  ms       duração de cada passo
  volta    passo para onde o laço volta (repete) ou -1
  sons     texto 'passo:V:RES1/RES2;passo:E:RES' (V = voz, sorteia uma; E = efeito)
  (ancoraX, chaoY)  onde estão os pés, em px da tela
O gerador recorta o que todas as imagens usam, monta a folha e escreve a linha do índice.
Uma personagem nova com outro formato de origem (ex.: o manifesto mbtl_neco.json do Type
Lumina, com os pés em (0, 0) e quadros já montados) só precisa de uma fonte nova.

Saída por personagem: src/mascot/Neco<ID>.res, com os recursos RCDATA
  NECO_<ID>_INDEX        o índice (texto UTF-8)
  NECO_<ID>_<ANIM>       uma folha PNG por animação
  NECO_<ID>_S<n>         um WAV por som usado

Índice, versão 2 (uma linha por animação; '#' é comentário):
  @versao|2
  @personagem|id|nome|pixel=0/1
  nome|res|células|larg|alt|ancoraX|chaoY|colunas|repete|passos|ms|voltaPara|fundo|sons
    passos     células na ordem de exibição, separadas por vírgula (-1 = passo sem imagem)
    ms         duração de cada passo
    voltaPara  com repete=1: passo para onde o laço volta
    fundo      0 = pés na faixa; 1 = desce até a base do palco e encolhe para caber;
               2 = desce, sem encolher (animações grandes demais para a faixa);
               3 = bicho alto: até o dobro da altura do chão, descendo só o necessário
    sons       passo:tipo:RES1/RES2;...  tipo V (voz: sorteia uma) ou E (efeito)
  @som|RES|ms                           um som embutido e a sua duração
"""
