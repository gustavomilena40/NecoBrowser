unit Neco.Mascot.Char.Chaos;

{ Neco Chaos (MBAACC): a segunda personagem da Neco no NecoBrowser.

  Sprites e sons em NecoCHAOS.res, gerado por tools/neco_sprites.py (tabela em
  tools/necogen/personagens/chaos.py; o laser vem de tools/laser_pat_chaos.py). Aqui: que
  animação faz cada ação, o repertório de aparições (com as cenas junto da Neco-Arc), o menu e
  os rótulos do catálogo. }

interface

implementation

{$R NecoCHAOS.res}

uses
  System.SysUtils, System.Math, Neco.Mascot.Acts, Neco.Mascot.Actor, Neco.Mascot.Character;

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

function Pick(const AItems: array of string): string;
begin
  Result := AItems[Random(Length(AItems))];
end;

constructor TNecoChaos.Create(const AId: string);
begin
  inherited Create(AId);
  FDisplayName := 'Neco Chaos';
  WalkSpeed := 60;
  RunSpeed := 260;
  DefineActs;
  DefineEvents;
  DefineMenu;
  DefineLabels;
end;

procedure TNecoChaos.DefineActs;
begin
  Map(naIdle, ['idle']);
  Map(naLoading, ['hop']);
  Map(naLazy, ['lazy', 'nap', 'sulk']);
  Map(naWalk, ['walk']);
  Map(naRun, ['run']);
  Map(naHeld, ['held']);
  Map(naBlown, ['blown']);
  Map(naGetUp, ['getup']);
  Map(naDiveIn, ['divein']);
  Map(naDiveOut, ['diveout']);

  Map(naPoke1, ['ouch', 'grin', 'ouch2', 'glare', 'fight', 'dodge', 'jump']);
  Map(naPoke2, ['guard', 'shubaba', 'grin', 'ouch2', 'punch']);
  Map(naPoke3, ['glare', 'babaan']);
  Map(naCharge, ['charge']);
  Map(naRevenge, ['fire', 'beam', 'kick', 'jab', 'low', 'kicks', 'bigface', 'croc']);
  Map(naCaught, ['ouch']);
  Map(naDropped, ['fight', 'ouch2', 'glare']);
  Map(naCelebrate, ['cheer', 'cheer', 'victory', 'babaan']);

  Map(naGrab, ['grab']);
  Map(naThrow, ['throw']);
  // O corpo abre os olhos aos 333 ms e o feixe chega ao comprimento todo no 6º quadro do
  // efeito (333 + 5 x 33): é aí que acerta. Alcance do pé até a ponta, em px do sprite:
  // "alcance_px" do Sprites/mbaacc/laser_chaos/laser.json (tools/laser_pat_chaos.py).
  Map(naBeam, ['beam'], 500, 623);
  Map(naGuard, ['guard']);
  Map(naPunch, ['punch']);
  Map(naKick, ['kick']);
  Map(naTaunt, ['grin']);
  Map(naFlop, ['flop']);
  Map(naNap, ['nap']);
  Map(naSummon, ['calldeer'], 200);
  Map(naPoint, ['glare']);
  Map(naKiai, ['fight']);
  Map(naVictory, ['victory']);
  Map(naLookback, ['babaan']);
  Map(naGloat, ['grin', 'victory', 'babaan', 'fight']);
  // naPhone fica sem mapa: a Chaos não tem telefone (toca a parada no lugar).
  Map(naTurn, ['pose']);
  Map(naFlip, ['flip']);
  Map(naDance, ['buun']);
  Map(naAngry, ['fire', 'rampage', 'ouch2']);

  Map(naOffline, ['sulk']);
  Map(naNotFound, ['tumble']);
  Map(naShowcase, ['buun']);
  Map(naEmpty, ['idle']);
  Map(naEmptyLazy, ['lazy']);
  Map(naEmptyBookmarks, ['pose']);
  Map(naEmptyHistory, ['grin']);
  Map(naGameStand, ['idle']);
  Map(naGameRun, ['run']);
  Map(naGameJump, ['m_fly']);
  Map(naGameOver, ['blown']);
  Map(naGameBall, ['rampage']);
  Map(naRain, ['blown', 'm_fly', 'tumble']);
end;

