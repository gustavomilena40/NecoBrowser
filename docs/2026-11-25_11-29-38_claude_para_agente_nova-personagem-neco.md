# Handoff: como acoplar uma personagem nova da Neco no NecoBrowser

- ID: NECO-PERSONAGEM-01
- Criado em: 2026-11-25 11:29
- De: Claude Code, sessão `57bd7ddb-8cf5-4711-9a44-c7ade9fb7b70` (NecoBrowser, branch `android`)
- Para: o agente que vai pôr a **Neco Chaos** ou a **Neco-Arc Type Lumina** (Claude Code ou Codex)
- Projeto: `C:\Users\user02\Desktop\Projetos Teste\NecoBrowser`, sob Git, branch `android`.
  No momento em que este documento foi escrito, o motor novo (`src/mascot/`, `tools/necogen/`) e o
  painel da Neco ainda **não estavam commitados**. Rode `git status` antes de começar.
- Autossuficiente: sim. Você não precisa estudar o motor; precisa só seguir as receitas abaixo.
- **Precedência:** este documento vence qualquer mensagem anterior sobre personagens da Neco.

## Antes de começar (obrigatório)

1. Leia inteiro `C:\Users\user02\.claude\delphi-regras-para-agentes.md` antes de tocar em `.pas`,
   `.dpr` ou `.dproj`.
2. Leia o `CLAUDE.md` do projeto (o `AGENTS.md` aponta para ele).
3. Responda ao usuário em português do Brasil.
4. **Não commite** sem o usuário pedir. Nunca commite o `NecoBrowser.res`.
5. O usuário compila e testa o exe ele mesmo. Você compila para conferir erros e avisos
   (ver "Verificação"); não precisa rodar modo demo.
6. Ao terminar, atualize o grafo: `graphify update . --force` (só código, sem LLM).

## A ideia em uma frase

O navegador e o motor **pedem ações** (`naWalk`, `naBeam`, `naDance`...), nunca nomes de
animação. Cada personagem diz qual animação faz cada ação, que aparições ela tem e em que seção
do painel cada coisa aparece. **Personagem nova = uma tabela no gerador Python + uma unit Pascal +
uma linha nos .dpr/.dproj.** O motor (`Stage`, `Actor`, `Sprite`), o `Main.pas` e o painel não
mudam.

## Onde está cada coisa (só para referência)

| Arquivo | Para quê | Você mexe? |
|---|---|---|
| `tools/neco_sprites.py` | CLI do gerador: `python -I tools/neco_sprites.py [id ...]` | não |
| `tools/necogen/__init__.py` | contrato das fontes e formato do índice v2 | ler |
| `tools/necogen/personagens/aacc.py` | **modelo** de personagem no gerador | copiar |
| `tools/necogen/personagens/__init__.py` | lista `TODAS` | sim (1 linha) |
| `tools/necogen/fontes/mbaacc.py` | fonte das sequências do MBAACC (serve para a Chaos) | não |
| `tools/necogen/fontes/` | lugar da fonte nova da Lumina | sim (Lumina) |
| `src/mascot/Neco.Mascot.Acts.pas` | enum `TNecoAct` e `Map` | ler |
| `src/mascot/Neco.Mascot.Character.pas` | `Event`, `MenuItem`, `SetAnimLabel` | ler |
| `src/mascot/Neco.Mascot.Actor.pas` | API do roteiro (`Add`, `AddGoto`, `AddWait`...) e `TNecoCast.Visit` | ler |
| `src/mascot/Neco.Mascot.Char.AACC.pas` | **modelo** de unit de personagem | copiar |
| `src/mascot/Neco<ID>.res` | sprites e sons gerados | gerado |
| `NecoBrowser.dpr/.dproj`, `NecoBrowserMobile.dpr/.dproj` | registrar a unit | sim |

## Receita 1: o gerador (Python)

### 1.1 Módulo da personagem

Crie `tools/necogen/personagens/<id>.py` copiando `aacc.py`. Campos obrigatórios:

