// A/B: rewind three mock callbacks so the RT hit occurs at the rooftop state.
let q=s;q.dt=1.0/60.0;q.air=true;q.noFloor=true;q.keys=["PAD_RT"];
let start=vec3(0.0,0.0,100.0);let incoming=vec3(0.0,5.0,-10.0);
q.surface=vec3(0.0,30.0,125.0);q.normal=unit(diff(start,q.surface));
q.pos=ballistic(start,incoming,q.live.g,-3.0*q.dt);
q.hostV=diff(incoming,scale(q.live.g,3.0*q.dt));
for j in 0..3 {q.frame();}
if !q.live.linked || mag(diff(q.pos,start))>0.00001 || mag(diff(q.incoming,incoming))>0.00001 || mag(q.live.tangent)<10.0 {throw ["catch",q.incoming,q.pos];}
for j in 1..18 {q.frame();}
let passive=q;let initial=q.paid;q.keys.push("PAD_A");
for j in 0..60 {
    q.frame();passive.frame();
    if q.groundedDrive || q.live.motorForce>q.cfg.mass*q.cfg.reelAcceleration+0.001 {throw "air motor";}
}
q.keys=["PAD_RT"];q.frame();passive.frame();
let locked=q.paid;
if abs(initial-locked-8.4)>0.001 || q.demand!=0.0 || mag(q.live.tangent)<1.0 ||
    mag(diff(q.pos,q.surface))>=mag(diff(passive.pos,q.surface)) || mag(diff(q.pos,passive.pos))<1.0 {throw ["powered",initial,locked,passive.paid];}
for j in 1..120 {
    q.frame();passive.frame();
    if !q.live.linked || abs(q.paid-locked)>0.00001 || q.live.motor {throw "lock";}
}
if passive.paid<=locked || mag(diff(q.pos,passive.pos))<1.0 {throw "control";}
let repull=q;repull.keys.push("PAD_A");for i in 0..12 {repull.frame();}
if repull.paid>=locked {throw "second pull";}
let v=q.live.v;q.keys=[];q.frame();
if q.live.linked || !q.gravityOn || mag(diff(q.hostV,v))>0.0001 {throw ["handoff",q.hostV,v];}
let exitPos=q.pos;
for j in 0..12 {q.frame();}
if mag(diff(q.pos,ballistic(exitPos,v,q.live.g,0.2)))>0.0001 {throw "flight";}
// C: support changes in both directions while A stays down.
let g=s;g.dt=1.0/60.0;g.keys=["PAD_RT","PAD_A"];
for i in 0..26 {g.frame();}
let before=g.demand;
g.air=true;g.frame();
if abs(before-8.0)>0.001 || g.demand<=before || g.groundedDrive || g.attempt.before!=before || g.attempt.after!=g.demand {throw ["transition",before,g.demand];}
g.air=false;g.frame();
if !g.groundedDrive || g.demand<before || g.attempt.transitions!=1 {throw "support";}
g.air=true;for j in 0..12 {g.frame();}
if abs(g.demand-12.0)>0.0001 || g.attempt.transitions!=2 {throw "persistent";}
// D: discard a quarter second of motion. No debt or phantom release.
let r=s;r.dt=g.dt;r.keys=["PAD_RT","PAD_A"];r.surface=vec3(0.0,0.0,135.0);r.normal=vec3(0.0,0.0,-1.0);r.noFloor=true;
for j in 0..3 {r.frame();}
r.air=true;for j in 0..15 {
    let old=r.demand;r.hostV=zero();r.frame();
    if r.demand<old || abs(r.paid-135.0)>0.00001 || mag(r.hostV)>r.demand+0.1 {throw ["rejection",j,r.paid,r.demand,r.hostV];}
}
if r.demand<4.99 || mag(r.hostV)>r.cfg.reelAcceleration*r.dt+0.001 {throw ["stored launch",r.demand,r.hostV];}
let stop=r;stop.hostV=zero();stop.keys=[];stop.frame();
if mag(stop.hostV)>0.00001 {throw "phantom momentum";}
for i in 0..35 {
    let previous=r.paid;r.frame();
    if previous-r.paid>12.0*r.dt+0.00001 || r.paid>previous || r.demand>12.0 {throw "debt";}
}
if r.paid>=134.0 {throw "restart";}
["rooftop, control, transition, rejection",initial,locked,before,r.paid,v]
