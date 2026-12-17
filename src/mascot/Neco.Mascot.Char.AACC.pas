unit Neco.Mascot.Char.AACC;

{ Neco-Arc (MBAACC): a Neco do NecoBrowser desde o começo.

  Sprites e sons em NecoAACC.res, gerado por tools/neco_sprites.py (tabela em
  tools/necogen/personagens/aacc.py). Aqui: que animação faz cada ação, o repertório de
  aparições sozinhas, o menu e os rótulos do catálogo. }

interface

implementation

{$R NecoAACC.res}

uses
  System.SysUtils, System.Math, Neco.Mascot.Acts, Neco.Mascot.Actor, Neco.Mascot.Character;

type
  TNecoArcAACC = class(TNecoCharacter)
  private
    procedure DefineActs;
    procedure DefineEvents;
    procedure DefineMenu;
    procedure DefineLabels;
  public
    constructor Create(const AId: string); override;
  end;

function Pick(const AItems: array of string): string;
begin
  Result := AItems[Random(Length(AItems))];
end;

constructor TNecoArcAACC.Create(const AId: string);
begin
  inherited Create(AId);
  FDisplayName := 'Neco-Arc';
  WalkSpeed := 60;
  RunSpeed := 260;
  DefineActs;
  DefineEvents;
  DefineMenu;
  DefineLabels;
end;

procedure TNecoArcAACC.DefineActs;
begin
  Map(naIdle, ['idle']);
  Map(naLoading, ['hop']);
  Map(naLazy, ['lazy', 'nap']);
  Map(naWalk, ['walk']);
  Map(naRun, ['run']);
  Map(naHeld, ['held']);
  Map(naBlown, ['blown']);
  Map(naGetUp, ['getup']);
  Map(naDiveIn, ['divein']);
  Map(naDiveOut, ['diveout']);

  Map(naPoke1, ['ouch', 'taunt', 'ouch2', 'lookback', 'kiai', 'salute', 'jump']);
  Map(naPoke2, ['guard', 'shubaba', 'taunt', 'ouch2', 'punch']);
  Map(naPoke3, ['point']);
  Map(naCharge, ['charge']);
  Map(naRevenge, ['fire', 'beam', 'kick', 'punch', 'kicks', 'bigface', 'fire2']);
  Map(naCaught, ['ouch']);
  Map(naDropped, ['kiai', 'ouch2', 'point']);
  Map(naCelebrate, ['cheer', 'cheer', 'victory', 'hooray', 'salute']);

  Map(naGrab, ['grab']);
  Map(naThrow, ['throw']);
  // O brilho do olho aparece aos 317 ms, o feixe sai aos 416 e chega ao comprimento todo
  // aos 482: é aí que acerta. Alcance do pé até a ponta do laser, em px do sprite:
  // "alcance_px" do Sprites/mbaacc/laser/laser.json (montado por tools/laser_pat.py).
  Map(naBeam, ['beam'], 485, 622);
  Map(naGuard, ['guard']);
  Map(naPunch, ['punch']);
  Map(naKick, ['kick']);
  Map(naTaunt, ['taunt']);
  Map(naFlop, ['flop']);
  Map(naNap, ['nap']);
  Map(naSummon, ['summon'], 180);
  Map(naPoint, ['point']);
  Map(naKiai, ['kiai']);
  Map(naVictory, ['victory']);
  Map(naLookback, ['lookback']);
  Map(naGloat, ['point', 'victory', 'salute', 'kiai']);
  Map(naPhone, ['phone']);
  Map(naTurn, ['turn']);
  Map(naFlip, ['flip']);
  Map(naDance, ['dance2']);
  Map(naAngry, ['fire', 'kiai', 'ouch2']);

  Map(naOffline, ['stretcher']);
  Map(naNotFound, ['tumble']);
  Map(naShowcase, ['dance']);
  Map(naEmpty, ['idle']);
  Map(naEmptyLazy, ['lazy']);
  Map(naEmptyBookmarks, ['turn']);
  Map(naEmptyHistory, ['taunt']);
  Map(naGameStand, ['idle']);
  Map(naGameRun, ['run']);
  Map(naGameJump, ['m_fly']);
  Map(naGameOver, ['blown']);
  Map(naGameBall, ['loaf']);
  Map(naRain, ['blown', 'm_fly', 'tumble']);