```python
ID = 'chaos'            # minúsculo; vira NECO_CHAOS_* e src/mascot/NecoCHAOS.res
NOME = 'Neco Chaos'
PIXEL = True            # pixel art? (Chaos: True; Lumina: False — é HD)
ANCORA = (129, 222)     # pés no quadro, em px (Chaos: 129, 222 no quadro 256x256)
ANIMS = { 'nome': (tipo_da_fonte, ...), ... }

def fontes():           # {tipo: objeto fonte} usado pela tabela
    return {'seq': FonteMBAACC(os.path.join('Sprites', 'mbaacc'), 'animacoes_nechaos.json', ANCORA)}

def pasta_sons():       # de onde os caminhos de som do JSON são lidos
    return os.path.join('Sprites', 'mbaacc')
```

`icone(fs)` é opcional e **só a AACC deve ter**: ele grava o `data/neco.ico` do exe.

Depois acrescente o módulo em `tools/necogen/personagens/__init__.py`:

```python
from . import aacc, chaos
TODAS = {m.ID: m for m in (aacc, chaos)}
```

### 1.2 A tabela `ANIMS`

Para as fontes do MBAACC, cada linha é `'nome': ('seq', número_da_sequência, {opções})`. As
opções que existem (ver `fontes/mbaacc.py` e os exemplos em `aacc.py`):

| Opção | Efeito |
|---|---|
| `'repete': True` | animação em laço |
| `'vezes': n` | repete o trecho de laço do jogo n vezes e termina |
| `'inicio': n`, `'saida': n` | onde começar / por onde sair do laço |
| `'quadros': [..]` | usa só esses passos da sequência |
| `'ms': n` | força a duração de cada passo |
| `'mudo': True` | sem sons (use nas Necos invocadas) |
| `'efeito': (dx, dy)` | monta junto os efeitos do jogo (fogo, raio) |
| `'efeito_sempre'`, `'efeito_pula'` | detalhes dos efeitos (ver `m_rocket` e `m_earth` na AACC) |
| `'efeito_json': (arq, quadro)` | efeito montado à parte (o laser da AACC) |
| `'teto': n` | corta a altura |
| `'fundo': 1` ou `2` | animação grande: desce até a base do palco (1 encolhe para caber, 2 não) |

**Os nomes da tabela são livres**, mas convém repetir os da AACC quando a animação tem o mesmo
papel (`idle`, `walk`, `run`, `held`, `blown`, `getup`...): a unit Pascal fica mais fácil.

**Uma animação chamada `idle` é obrigatória.** O motor usa a altura da `idle` para calcular a escala
da personagem (`TNecoCast.ScaleFor`), e qualquer nome que não existe toca a `idle` no lugar.

Para escolher as sequências da Chaos: `Sprites/mbaacc/animacoes_nechaos.json` (383 sequências,
quadro 256×256, pés em 129/222) e o guia publicado em
https://claude.ai/artifact/XzcY6wHnAZ7xCAMHDtMAcJ (ações, Moons, falas traduzidas).
`Sprites/mbaacc/LEIA-ME-ANIMACOES.md` explica o formato do JSON.

Os golpes da Chaos com efeito do `.pat` (correntes e similares, como o laser da AACC) usam os atlas
`Sprites\artefato\atlas\nechaos_pat_00.png` … `06.png` e o `Sprites\artefato\nechaos.json`
(campo `efeitos_pat`). O exemplo de como a AACC montou o laser a partir disso é o
`tools/laser_pat.py`.

### 1.3 A Type Lumina precisa de uma fonte nova

