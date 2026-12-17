unit Neco.Mascot.WebRain;

{ Necos caindo por cima da página: um script injetado no motor da aba. Cada Neco é uma div
  com a folha de fundo; o script anda os passos com o tempo de cada um, como o TNecoPlayer,
  e faz a queda. Não recebe clique e some sozinho. As animações são as da ação naRain da
  personagem. }

interface

uses
  Neco.Mascot.Acts;

/// Script que faz ACount Necos da personagem AChar caírem pela página ('' se ela não tem
/// animação para a chuva).
function NecoRainScript(AChar: TNecoCharacterBase; ACount: Integer): string;

implementation

uses
  System.SysUtils, System.Classes, System.Math, System.NetEncoding, Neco.Mascot.Anim;

function NecoRainScript(AChar: TNecoCharacterBase; ACount: Integer): string;
var
  Parts: TStringList;
  A: TNecoAnim;
  Bytes: TBytes;
  B64: TBase64Encoding;
  I: Integer;
  Name, Steps, Ms: string;
begin
  Result := '';
  if AChar = nil then
    Exit;
  Parts := TStringList.Create;
  B64 := TBase64Encoding.Create(0);
  try
    for Name in AChar.Act(naRain).Anims do
    begin
      A := AChar.Anim(Name);
      if (A = nil) or (A.Sheet = nil) then
        Continue;
      Bytes := AChar.Lib.ResourceBytes(A.ResName);
      if Length(Bytes) = 0 then
        Continue;
      Steps := '';
      Ms := '';
      for I := 0 to High(A.Steps) do
      begin
        if I > 0 then
        begin
          Steps := Steps + ',';
          Ms := Ms + ',';
        end;
        Steps := Steps + IntToStr(A.Steps[I]);
        Ms := Ms + IntToStr(A.StepMs[I]);
      end;
      Parts.Add(Format('{u:"data:image/png;base64,%s",w:%d,h:%d,c:%d,sw:%d,sh:%d,st:[%s],ms:[%s]}',
        [B64.EncodeBytesToString(Bytes), A.W, A.H, A.Cols, A.Sheet.Width, A.Sheet.Height,
        Steps, Ms]));
    end;
    if Parts.Count = 0 then
      Exit;
    Result := '(function(){var S=[' + string.Join(',', Parts.ToStringArray) + '];' +
      'var N=' + IntToStr(EnsureRange(ACount, 1, 30)) + ',K=2;' +
      'var host=document.createElement("div");' +
      'host.style.cssText="position:fixed;left:0;top:0;width:100vw;height:100vh;' +
        'pointer-events:none;z-index:2147483647;overflow:hidden";' +
      '(document.body||document.documentElement).appendChild(host);' +
      'var vw=innerWidth,vh=innerHeight,L=[];' +
      'for(var i=0;i<N;i++){var a=S[Math.floor(Math.random()*S.length)];' +
        'var d=document.createElement("div");' +
        'd.style.cssText="position:absolute;left:0;top:0;width:"+a.w*K+"px;height:"+a.h*K+' +
          '"px;background-image:url("+a.u+");background-size:"+a.sw*K+"px "+a.sh*K+' +
          '"px;background-repeat:no-repeat;image-rendering:pixelated;will-change:transform";' +
        'host.appendChild(d);' +
        'L.push({d:d,a:a,x:Math.random()*(vw-a.w*K),y:-a.h*K,v:110+Math.random()*150,' +
          'w:Math.random()*6.28,f:Math.random()<0.5?-1:1,t:-Math.random()*2500,k:0,m:0});}' +
      'var last=performance.now();' +
      'function tick(now){var dt=Math.min(100,now-last);last=now;var vivos=0;' +
        'for(var j=0;j<L.length;j++){var n=L[j];if(n.y>vh){continue;}vivos++;n.t+=dt;' +
          'if(n.t<0){n.d.style.display="none";continue;}n.d.style.display="";' +
          'n.y+=n.v*dt/1000;n.w+=dt/400;n.m+=dt;' +
          'while(n.m>=n.a.ms[n.k]){n.m-=n.a.ms[n.k];n.k=(n.k+1)%n.a.st.length;}' +
          'var c=n.a.st[n.k];' +
          'if(c<0){n.d.style.visibility="hidden";}else{n.d.style.visibility="";' +
            'n.d.style.backgroundPosition=(-(c%n.a.c)*(n.a.w+2)*K)+"px "+' +
              '(-Math.floor(c/n.a.c)*(n.a.h+2)*K)+"px";}' +
          'n.d.style.transform="translate("+(n.x+Math.sin(n.w)*30)+"px,"+n.y+"px) scaleX("+n.f+")";}' +
        'if(vivos>0)requestAnimationFrame(tick);else host.remove();}' +
      'requestAnimationFrame(tick);})();';
  finally
    B64.Free;
    Parts.Free;
  end;
end;

end.
