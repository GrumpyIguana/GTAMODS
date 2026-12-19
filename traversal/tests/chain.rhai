let s1=s;s1.hostV=vec3(10.0,0.0,0.0);s1.air=true;
s1.pos=vec3(0.0,0.0,90.0);s1.hostV.z= -28.0;
s1.surface=vec3(0.0,40.0,112.0);
s1.keys=["PAD_RT"];s1.frame();s1.frame();s1.frame();
if !s1.live.linked || s1.live.v.x<8.0 || s1.live.v.y<7.0 || s1.live.v.z>=0.0 {throw ["fall transfer",s1.live.v];}
let a=s1;let b=s1;b.press=["PAD_DOWN"];b.keys=["PAD_RT","PAD_RB"];
for i in 0..32 {
    b.angle+=0.21;b.heading+=0.11;
    if i>0 {b.keys=["PAD_RT"];}
    if i==5 {b.keys.push("PAD_A");a.keys.push("PAD_A");}
    if i>5 && i<22 {b.keys.push("PAD_A");}
    if i==22 {a.keys=["PAD_RT"];}
    a.frame();b.frame();
    if a.live.v!=b.live.v || a.live.p!=b.live.p || a.live.length!=b.live.length || a.hand!=b.hand {throw ["camera or HUD motion",i];}
}
if !b.hud {throw "controller debug";}
// E: a second catch must inherit the ballistic release, including
// lateral movement faster than the powered retraction speed.
let vel=a.live.v;
if mag(vel)<=a.cfg.maximumReelSpeed {throw "tangent clipped";}a.keys=[];a.frame();
if a.hostV!=vel {throw "release";}
a.keys=["PAD_RT"];a.surface=plus(a.pos,vec3(10.0,58.0,75.0));
for j in 0..3 {a.frame();}
if !a.live.linked || a.toggles!=3 {throw "recatch";}
let expected=plus(vel,scale(a.live.g,3.0*a.dt));
if mag(diff(a.incoming,expected))>1.0e-7 {throw ["continuity",a.incoming,expected];}
let run=s;run.hostV=vec3(9.0,0.0,0.0);run.keys=["PAD_RT"];
for i in 0..3 {run.frame();}
if !run.live.linked || mag(diff(run.incoming,vec3(9.0,0.0,0.0)))>0.00001 || run.live.motor {throw "run";}
["fall, camera isolation, debug, recast and running",vel,a.incoming]