**Tudo da Lumina já está nesta máquina**, numa cópia local do artefato em
`C:\Users\user02\Desktop\Projetos Teste\NecoBrowser\Sprites\artefato\` (ver o `LEIA-ME.md` de lá):

- o manifesto `mbtl_neco.json`, com 71 ações, 511 sequências, falas e poderes;
- os atlas `atlas/mbtl_neco_00.png` … `16.png`;
- os sons `sons/mbtl/*.mp3`;
- os scripts de extração em `ferramentas/`, com o `README.md` que explica o formato.

Use esses caminhos na personagem (algo como `PASTA = os.path.join('Sprites', 'artefato')`). Não
precisa baixar nada nem rodar os extratores.

Os sons da Lumina são mp3. O gerador hoje só embute WAV (`necogen/sons.py`, porque o PlaySound do
Windows só toca WAV). A fonte nova tem de converter cada mp3 para WAV antes, com o ffmpeg ou com o
que houver, ou a Lumina fica muda. **Em 2026-11-25 o ffmpeg não estava no PATH desta máquina.**
Pergunte ao usuário antes de instalar qualquer coisa.

O manifesto da Lumina não é do MBAACC: os quadros já vêm
montados, em HD e reduzidos a 50%, com os pés em (0, 0), e não é pixel art. Escreva
`tools/necogen/fontes/mbtl.py` com uma classe que siga o contrato descrito no topo de
`tools/necogen/__init__.py`. Para cada animação, ela devolve:

```
(imagens, passos, ms, volta, repete, sons, (ancoraX, chaoY))
```

O gerador recorta, monta a folha e escreve o índice sozinho. Use `PIXEL = False` nessa personagem:
o desenho passa a ser suavizado em qualquer escala.

### 1.4 Gerar

```bash
python -I tools/neco_sprites.py chaos
```

A saída é `src/mascot/NecoCHAOS.res`. Uma prévia de todas as animações é gravada em
`%TEMP%\NecoBuild\neco-previa-chaos.png`; olhe essa imagem para conferir recorte e pés. Animação
"sem imagem" é avisada e fica de fora.

## Receita 2: a unit Pascal

Crie `src/mascot/Neco.Mascot.Char.<Id>.pas` (ex.: `Neco.Mascot.Char.Chaos.pas`) copiando
`Neco.Mascot.Char.AACC.pas`. **UTF-8 com BOM e CRLF**: depois de escrever, rode
`python -I tools/bomcrlf.py src/mascot/Neco.Mascot.Char.Chaos.pas`.

Esqueleto:

```pascal
unit Neco.Mascot.Char.Chaos;

{ Neco Chaos (MBAACC). Sprites e sons em NecoCHAOS.res, gerado por tools/neco_sprites.py
  (tabela em tools/necogen/personagens/chaos.py). }

interface

implementation

{$R NecoCHAOS.res}

uses
  System.SysUtils, Neco.Mascot.Acts, Neco.Mascot.Actor, Neco.Mascot.Character;

type
  TNecoChaos = class(TNecoCharacter)
  private
    procedure DefineActs;
    procedure DefineEvents;
    procedure DefineMenu;
    procedure DefineLabels;
  public
    constructor Create(const AId: string); override;
  end;

constructor TNecoChaos.Create(const AId: string);
begin
  inherited Create(AId);
  FDisplayName := 'Neco Chaos';
  WalkSpeed := 60;   // px lógicos por segundo
  RunSpeed := 260;
  DefineActs;
  DefineEvents;
  DefineMenu;
  DefineLabels;
end;

// ... DefineActs, DefineEvents, DefineMenu, DefineLabels (abaixo)

initialization
  NecoRegisterCharacter('chaos',
    function: TNecoCharacterBase
    begin
      Result := TNecoChaos.Create('chaos');
    end);

end.
```

**Armadilha:** não escreva `{$R ...}` dentro de um comentário `{ }`. O `}` da diretiva fecha o
comentário e o compilador dá uma cascata de erros sem sentido.

### 2.1 `DefineActs`: que animação faz cada ação

`Map(ação, [animações], HitMs, ReachPx)`. Com mais de uma animação, ela é sorteada; repetir um nome
dá mais peso a ele. A lista completa de ações está em `Neco.Mascot.Acts.pas`; use o `DefineActs` da
AACC como gabarito e mapeie **todas** que puder:

- **Fundo e movimento (o motor usa o tempo todo):** `naIdle`, `naLoading` (carregando página),
  `naLazy` (ociosa), `naWalk`, `naRun`, `naHeld` (pendurada no mouse), `naBlown` (arremessada),
  `naGetUp`, `naDiveIn`/`naDiveOut` (mergulho no chão).
- **Reações ao clique:** `naPoke1`, `naPoke2`, `naPoke3`, `naCharge`, `naRevenge`, `naCaught`,
  `naDropped`, `naCelebrate`.
- **Golpes e gestos (pegadinhas do navegador):** `naGrab`, `naThrow`, `naBeam`, `naGuard`,
  `naPunch`, `naKick`, `naTaunt`, `naFlop`, `naNap`, `naSummon`, `naPoint`, `naKiai`,
  `naVictory`, `naLookback`, `naGloat`, `naPhone`, `naTurn`, `naFlip`, `naDance`, `naAngry`.
- **Decorativas:** `naOffline`, `naNotFound` (página de erro), `naShowcase` (Configurações e
  prévia do painel), `naEmpty*` (painéis vazios), `naGame*` (joguinho sem internet), `naRain`.

O que acontece com uma ação **não mapeada**:

- `Can(ação)` devolve `False`. As pegadinhas do laser (`naBeam`) e de segurar a aba (`naGuard`)
  checam isso e saem do sorteio sozinhas.
- Nos outros lugares, a personagem toca a `idle` no lugar. Não quebra, mas fica sem graça.

`HitMs` e `ReachPx` só importam nos golpes:

- `HitMs`: em que milissegundo da animação o golpe acerta (o laser da AACC fecha a aba aos 485).
- `ReachPx`: o alcance a partir dos pés, em px do sprite (o laser da AACC alcança 622).

### 2.2 `DefineEvents`: as aparições sozinhas

```pascal
Event('Texto no painel', 'Seção', 'animação_da_prévia', peso,
  procedure(const ACast: TNecoCast; const H: TNecoActor; const C: TNecoEventCtx)
  begin
    H.Add('dance');
  end, []);
```

- **`Seção`** é o grupo no painel da Neco. Use os mesmos nomes da AACC quando couber:
  `Passeios`, `Gestos e danças`, `Golpes`, `Invocações`, `Juntas`. O painel cria uma seção para
  cada nome novo, na ordem em que aparecem.
- **`animação_da_prévia`** é o que toca no quadro de prévia do painel quando o mouse passa no item.
- **`peso`** é a chance no sorteio automático. Com `0`, a aparição só sai pelo painel.
- O último parâmetro (`ANeeds`) são os Ids das personagens que vêm de visita. Se uma delas não
  estiver registrada, a aparição sai do sorteio e aparece no painel com "falta a visita".

O contexto `C` traz:

- `C.X0`: onde a dona está;
- `C.Spot`: um ponto qualquer em cima das abas;
- `C.Dir`: o lado das abas (-1 ou 1);
- `C.Sc`: a escala da dona.

Roteiro (`H` é a dona; tudo enfileira e roda em ordem):

| Chamada | O que faz |
|---|---|
| `H.Add('anim', minMs, onDone)` | toca a animação; com `minMs`, segura no mínimo esse tempo |
| `H.AddAct(naKiai)` | toca a animação de uma ação (sorteada na hora) |
| `H.AddAttack('anim', face, hitMs, onHit)` | golpe; `onHit` roda no instante do acerto |
| `H.AddGoto(x, correr)` | anda (ou corre) até `x`, olhando para onde vai |
| `H.AddRunTo(x)` | como `AddGoto`, mas pode passar do assento |
| `H.AddCross('anim', velocidade)` | atravessa a faixa inteira |
| `H.AddDive(x)` | mergulha no chão e sai em `x` |
| `H.AddWait('sinal', 'anim', face, timeoutMs)` | ação conjunta: espera o sinal tocando `anim` |
| `H.AddCue('sinal')` | ação conjunta: dá o sinal |
| `ACast.Summon('anim', x, velocidade, face, atrasoMs, vidaMs, pulo, personagem)` | Neco de enfeite (invocada) |
| `ACast.Visit('id', x, face)` | traz uma visitante completa; devolve o ator ou `nil` |
| `G.AddLeave(correr, dir)` | a visitante vai embora (some quando o roteiro dela acaba) |

Depois que o roteiro acaba, a dona volta sozinha para o assento.

### 2.3 Ações conjuntas entre personagens (o que o usuário mais quer ver)

Modelo pronto no fim do `DefineEvents` da AACC ("Dupla: chama uma amiga e cospe fogo nela").
Versão com outra personagem:

```pascal
Event('Chaos e Neco-Arc: duelo', 'Juntas', 'fire', 3,
  procedure(const ACast: TNecoCast; const H: TNecoActor; const C: TNecoEventCtx)
  var
    G: TNecoActor;
  begin
    G := ACast.Visit('aacc', -40, 1);   // a visitante entra pela esquerda
    if G = nil then
    begin
      H.Add('kiai');                    // sem a visitante, faz algo sozinha
      Exit;
    end;
    G.AddGoto(C.X0 - 90, True);         // visitante: chega correndo
    G.AddCue('chegou');                 // e avisa
    G.AddWait('fogo', 'pose', 1);       // espera o golpe
    G.Add('blown');
    G.AddLeave(True, -1);               // vai embora pela esquerda
    H.AddWait('chegou', '', -1);        // dona: espera a visitante, virada para ela
    H.AddAttack('fire', -1, 0, nil);
    H.AddCue('fogo');
    H.Add('victory');
  end, ['aacc']);                       // precisa da AACC registrada
```

Regras:

- Os nomes de animação passados para `G` são os **da personagem visitante**. Cada ator toca a
  própria biblioteca.
- `AddWait` desiste sozinho depois de 8 s (padrão). Assim uma cena nunca trava a Neco.
- No máximo 3 visitantes ao mesmo tempo.
- Um clique na dona (ou um `Interrupt`) desfaz a cena inteira; as visitantes somem.

As aparições conjuntas podem ficar em qualquer uma das duas personagens. A sugestão é que fiquem
na personagem nova, com `ANeeds` apontando para a outra.

### 2.4 `DefineMenu`: os pedidos rápidos

São os itens do botão direito na Neco e da seção "Pedidos rápidos" do painel:

```pascal
MenuItem('Dançar', 'estrela', procedure(const ACast: TNecoCast; const H: TNecoActor; const C: TNecoEventCtx)
  begin
    H.Add('dance');
  end);
```

O ícone é `'estrela'` ou `'lua'`. Mantenha uns 5 itens.

### 2.5 `DefineLabels`: rótulo e seção de cada animação solta

O painel mostra **todas** as animações da `.res` em "Animações soltas". Cada uma precisa de um
texto em português e de uma seção:

```pascal
const
  CLabels: array[0..N, 0..2] of string = (
    ('idle', 'parada', 'Básicas'),
    ('fire', 'cospe fogo', 'Golpes'),
    ...);
...
  for I := Low(CLabels) to High(CLabels) do
    SetAnimLabel(CLabels[I, 0], CLabels[I, 1], CLabels[I, 2]);
```

As seções usadas na AACC são `Básicas`, `Reações`, `Golpes`, `Diversão` e `Invocações`. Uma
animação sem rótulo aparece com o próprio nome, na seção "Outras".

## Receita 3: registrar nos projetos

Nos **quatro** arquivos, logo depois da linha da AACC:

- `NecoBrowser.dpr` e `NecoBrowserMobile.dpr`:
  `  Neco.Mascot.Char.Chaos in 'src\mascot\Neco.Mascot.Char.Chaos.pas',`
- `NecoBrowser.dproj` e `NecoBrowserMobile.dproj`:
  `        <DCCReference Include="src\mascot\Neco.Mascot.Char.Chaos.pas"/>`

Edite com a ferramenta Edit (nada de `sed`), preservando a codificação de cada arquivo.

## Como ver a personagem nova

**Ainda não existe seletor de personagem na tela.** A escolhida vem do campo `necoChar` do
`settings.json`, que fica em `%APPDATA%\NecoBrowser\settings.json` no Windows
(`TPath.GetHomePath` + `NecoBrowser`). O padrão é `aacc`. Para testar a Chaos como dona da faixa,
o usuário fecha o navegador, troca para `"necoChar": "chaos"` e abre de novo. Se o Id não existir,
a primeira personagem registrada (a AACC) assume.

Como visitante, ela aparece sem mexer em nada: basta uma aparição da dona com
`ACast.Visit('chaos', ...)`.

Se o usuário pedir um seletor de personagem, ele vai para as Configurações
(`Neco.UI.Settings.pas`):

- a lista vem de `NecoCharacterIds`;
- o nome de cada uma vem de `NecoCharacter(id).DisplayName`;
- a escolha grava `FSettings.NecoChar` e avisa as janelas (o `scNeco` já troca a personagem ao vivo).

**Não faça o seletor sem o usuário pedir.**

## Fora do escopo (não faça sem pedido)

- **Pegadinhas exclusivas por personagem.** Existe só o encaixe:
  `TNecoCharacter.ExclusivePranks`, virtual, que hoje devolve `nil`. O usuário disse "não é
  trabalho pra agora".
- Mexer no motor (`Stage`, `Actor`, `Anim`, `AnimLib`, `Sprite`), no `Main.pas` ou no painel
  (`Neco.UI.NecoPanel.pas`). Se achar que precisa, pare e pergunte ao usuário. Quase sempre dá
  para resolver na unit da personagem.
- Trocar o ícone do exe.

## Verificação

1. **Codificação** de cada `.pas` que você criou ou tocou: UTF-8 com BOM, só CRLF, nenhum U+FFFD.
   ```bash
   python -I -c "import sys;b=open(sys.argv[1],'rb').read();print(b[:3]==b'\xef\xbb\xbf', b.count(b'\n')-b.count(b'\r\n'), b.decode('utf-8').count('\ufffd'))" ARQUIVO
   ```
   O esperado é `True 0 0`.
2. **Compilação dos três alvos**, sem nenhum aviso ou dica acima da base, com o script da skill:
   ```bash
   C=/c/Users/user02/.agent-bridge/skills/delphi-fmx-visual/compilar.py; T="$TEMP/NecoBuild"
   python -I -X utf8 $C NecoBrowser.dproj Win64 "$T/char-Win64" --base "$T/masc0-Win64-dcc.log"
   python -I -X utf8 $C NecoBrowser.dproj Win32 "$T/char-Win32" --base "$T/masc0-Win32.log"
   python -I -X utf8 $C NecoBrowserMobile.dproj Android64 "$T/char-a64" --base "$T/masc0-a64.log"
   ```
   As bases têm 0 avisos. Se os logs `masc0-*` tiverem sumido do `%TEMP%`, a régua é
   simplesmente "0 erros, 0 avisos, 0 dicas".
3. **Testes do núcleo:** `cmd //c "tests\\rodar-testes.cmd"` deve dar 128 verificações e 0 falhas.
4. **Prévia:** abra `%TEMP%\NecoBuild\neco-previa-<id>.png` e confira que os pés estão na mesma
   linha em todas as animações.
5. `graphify update . --force`.

## Relatório final

Grave em `docs\AAAA-MM-DD_HH-mm-ss_<você>_para_claude_relatorio-personagem-<id>.md`:

- o que foi feito;
- as ações que ficaram sem animação (e por quê);
- as aparições conjuntas criadas;
- o resultado da compilação dos três alvos;
- o que o usuário precisa testar.

Responda com `ACK NECO-PERSONAGEM-01` e a sua conclusão.
