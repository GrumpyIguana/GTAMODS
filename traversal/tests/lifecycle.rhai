let guard=s;
if guard.damageAllowed!=false {throw "protection missing";}
guard.keys=["F9"];guard.frame();
if !guard.damageAllowed {throw "protection release";}
guard.keys=[];guard.frame();guard.keys=["F9"];guard.frame();
if guard.damageAllowed {throw "protection toggle";}
guard.stop();if !guard.damageAllowed {throw "protection cleanup";}
let controls=s;controls.start();controls.keys=["PAD_RT"];controls.frame();
if controls.enabled || controls.fireBlocks!=0 {throw "weapon blocked at startup";}
controls.keys=["F6"];controls.frame();controls.keys=[];controls.frame();
if !controls.enabled || controls.fireBlocks!=0 {throw "idle weapon block";}
controls.keys=["PAD_RT"];controls.frame();
if controls.fireBlocks!=2 {throw "trigger not reserved";}
controls.keys=[];controls.frame();
if controls.fireBlocks!=2 {throw "weapon block persisted";}
let sw=s;sw.command=#{switchId:"one",mode:"on"};sw.start();sw.frame();
if !sw.enabled {throw "launcher on";}
sw.command=#{switchId:"two",mode:"off"};sw.time+=1.0;sw.frame();
if sw.enabled {throw "launcher off";}
for mode in ["fresh","reload","missing floor","away","online"] {
    let y=s;y.street=true;y.cold=mode!="reload";y.moves=0;y.online=mode=="online";
    y.pos=if mode=="away" {zero()} else {vec3(-22.12,-926.37,184.36)};
    y.surface=vec3(-114.54,-861.24,8.58);y.normal=vec3(0.0,0.0,1.0);
    y.hit=mode!="missing floor";y.command=#{switchId:"fresh",mode:"on"};
    y.start();for j in 0..40 {y.frame();}
    if mode=="fresh" {
        if y.moves!=1 || abs(y.pos.z-9.61)>0.001 {throw ["street",y.moves,y.pos];}
    } else if y.moves!=0 {throw ["unexpected spawn",mode];}
}
let runs=[];
for variant in ["stop","toggle","vehicle","RT","reload"] {
    let x=s;x.keys=["SPACE","SHIFT"];x.press=["F7"];
    for j in 0..28 {x.frame();}
    if !x.live.motor || !x.hud || x.gravityOn || x.writes==0 {throw "setup";}
    let v=if variant=="RT" {x.live.v} else {x.hostV};
    if variant=="vehicle" {x.car=true;x.frame();}
    else if variant=="toggle" {x.keys=["PAD_LEFT"];x.keys.push("PAD_RB");x.frame();}
    else if variant=="RT" {x.keys=[];x.frame();}
    else {x.time+=x.dt;x.stop();if variant=="reload" {x.start();}}
    if x.live.linked || x.owner!=() || !x.gravityOn || x.toggles!=2 || x.live.tension!=0.0 {throw ["cleanup",variant];}
    if variant!="vehicle" && x.hostV!=v {throw ["lost momentum",variant,x.hostV,v];}
    runs.push(variant);
}
for kind in ["left","right","both","F6"] {
    let q=s;q.start();q.frame();let k=["PAD_LEFT","PAD_RB"];
    if kind=="left" || kind=="right" {q.keys=[if kind=="left" {"PAD_LEFT"} else {"PAD_RB"}];q.frame();if q.enabled {throw "single";}}
    if kind=="F6" {k=["F6"];}
    q.keys=k;for j in 0..20 {q.frame();if !q.enabled {throw ["toggle",kind];}}
    q.keys=[];q.frame();q.keys=k;q.frame();if q.enabled {throw "off";}
}
for initial in [true,false] {
    let t=s;t.enabled=initial;t.time+=3.0;t.keys=[];t.frame();
    t.keys=["PAD_RB","PAD_LEFT"];
    for i in 0..50 {t.frame();}
    if !t.enabled || !t.chordDone {throw "resume hold";}
    t.keys=[];t.frame();t.time+=0.4;t.keys=["PAD_RB","PAD_LEFT"];t.frame();
    if t.enabled {throw "tap after recovery";}
}
let m=s;m.missing="0x5EF7C058F31248D7";m.start();m.keys=["PAD_RT"];m.frame();
if m.ready || !m.gravityOn || m.writes>0 {throw "unsupported";}
let x=s;x.occluded=true;x.keys=["PAD_RT","PAD_A"];
for i in 0..25 {x.frame();}
if x.live.linked || x.toggles>0 || x.writes>0 {throw "fake anchor";}
x.keys=["PAD_RT"];x.occluded=false;x.surface=vec3(0.0,0.0,20.0);x.normal=vec3(0.0,0.0,-1.0);
for i in 0..55 {x.frame();}
if !x.live.linked || x.live.motor || mag(x.live.v)>0.00001 || mag(x.pos)>0.00001 {throw ["hang",x.pos,x.live.v,x.live.linked];}
x.keys=["PAD_RT","PAD_A"];
for j in 0..21 {x.frame();}
let measured=mag(diff(x.pos,x.surface));
x.hostV=zero();x.keys=["PAD_RT"];x.frame();
if abs(x.live.length-measured)>0.0001 || !x.live.linked {throw ["unearned retraction",x.live.length,measured,x.paid,x.error,x.live.v,x.pos,x.live.motor];}
["lifecycle",runs,"RB and F6","invalid targets","blocked ratchet"]