procedure TNecoChaos.DefineEvents;
begin
  // A ordem é a do catálogo; o número é o peso no sorteio.
  Event('Passeia pelas abas', 'Passeios', 'walk', 9,
    procedure(const ACast: TNecoCast; const H: TNecoActor; const C: TNecoEventCtx)
    begin
      if Random(3) = 0 then
        H.AddDive(C.Spot)
      else
        H.AddGoto(C.Spot, False);
      H.Add(Pick(['shubaba', 'sway', 'pose', 'grin', 'rampage', 'buun', 'glare', 'babaan', 'cheer']));
    end, []);
  Event('Cochilo numa aba', 'Passeios', 'nap', 4,
    procedure(const ACast: TNecoCast; const H: TNecoActor; const C: TNecoEventCtx)
    begin
      H.AddGoto(C.Spot, False);
      H.Add(Pick(['nap', 'lazy']), 5000 + Random(6000));
      H.Add('getup');
    end, []);
  Event('Deita e desiste da vida', 'Passeios', 'sulk', 3,
    procedure(const ACast: TNecoCast; const H: TNecoActor; const C: TNecoEventCtx)
    begin
      // "Acho que vou morrer": deita no meio das abas e fica lá um tempo.
      H.AddGoto(C.Spot, False);
      H.Add('sulk', 4000 + Random(4000));
      H.Add('getup');
    end, []);
  Event('Corre até a ponta', 'Passeios', 'run', 4,
    procedure(const ACast: TNecoCast; const H: TNecoActor; const C: TNecoEventCtx)
    begin
      H.AddGoto(16, True);
      H.Add('fight');
      H.AddGoto(ACast.SeatX, True);
    end, []);
  Event('Cai de cara', 'Passeios', 'flop', 4,
    procedure(const ACast: TNecoCast; const H: TNecoActor; const C: TNecoEventCtx)
    begin
      H.AddGoto(C.Spot, True);
      H.Add('flop');
      H.Add('getup');
    end, []);
  Event('Mergulha no chão', 'Passeios', 'dive', 3,
    procedure(const ACast: TNecoCast; const H: TNecoActor; const C: TNecoEventCtx)
    begin
      H.AddDive(C.Spot);
      H.Add(Pick(['grin', 'babaan', 'victory', 'cheer']));
    end, []);
  Event('Entrada da luta', 'Passeios', 'entrance', 2,
    procedure(const ACast: TNecoCast; const H: TNecoActor; const C: TNecoEventCtx)
    begin
      H.Add('divein');
      H.Add('entrance');
    end, []);

  Event('Socos rápidos', 'Gestos e danças', 'shubaba', 5,
    procedure(const ACast: TNecoCast; const H: TNecoActor; const C: TNecoEventCtx)
    begin
      H.Add('shubaba');
    end, []);
  Event('Aviãozinho', 'Gestos e danças', 'buun', 5,
    procedure(const ACast: TNecoCast; const H: TNecoActor; const C: TNecoEventCtx)
    begin
      H.Add('buun');
    end, []);
  Event('Gato furioso', 'Gestos e danças', 'rampage', 4,
    procedure(const ACast: TNecoCast; const H: TNecoActor; const C: TNecoEventCtx)
    begin
      H.Add('rampage');
    end, []);
  Event('Balança', 'Gestos e danças', 'sway', 4,
    procedure(const ACast: TNecoCast; const H: TNecoActor; const C: TNecoEventCtx)
    begin
      H.Add('sway');
    end, []);
  Event('Pose de luta', 'Gestos e danças', 'pose', 4,
    procedure(const ACast: TNecoCast; const H: TNecoActor; const C: TNecoEventCtx)
    begin
      H.Add('pose');
    end, []);
  Event('Sorriso de canto', 'Gestos e danças', 'grin', 4,
    procedure(const ACast: TNecoCast; const H: TNecoActor; const C: TNecoEventCtx)
    begin
      H.Add('grin');
    end, []);
  Event('Braços para cima', 'Gestos e danças', 'cheer', 4,
    procedure(const ACast: TNecoCast; const H: TNecoActor; const C: TNecoEventCtx)
    begin
      H.Add('cheer');
    end, []);
  Event('Fight!', 'Gestos e danças', 'fight', 3,
    procedure(const ACast: TNecoCast; const H: TNecoActor; const C: TNecoEventCtx)
    begin
      H.Add('fight');
    end, []);
  Event('Pirueta para trás', 'Gestos e danças', 'flip', 4,
    procedure(const ACast: TNecoCast; const H: TNecoActor; const C: TNecoEventCtx)
    begin
      H.Add('flip');
    end, []);
  Event('Babaan!', 'Gestos e danças', 'babaan', 3,
    procedure(const ACast: TNecoCast; const H: TNecoActor; const C: TNecoEventCtx)
    begin
      H.Add('babaan');
    end, []);
  Event('Encara', 'Gestos e danças', 'glare', 3,
    procedure(const ACast: TNecoCast; const H: TNecoActor; const C: TNecoEventCtx)
    begin
      H.Add('glare');
    end, []);
  Event('Vitória', 'Gestos e danças', 'victory', 3,
    procedure(const ACast: TNecoCast; const H: TNecoActor; const C: TNecoEventCtx)
    begin
      H.Add('victory');
    end, []);

  Event('Laser dos olhos', 'Golpes', 'beam', 3,
    procedure(const ACast: TNecoCast; const H: TNecoActor; const C: TNecoEventCtx)
    begin
      H.AddAttack('beam', C.Dir, 0, nil);
    end, []);
  Event('Cospe fogo', 'Golpes', 'fire', 3,
    procedure(const ACast: TNecoCast; const H: TNecoActor; const C: TNecoEventCtx)
    begin
      H.AddAttack('fire', C.Dir, 0, nil);
    end, []);
  Event('Junta energia e ataca', 'Golpes', 'charge', 3,
    procedure(const ACast: TNecoCast; const H: TNecoActor; const C: TNecoEventCtx)
    begin
      H.Add('charge');
      H.AddAttack(Pick(['beam', 'fire', 'kick', 'low']), C.Dir, 0, nil);
    end, []);
  Event('Tentáculo', 'Golpes', 'jab', 3,
    procedure(const ACast: TNecoCast; const H: TNecoActor; const C: TNecoEventCtx)
    begin
      H.AddAttack('jab', C.Dir, 0, nil);
    end, []);
  Event('Fera de boca aberta', 'Golpes', 'kick', 3,
    procedure(const ACast: TNecoCast; const H: TNecoActor; const C: TNecoEventCtx)
    begin
      H.AddAttack('kick', C.Dir, 0, nil);
    end, []);
  Event('Tubarão do chão', 'Golpes', 'low', 3,
    procedure(const ACast: TNecoCast; const H: TNecoActor; const C: TNecoEventCtx)
    begin
      H.AddAttack('low', C.Dir, 0, nil);
    end, []);
  Event('Rajada de patadas', 'Golpes', 'kicks', 3,
    procedure(const ACast: TNecoCast; const H: TNecoActor; const C: TNecoEventCtx)
    begin
      H.AddAttack('kicks', C.Dir, 0, nil);
    end, []);
  Event('Shield bunker', 'Golpes', 'bigface', 3,
    procedure(const ACast: TNecoCast; const H: TNecoActor; const C: TNecoEventCtx)
    begin
      H.Add('bigface');
    end, []);
  Event('Crocodilo', 'Golpes', 'croc', 3,
    procedure(const ACast: TNecoCast; const H: TNecoActor; const C: TNecoEventCtx)
    begin
      H.AddAttack('croc', C.Dir, 0, nil);
    end, []);
  Event('Agarrão com os corvos', 'Golpes', 'grab', 3,
    procedure(const ACast: TNecoCast; const H: TNecoActor; const C: TNecoEventCtx)
    begin
      H.AddAttack('grab', C.Dir, 0, nil);
    end, []);

  // Invocações
  Event('Invoca: o cervo', 'Invocações', 'm_deer', 4,
    procedure(const ACast: TNecoCast; const H: TNecoActor; const C: TNecoEventCtx)
    begin
      // O cervo sai do lado dela e atravessa as abas a galope.
      H.AddAttack('calldeer', C.Dir, 200,
        procedure
        begin
          ACast.Summon('m_deer', C.X0 + C.Dir * 20 * C.Sc, C.Dir * 300, C.Dir, 0);
        end);
      H.Add('grin');
    end, []);
  Event('Invoca: bando de gatos', 'Invocações', 'm_horde', 3,
    procedure(const ACast: TNecoCast; const H: TNecoActor; const C: TNecoEventCtx)
    begin
      // Arc Drive: o bando de gatos e o desfile das feras passam por trás dela.
      H.AddAttack('adcall', C.Dir, 300,
        procedure
        var
          From: Single;
        begin
          if C.Dir < 0 then
            From := ACast.Width + 60
          else
            From := -60;
          ACast.Summon('m_horde', From, C.Dir * 240, C.Dir, 0);
          ACast.Summon('m_horde', From, C.Dir * 240, C.Dir, 500);
          ACast.Summon('m_horde2', From, C.Dir * 180, C.Dir, 900);
        end);
      H.Add('victory');
    end, []);
  Event('Invoca: Chaos gigante', 'Invocações', 'm_cat', 3,
    procedure(const ACast: TNecoCast; const H: TNecoActor; const C: TNecoEventCtx)
    begin
      H.AddAttack('catgen', C.Dir, 300,
        procedure
        begin
          ACast.Summon('m_cat', C.X0 + C.Dir * 70 * C.Sc, 0, -C.Dir, 0, 1600);
        end);
      H.Add('babaan');
    end, []);
  Event('Invoca: trem de Chaos', 'Invocações', 'm_fly', 3,
    procedure(const ACast: TNecoCast; const H: TNecoActor; const C: TNecoEventCtx)
    begin
      H.AddAttack('calldeer', C.Dir, 200,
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

  // Ações conjuntas com a Neco-Arc
  Event('Chaos e Neco-Arc: duelo de fogo', 'Juntas', 'fire', 3,
    procedure(const ACast: TNecoCast; const H: TNecoActor; const C: TNecoEventCtx)
    var
      G: TNecoActor;
    begin
      // A Neco-Arc brota do chão ali perto, chega correndo e faz pose de luta; a Chaos cospe
      // fogo nela, ela sai rodopiando, levanta e vai embora correndo.
      G := ACast.Visit('aacc', Max(16, C.X0 - 220), 1);
      if G = nil then
      begin
        H.AddAttack('fire', C.Dir, 0, nil);
        Exit;
      end;
      G.Add('diveout');
      G.AddGoto(C.X0 - 90, True);
      G.AddCue('chegou');
      G.AddWait('fogo', 'pose', 1);
      G.Add('blown');
      G.Add('getup');
      G.AddLeave(True, -1);
      H.AddWait('chegou', '', -1, 15000);
      H.AddAttack('fire', -1, 500,
        procedure
        begin
          ACast.Cue('fogo');
        end);
      H.Add('grin');
    end, ['aacc']);
  Event('Chaos e Neco-Arc: o cervo atropela', 'Juntas', 'm_deer', 3,
    procedure(const ACast: TNecoCast; const H: TNecoActor; const C: TNecoEventCtx)
    var
      G: TNecoActor;
    begin
      // A Neco-Arc brota do chão perto dela; a Chaos chama o cervo, que passa por cima dela.
      G := ACast.Visit('aacc', Max(16, C.X0 - 160), 1);
      if G = nil then
      begin
        H.Add('calldeer');
        Exit;
      end;
      G.Add('diveout');
      G.AddCue('chegou');
      G.AddWait('cervo', 'idle', 1);
      G.Add('blown');
      G.Add('getup');
      G.Add('kiai');
      G.AddLeave(False, -1);
      H.AddWait('chegou', '', -1, 15000);
      H.AddAttack('calldeer', -1, 200,
        procedure
        begin
          ACast.Summon('m_deer', C.X0 - 20 * C.Sc, -300, -1, 0);
        end);
      H.AddCue('cervo');
      H.Add('grin');
    end, ['aacc']);
  Event('Chaos e Neco-Arc: dançam juntas', 'Juntas', 'buun', 3,
    procedure(const ACast: TNecoCast; const H: TNecoActor; const C: TNecoEventCtx)
    var
      G: TNecoActor;
    begin
      // A Neco-Arc brota do chão e chega correndo; quando ela para do lado, as duas dançam ao
      // mesmo tempo.
      G := ACast.Visit('aacc', Max(16, C.X0 - 220), 1);
      if G = nil then
      begin
        H.Add('buun');
        Exit;
      end;
      G.Add('diveout');
      G.AddGoto(C.X0 - 70, True);
      G.AddCue('chegou');
      G.AddWait('dança', '', 1);
      G.Add('dance2');
      G.Add('salute');
      G.AddLeave(False, -1);
      H.AddWait('chegou', '', -1, 15000);
      H.AddCue('dança');
      H.Add('buun');
      H.Add('cheer');
    end, ['aacc']);
end;

procedure TNecoChaos.DefineMenu;
begin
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
  MenuItem('Chamar o cervo', 'estrela',
    procedure(const ACast: TNecoCast; const H: TNecoActor; const C: TNecoEventCtx)
    begin
      H.AddAttack('calldeer', C.Dir, 200,
        procedure
        begin
          ACast.Summon('m_deer', C.X0 + C.Dir * 20 * C.Sc, C.Dir * 300, C.Dir, 0);
        end);
    end);
  MenuItem('Dançar', 'estrela',
    procedure(const ACast: TNecoCast; const H: TNecoActor; const C: TNecoEventCtx)
    begin
      H.Add(Pick(['buun', 'shubaba', 'sway']));
    end);
  MenuItem('Tirar um cochilo', 'lua',
    procedure(const ACast: TNecoCast; const H: TNecoActor; const C: TNecoEventCtx)
    begin
      H.Add('lazy', 8000);
      H.Add('getup');
    end);
end;

procedure TNecoChaos.DefineLabels;
const
  // nome, rótulo no catálogo, seção no painel da Neco
  CLabels: array[0..52, 0..2] of string = (
    ('idle', 'parada', 'Básicas'),
    ('hop', 'balança sem parar (carregando)', 'Básicas'),
    ('walk', 'anda', 'Básicas'),
    ('run', 'corre', 'Básicas'),
    ('held', 'tremendo (pendurada)', 'Básicas'),
    ('blown', 'cai de costas', 'Básicas'),
    ('getup', 'levanta', 'Básicas'),
    ('jump', 'pulo', 'Básicas'),
    ('nap', 'agachada', 'Básicas'),
    ('lazy', 'deitada de bruços', 'Básicas'),
    ('sulk', 'acho que vou morrer', 'Diversão'),
    ('dive', 'mergulho', 'Básicas'),
    ('divein', 'mergulha (some)', 'Básicas'),
    ('diveout', 'sai do chão', 'Básicas'),
    ('flip', 'pirueta para trás', 'Diversão'),
    ('dodge', 'esquiva', 'Reações'),
    ('tumble', 'tombo', 'Diversão'),
    ('ouch', 'tapa na cabeça', 'Reações'),
    ('ouch2', 'soco na barriga', 'Reações'),
    ('guard', 'se defende', 'Reações'),
    ('victory', 'vitória', 'Reações'),
    ('grin', 'sorriso de canto', 'Reações'),
    ('fight', 'Fight!', 'Reações'),
    ('charge', 'junta energia', 'Reações'),
    ('glare', 'encara', 'Reações'),
    ('babaan', 'babaan!', 'Reações'),
    ('entrance', 'entrada', 'Diversão'),
    ('punch', 'soco', 'Golpes'),
    ('jab', 'tentáculo', 'Golpes'),
    ('kick', 'fera de boca aberta', 'Golpes'),
    ('low', 'tubarão do chão', 'Golpes'),
    ('beam', 'laser', 'Golpes'),
    ('fire', 'cospe fogo', 'Golpes'),
    ('bigface', 'shield bunker', 'Golpes'),
    ('kicks', 'rajada de patadas', 'Golpes'),
    ('grab', 'agarrão com os corvos', 'Golpes'),
    ('throw', 'arremesso no ar', 'Golpes'),
    ('flop', 'cai de cara', 'Golpes'),
    ('croc', 'crocodilo', 'Golpes'),
    ('shubaba', 'socos rápidos', 'Diversão'),
    ('buun', 'aviãozinho', 'Diversão'),
    ('rampage', 'gato furioso', 'Diversão'),
    ('sway', 'balança', 'Diversão'),
    ('pose', 'pose de luta', 'Diversão'),
    ('cheer', 'braços para cima', 'Reações'),
    ('calldeer', 'chama o cervo', 'Invocações'),
    ('catgen', 'chama a gigante', 'Invocações'),
    ('adcall', 'chamada do Arc Drive', 'Invocações'),
    ('m_deer', 'o cervo', 'Invocações'),
    ('m_horde', 'bando de gatos', 'Invocações'),
    ('m_horde2', 'desfile das feras', 'Invocações'),
    ('m_cat', 'Chaos gigante', 'Invocações'),
    ('m_fly', 'Chaos pulando', 'Invocações'));
var
  I: Integer;
begin
  for I := Low(CLabels) to High(CLabels) do
    SetAnimLabel(CLabels[I, 0], CLabels[I, 1], CLabels[I, 2]);
end;

initialization
  NecoRegisterCharacter('chaos',
    function: TNecoCharacterBase
    begin
      Result := TNecoChaos.Create('chaos');
    end);

end.