end;

procedure TNecoArcAACC.DefineEvents;
begin
  // A ordem é a do catálogo (botão direito); o número é o peso no sorteio.
  Event('Gato-sombra atravessa', 'Passeios', 'shadow', 3,
    procedure(const ACast: TNecoCast; const H: TNecoActor; const C: TNecoEventCtx)
    begin
      // Raro: o gato-sombra atravessa a faixa.
      H.Add('sink');
      H.AddCross('shadow', 260);
      H.Add('emerge');
    end, []);
  Event('Atravessa deslizando', 'Passeios', 'slide', 6,
    procedure(const ACast: TNecoCast; const H: TNecoActor; const C: TNecoEventCtx)
    begin
      H.Add('sink');
      H.AddCross('slide', 170);
      H.Add('emerge');
    end, []);
  Event('Atravessa num borrão', 'Passeios', 'dash', 5,
    procedure(const ACast: TNecoCast; const H: TNecoActor; const C: TNecoEventCtx)
    begin
      H.Add('sink');
      H.AddCross('dash', 900);
      H.Add('emerge');
    end, []);
  Event('Cambalhota', 'Gestos e danças', 'flip', 6,
    procedure(const ACast: TNecoCast; const H: TNecoActor; const C: TNecoEventCtx)
    begin
      H.Add('flip');
    end, []);
  Event('Dancinha', 'Gestos e danças', 'dance', 5,
    procedure(const ACast: TNecoCast; const H: TNecoActor; const C: TNecoEventCtx)
    begin
      H.Add('dance');
    end, []);
  Event('Vira e faz pose', 'Gestos e danças', 'turn', 4,
    procedure(const ACast: TNecoCast; const H: TNecoActor; const C: TNecoEventCtx)
    begin
      H.Add('turn');
    end, []);
  Event('Dança do jogo', 'Gestos e danças', 'dance2', 5,
    procedure(const ACast: TNecoCast; const H: TNecoActor; const C: TNecoEventCtx)
    begin
      H.Add('dance2');
    end, []);
  Event('Socos rápidos', 'Golpes', 'shubaba', 5,
    procedure(const ACast: TNecoCast; const H: TNecoActor; const C: TNecoEventCtx)
    begin
      H.Add('shubaba');
    end, []);
  Event('Bolinha de gato', 'Gestos e danças', 'loaf', 5,
    procedure(const ACast: TNecoCast; const H: TNecoActor; const C: TNecoEventCtx)
    begin
      H.Add(Pick(['loaf', 'loaf2']));
    end, []);
  Event('Balança os braços', 'Gestos e danças', 'sway', 4,
    procedure(const ACast: TNecoCast; const H: TNecoActor; const C: TNecoEventCtx)
    begin
      H.Add('sway');
    end, []);
  Event('Pose de luta', 'Gestos e danças', 'pose', 4,
    procedure(const ACast: TNecoCast; const H: TNecoActor; const C: TNecoEventCtx)
    begin
      H.Add('pose');
    end, []);
  Event('Come caranguejo', 'Gestos e danças', 'crab', 4,
    procedure(const ACast: TNecoCast; const H: TNecoActor; const C: TNecoEventCtx)
    begin
      H.Add('crab');
    end, []);
  Event('Fala no telefone', 'Gestos e danças', 'phone', 4,
    procedure(const ACast: TNecoCast; const H: TNecoActor; const C: TNecoEventCtx)
    begin
      H.Add('phone');
    end, []);
  Event('Laser dos olhos', 'Golpes', 'beam', 3,
    procedure(const ACast: TNecoCast; const H: TNecoActor; const C: TNecoEventCtx)
    begin
      H.Add('beam');
    end, []);
  Event('Cospe fogo', 'Golpes', 'fire', 3,
    procedure(const ACast: TNecoCast; const H: TNecoActor; const C: TNecoEventCtx)
    begin
      H.Add('fire');
    end, []);
  Event('Aponta: é você!', 'Gestos e danças', 'point', 3,
    procedure(const ACast: TNecoCast; const H: TNecoActor; const C: TNecoEventCtx)
    begin
      H.Add('point');
    end, []);
  Event('Vitória', 'Gestos e danças', 'victory', 3,
    procedure(const ACast: TNecoCast; const H: TNecoActor; const C: TNecoEventCtx)
    begin
      H.Add('victory');
    end, []);
  Event('Grito', 'Gestos e danças', 'kiai', 3,
    procedure(const ACast: TNecoCast; const H: TNecoActor; const C: TNecoEventCtx)
    begin
      H.Add('kiai');
    end, []);
  Event('Junta energia e ataca', 'Golpes', 'charge', 3,
    procedure(const ACast: TNecoCast; const H: TNecoActor; const C: TNecoEventCtx)
    begin
      H.Add('charge');
      H.Add(Pick(['beam', 'fire', 'kick']));
    end, []);
  Event('Continência', 'Gestos e danças', 'salute', 4,
    procedure(const ACast: TNecoCast; const H: TNecoActor; const C: TNecoEventCtx)
    begin
      H.Add('salute');
    end, []);
  Event('Olha para trás', 'Gestos e danças', 'lookback', 4,
    procedure(const ACast: TNecoCast; const H: TNecoActor; const C: TNecoEventCtx)
    begin
      H.Add('lookback');
    end, []);
  Event('Pulo', 'Gestos e danças', 'jump', 4,
    procedure(const ACast: TNecoCast; const H: TNecoActor; const C: TNecoEventCtx)
    begin
      H.Add('jump');
    end, []);
  Event('Chute', 'Golpes', 'kick', 3,
    procedure(const ACast: TNecoCast; const H: TNecoActor; const C: TNecoEventCtx)
    begin
      H.Add('kick');
    end, []);
  Event('Entrada da luta', 'Passeios', 'entrance', 2,
    procedure(const ACast: TNecoCast; const H: TNecoActor; const C: TNecoEventCtx)
    begin
      H.Add('sink');
      H.Add('entrance');
    end, []);
  Event('Brota do chão', 'Passeios', 'popup', 2,
    procedure(const ACast: TNecoCast; const H: TNecoActor; const C: TNecoEventCtx)
    begin
      H.Add('sink');
      H.Add('popup');
    end, []);
  Event('Passeia pelas abas', 'Passeios', 'walk', 9,
    procedure(const ACast: TNecoCast; const H: TNecoActor; const C: TNecoEventCtx)
    begin
      // Passeia até um ponto das abas (às vezes mergulhando), faz alguma coisa lá e volta.
      if Random(3) = 0 then
        H.AddDive(C.Spot)
      else
        H.AddGoto(C.Spot, False);
      H.Add(Pick(['lookback', 'sway', 'pose', 'phone', 'crab', 'shubaba', 'kiai', 'dance2', 'salute',
        'catpunch', 'kicks']));
    end, []);
  Event('Cochilo numa aba', 'Passeios', 'nap', 4,
    procedure(const ACast: TNecoCast; const H: TNecoActor; const C: TNecoEventCtx)
    begin
      // Tira um cochilo em cima de uma aba.
      if Random(3) = 0 then
        H.AddDive(C.Spot)
      else
        H.AddGoto(C.Spot, False);
      H.Add('nap', 5000 + Random(6000));
      H.Add('getup');
    end, []);
  Event('Corre até a ponta', 'Passeios', 'run', 4,
    procedure(const ACast: TNecoCast; const H: TNecoActor; const C: TNecoEventCtx)
    begin
      // Corre até a ponta da faixa, grita e volta correndo.
      H.AddGoto(16, True);
      H.Add('kiai');
      H.AddGoto(ACast.SeatX, True);
    end, []);
  Event('Barrigada', 'Passeios', 'flop', 4,
    procedure(const ACast: TNecoCast; const H: TNecoActor; const C: TNecoEventCtx)
    begin
      H.AddGoto(C.Spot, True);
      H.Add('flop');
      H.Add('getup');
    end, []);

  // Especiais
  Event('Nyampsey Roll (tornado)', 'Golpes', 'roll', 3,
    procedure(const ACast: TNecoCast; const H: TNecoActor; const C: TNecoEventCtx)
    begin
      H.AddAttack('roll', C.Dir, 0, nil);
    end, []);
  Event('Labareda comprida', 'Golpes', 'fire2', 3,
    procedure(const ACast: TNecoCast; const H: TNecoActor; const C: TNecoEventCtx)
    begin
      H.AddAttack('fire2', C.Dir, 0, nil);
    end, []);
  Event('Cabeçona', 'Golpes', 'bigface', 3,
    procedure(const ACast: TNecoCast; const H: TNecoActor; const C: TNecoEventCtx)
    begin
      H.Add('bigface');
    end, []);
  Event('Rajada de patinhas', 'Golpes', 'kicks', 3,
    procedure(const ACast: TNecoCast; const H: TNecoActor; const C: TNecoEventCtx)
    begin
      H.AddAttack('kicks', C.Dir, 0, nil);
    end, []);
  Event('Mergulha no chão', 'Passeios', 'dive', 3,
    procedure(const ACast: TNecoCast; const H: TNecoActor; const C: TNecoEventCtx)
    begin
      // Mergulha e sai lá nas abas.
      H.AddDive(C.Spot);
      H.Add(Pick(['hooray', 'kiai', 'salute', 'lookback', 'point']));
    end, []);
  Event('Soco de gato', 'Golpes', 'catpunch', 3,
    procedure(const ACast: TNecoCast; const H: TNecoActor; const C: TNecoEventCtx)
    begin
      H.AddAttack('catpunch', C.Dir, 0, nil);
    end, []);

  // Invocações
  Event('Invoca: três Necos-foguete', 'Invocações', 'm_rocket', 4,
    procedure(const ACast: TNecoCast; const H: TNecoActor; const C: TNecoEventCtx)
    begin
      // "Chegou a vez de vocês!": três Necos saem rolando para as abas.
      H.AddAttack('summon', C.Dir, 180,
        procedure
        begin
          // Viram foguete e só param no fim das abas.
          ACast.Summon('m_rocket', C.X0 + C.Dir * 10 * C.Sc, C.Dir * 260, C.Dir, 0);
          ACast.Summon('m_rocket', C.X0 + C.Dir * 10 * C.Sc, C.Dir * 320, C.Dir, 180);
          ACast.Summon('m_rocket', C.X0 + C.Dir * 10 * C.Sc, C.Dir * 380, C.Dir, 360);
        end);
      H.Add('salute');
    end, []);
  Event('Invoca: reforço correndo', 'Invocações', 'm_run', 4,
    procedure(const ACast: TNecoCast; const H: TNecoActor; const C: TNecoEventCtx)
    begin
      // Liga pedindo reforço: uma fila de Necos passa correndo.
      H.AddAttack('phoneex', C.Dir, 450,
        procedure
        var
          I, N: Integer;
          From: Single;
        begin
          N := 3 + Random(3);
          // Vêm de trás dela (de fora da faixa) e atravessam tudo.
          if C.Dir < 0 then
            From := ACast.Width + 30
          else
            From := -30;
          for I := 0 to N - 1 do
            ACast.Summon('m_run', From, C.Dir * (230 + Random(80)), C.Dir, I * 260);
        end);
      H.Add('point');
    end, []);
  Event('Invoca: gato voador', 'Invocações', 'm_fly', 3,
    procedure(const ACast: TNecoCast; const H: TNecoActor; const C: TNecoEventCtx)
    begin
      H.AddAttack('callfly', C.Dir, 300,
        procedure
        begin
          ACast.Summon('m_fly', C.X0, C.Dir * 110, C.Dir, 0, 0, 16);
        end);
      H.Add('cheer');
    end, []);
  Event('Invoca: festa', 'Invocações', 'm_pop', 3,
    procedure(const ACast: TNecoCast; const H: TNecoActor; const C: TNecoEventCtx)
    begin
      // Duas Necos brotam do chão do lado dela e festejam juntas.
      H.AddAttack('kiai', C.Dir, 200,
        procedure
        begin
          ACast.Summon('m_pop', C.X0 + C.Dir * 34 * C.Sc, 0, -C.Dir, 0, 3400);
          ACast.Summon('m_pop', C.X0 + C.Dir * 64 * C.Sc, 0, -C.Dir, 250, 3200);
        end);
      H.Add('dance2');
    end, []);
  Event('Invoca: Neco Archetype: Earth', 'Invocações', 'm_earth', 2,
    procedure(const ACast: TNecoCast; const H: TNecoActor; const C: TNecoEventCtx)
    begin
      H.AddAttack('phoneex', C.Dir, 450,
        procedure
        begin
          // A Archetype: Earth chega e solta a coluna de luz.
          ACast.Summon('m_earth', C.X0 + C.Dir * 70 * C.Sc, 0, -C.Dir, 0);
        end);
      H.Add('salute');
      H.Add('hooray');
    end, []);
  Event('Invoca: pano-fantasma', 'Invocações', 'm_shadow', 2,
    procedure(const ACast: TNecoCast; const H: TNecoActor; const C: TNecoEventCtx)
    begin
      H.AddAttack('phoneex', C.Dir, 450,
        procedure
        var
          From: Single;
        begin
          if C.Dir < 0 then
            From := ACast.Width + 80
          else
            From := -80;
          ACast.Summon('m_shadow', From, C.Dir * 200, C.Dir, 0);
        end);
      H.Add('lookback');
    end, []);
  Event('Invoca: Neco gigante', 'Invocações', 'm_giant', 2,
    procedure(const ACast: TNecoCast; const H: TNecoActor; const C: TNecoEventCtx)
    begin
      H.Add('charge');
      H.AddAttack('kiai', C.Dir, 100,
        procedure
        begin
          ACast.Summon('m_giant', C.X0 + C.Dir * 70 * C.Sc, 0, -C.Dir, 0, 1600);
        end);
      H.Add('victory');
    end, []);
  Event('Invoca: trem de Necos', 'Invocações', 'm_fly', 3,
    procedure(const ACast: TNecoCast; const H: TNecoActor; const C: TNecoEventCtx)
    begin
      // Trem de Necos: três pulando atravessam a faixa inteira.
      H.AddAttack('summon', C.Dir, 180,
        procedure
        var
          From: Single;
        begin
          if C.Dir < 0 then
            From := ACast.Width + 30
          else
            From := -30;
          ACast.Summon('m_fly', From, C.Dir * 150, C.Dir, 0, 0, 14);
          ACast.Summon('m_fly', From, C.Dir * 150, C.Dir, 300, 0, 14);
          ACast.Summon('m_fly', From, C.Dir * 150, C.Dir, 600, 0, 14);
        end);
      H.Add('cheer');
    end, []);

  // Ações conjuntas
  Event('Dupla: chama uma amiga e cospe fogo nela', 'Juntas', 'fire', 3,
    procedure(const ACast: TNecoCast; const H: TNecoActor; const C: TNecoEventCtx)
    var
      G: TNecoActor;
    begin
      // Outra Neco chega correndo pela esquerda e avisa que chegou; a dona, que estava
      // esperando, vira e cospe fogo nela; a amiga comemora e vai embora correndo.
      G := ACast.Visit('aacc', -40, 1);
      if G = nil then
      begin
        H.Add('kiai');
        Exit;
      end;
      G.AddGoto(C.X0 - 90, True);
      G.AddCue('chegou');
      G.AddWait('fogo', 'pose', 1);
      G.Add('victory');
      G.AddLeave(True, -1);
      H.AddWait('chegou', '', -1);
      H.AddAttack('fire', -1, 0, nil);
      H.AddCue('fogo');
      H.Add('salute');
    end, ['aacc']);
  Event('Visita da Chaos: laser na Neco-Arc', 'Juntas', 'guard', 3,
    procedure(const ACast: TNecoCast; const H: TNecoActor; const C: TNecoEventCtx)
    var
      G: TNecoActor;
    begin
      // A Neco Chaos brota do chão ali perto e solta o laser; a dona se defende, mas sai
      // rodopiando mesmo assim. A Chaos ri e vai embora.
      G := ACast.Visit('chaos', Max(16, C.X0 - 120), 1);
      if G = nil then
      begin
        H.Add('guard');
        Exit;
      end;
      G.Add('diveout');
      G.AddCue('chegou');
      G.AddAttack('beam', 1, 500,
        procedure
        begin
          ACast.Cue('laser');
        end);
      G.Add('grin');
      G.AddLeave(False, -1);
      H.AddWait('chegou', '', -1, 15000);
      H.AddWait('laser', 'guard', -1);
      H.Add('blown');
      H.Add('getup');
      H.Add('kiai');
    end, ['chaos']);
  Event('Visita da Chaos: pula o cervo', 'Juntas', 'jump', 3,
    procedure(const ACast: TNecoCast; const H: TNecoActor; const C: TNecoEventCtx)
    var
      G: TNecoActor;
    begin
      // A Neco Chaos brota do chão e chama o cervo para cima da dona, que pula por cima
      // dele e comemora.
      G := ACast.Visit('chaos', Max(16, C.X0 - 150), 1);
      if G = nil then
      begin
        H.Add('jump');
        Exit;
      end;
      G.Add('diveout');
      G.AddCue('chegou');
      G.AddAttack('calldeer', 1, 200,
        procedure
        begin
          ACast.Summon('m_deer', C.X0 - 130 * C.Sc, 300, 1, 0, 0, 0, NecoFindCharacter('chaos'));
          ACast.Cue('cervo');
        end);
      G.Add('glare');
      G.AddLeave(True, -1);
      H.AddWait('chegou', '', -1, 15000);
      H.AddWait('cervo', '', -1);
      H.Add('jump');
      H.Add('cheer');
    end, ['chaos']);
