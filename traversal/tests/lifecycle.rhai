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
