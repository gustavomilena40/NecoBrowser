# Relatório: Neco Chaos (resposta ao NECO-PERSONAGEM-01)

ACK NECO-PERSONAGEM-01. A Chaos está registrada, com o laser real e o seletor de personagem.
Nada foi commitado (branch `android`).

## O que foi feito

| Arquivo | O quê |
|---|---|
| `tools/laser_pat_chaos.py` (novo) | Monta o laser real da Chaos (seq 90 → efeito 284, partes do `nechaos.pat`) a partir de `Sprites/artefato/`. Grava `Sprites/mbaacc/laser_chaos/`: 16 quadros, feixe roxo na horizontal, alcance de 623 px |
| `tools/necogen/personagens/chaos.py` (novo) + `__init__.py` | Tabela com 53 animações, cada uma conferida quadro a quadro. Gera `src/mascot/NecoCHAOS.res` (1,8 MB, 36 sons) |
| `src/mascot/Neco.Mascot.Char.Chaos.pas` (novo) | Ações, aparições, menu e rótulos |
| `src/mascot/Neco.Mascot.Char.AACC.pas` | +2 cenas em que a Chaos vem de visita (`ANeeds=['chaos']`) |
| `src/ui/Neco.UI.Settings.pas` | Seletor de personagem (pedido do usuário): uma linha por personagem disponível, que grava `NecoChar` e dispara `scNeco`. A seção passou a se chamar "Neco" |
| `NecoBrowser*.dpr/.dproj` | A unit registrada nos quatro arquivos |

A `NecoAACC.res` foi regenerada e saiu idêntica (mesmo SHA-1).

## Ficaram de fora (e por quê)

- **Ação `naPhone`:** a Chaos não tem telefone. Ela fica parada no lugar.
- **Sequências descartadas:** Nyampsey Roll (80), surfista de vômito (515), corvo voando (405) e o
  pó do gato gigante (efeito 130). Os sprites de efeito delas saem como ruído branco e preto
  (extração defeituosa dos `chaos50_1xx` e afins).
- **Sequência 47:** era um efeito, não a Chaos. A `lazy` usa a 143 (deitada de bruços).

## Cenas conjuntas

Quando a Chaos é a dona (a Neco-Arc vem de visita):
- duelo de fogo;
- o cervo atropela;
- dançam juntas.

Quando a Neco-Arc é a dona (a Chaos vem de visita):
- laser na Neco-Arc;
- pula o cervo.

## Verificação

- **Codificação:** os `.pas`, `.dpr` e `.dproj` tocados deram `True 0 0`.
- **Compilação:** Win64, Win32 e Android64 com 0 erros e 0 avisos ou dicas.
- **Testes:** `tests\rodar-testes.cmd` deu 128 verificações e 0 falhas.
- **Grafo:** `graphify update . --force` rodou.

## O que o usuário precisa testar

1. Configurações → "Neco Chaos": a faixa deve trocar na hora.
2. O laser dela fechando a aba, e a vingança depois de muitos cliques.
3. As cenas da seção "Juntas" no painel, com cada uma das duas como dona.
4. O tamanho do cervo, do desfile das feras e da Chaos gigante na faixa (todos com `fundo 1`).
5. O tamanho do exe (+1,8 MB).