end;

procedure TNecoArcAACC.DefineMenu;
begin
  MenuItem('Dançar', 'estrela',
    procedure(const ACast: TNecoCast; const H: TNecoActor; const C: TNecoEventCtx)
    begin
      if Random(2) = 0 then
        H.Add('dance')
      else
        H.Add('dance2');
    end);
  MenuItem('Cuspir fogo', 'estrela',
    procedure(const ACast: TNecoCast; const H: TNecoActor; const C: TNecoEventCtx)
    begin
      H.Add('fire');
    end);
  MenuItem('Raio dos olhos', 'estrela',
    procedure(const ACast: TNecoCast; const H: TNecoActor; const C: TNecoEventCtx)
    begin
      H.Add('charge');
      H.Add('beam');
    end);
  MenuItem('Comer caranguejo', 'estrela',
    procedure(const ACast: TNecoCast; const H: TNecoActor; const C: TNecoEventCtx)
    begin
      H.Add('crab');
    end);
  MenuItem('Tirar um cochilo', 'lua',
    procedure(const ACast: TNecoCast; const H: TNecoActor; const C: TNecoEventCtx)
    begin
      H.Add('nap', 8000);
      H.Add('getup');
    end);
end;

procedure TNecoArcAACC.DefineLabels;
const
  // nome, rótulo no catálogo, seção no painel da Neco
  CLabels: array[0..66, 0..2] of string = (
    ('idle', 'parada', 'Básicas'),
    ('hop', 'pulinhos (carregando)', 'Básicas'),
    ('sink', 'afunda no chão', 'Básicas'),
    ('emerge', 'brota do chão', 'Básicas'),
    ('slide', 'desliza', 'Diversão'),
    ('dash', 'borrão', 'Diversão'),
    ('shadow', 'gato-sombra', 'Diversão'),
    ('flip', 'cambalhota', 'Diversão'),
    ('dance', 'dancinha', 'Diversão'),
    ('turn', 'vira e faz pose', 'Básicas'),
    ('lazy', 'deitada', 'Básicas'),
    ('cheer', 'comemora', 'Reações'),
    ('taunt', 'ri', 'Reações'),
    ('stretcher', 'na maca', 'Diversão'),
    ('tumble', 'tombo', 'Diversão'),
    ('walk', 'anda', 'Básicas'),
    ('run', 'corre', 'Básicas'),
    ('ouch', 'tapa na cabeça', 'Reações'),
    ('ouch2', 'soco na barriga', 'Reações'),
    ('guard', 'se defende', 'Reações'),
    ('point', 'aponta', 'Reações'),
    ('punch', 'soco de gato', 'Golpes'),
    ('kick', 'chute', 'Golpes'),
    ('shubaba', 'socos rápidos', 'Golpes'),
    ('held', 'pendurada', 'Básicas'),
    ('blown', 'sai rodopiando', 'Básicas'),
    ('getup', 'levanta', 'Básicas'),
    ('victory', 'vitória', 'Reações'),
    ('dance2', 'dança do jogo', 'Diversão'),
    ('beam', 'laser', 'Golpes'),
    ('fire', 'cospe fogo', 'Golpes'),
    ('crab', 'caranguejo', 'Diversão'),
    ('phone', 'telefone', 'Diversão'),
    ('loaf', 'bolinha', 'Diversão'),
    ('loaf2', 'bolinha (longa)', 'Diversão'),
    ('sway', 'balança', 'Diversão'),
    ('pose', 'pose de luta', 'Diversão'),
    ('flop', 'barrigada', 'Golpes'),
    ('popup', 'brota (gato voador)', 'Diversão'),
    ('entrance', 'entrada', 'Diversão'),
    ('grab', 'agarra e arremessa', 'Golpes'),
    ('throw', 'arremesso no ar', 'Golpes'),
    ('jump', 'pulo', 'Básicas'),
    ('kiai', 'grito', 'Reações'),
    ('charge', 'junta energia', 'Reações'),
    ('salute', 'continência', 'Reações'),
    ('hooray', 'festeja e cai', 'Reações'),
    ('nap', 'dorme', 'Básicas'),
    ('lookback', 'olha para trás', 'Reações'),
    ('roll', 'Nyampsey Roll', 'Golpes'),
    ('fire2', 'labareda', 'Golpes'),
    ('bigface', 'cabeçona', 'Golpes'),
    ('kicks', 'rajada de patinhas', 'Golpes'),
    ('dive', 'mergulho', 'Básicas'),
    ('divein', 'mergulha (some)', 'Básicas'),
    ('diveout', 'sai do chão', 'Básicas'),
    ('catpunch', 'soco de gato 3', 'Golpes'),
    ('summon', 'chama as Necos', 'Invocações'),
    ('phoneex', 'telefone (reforço)', 'Invocações'),
    ('callfly', 'chama o gato voador', 'Invocações'),
    ('m_run', 'Neco invocada: correndo', 'Invocações'),
    ('m_rocket', 'Neco-foguete', 'Invocações'),
    ('m_fly', 'Neco invocada: pulando', 'Invocações'),
    ('m_pop', 'Neco invocada: brota e festeja', 'Invocações'),
    ('m_earth', 'Neco Archetype: Earth (luz)', 'Invocações'),
    ('m_shadow', 'pano-fantasma', 'Invocações'),
    ('m_giant', 'Neco gigante', 'Invocações'));
var
  I: Integer;
begin
  for I := Low(CLabels) to High(CLabels) do
    SetAnimLabel(CLabels[I, 0], CLabels[I, 1], CLabels[I, 2]);
end;

initialization
  NecoRegisterCharacter('aacc',
    function: TNecoCharacterBase
    begin
      Result := TNecoArcAACC.Create('aacc');
    end);

end.
