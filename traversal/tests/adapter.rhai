// A alone lifts on contact and accelerates without LT.
let normal=s;normal.keys=["PAD_RT","PAD_A"];
for i in 0..3 {normal.frame();}
if normal.hostV.z<17.0 || abs(normal.demand-16.0)>0.001 {throw ["base lift",normal.hostV,normal.demand];}
normal.air=true;
for i in 0..21 {normal.frame();}
if abs(normal.demand-20.0)>0.001 {throw "unboosted ramp";}
if normal.liftLeft<1.4 || normal.liftLeft>1.5 {throw "launch timer";}
let released=normal;released.keys=["PAD_RT"];released.frame();
if released.liftLeft!=0.0 || released.live.motor {throw "lift on release";}
released.keys.push("PAD_A");released.frame();
if released.liftLeft!=0.0 {throw "midair restart";}
for i in 0..60 {normal.frame();}
if normal.liftLeft>0.0 || normal.live.g.z!= -normal.cfg.gravity {throw "lift expiry";}
let low=s;low.keys=["PAD_RT","PAD_A"];low.surface=vec3(0.0,120.0,10.0);
low.normal=unit(scale(low.surface,-1.0));
for i in 0..3 {low.frame();}
if low.hostV.z<22.0 || low.hostV.y<4.0 || low.hostV.y>7.0 {throw ["shallow launch",low.hostV];}
// Reject every command for 400 ms, then let physics take ownership.
let stuck=s;stuck.keys=["PAD_RT","PAD_A"];stuck.surface=vec3(0.0,146.0,86.0);
stuck.normal=unit(scale(stuck.surface,-1.0));
for i in 0..3 {stuck.frame();}
let paid=stuck.paid;
for i in 0..16 {
    stuck.hostV=zero();stuck.frame();
    if stuck.hostV.z<21.0 || stuck.hostV.y>7.0 || mag(stuck.hostV)>24.1 || abs(stuck.paid-paid)>0.001 {throw ["lost lift",i,stuck.hostV];}
}
stuck.air=true;stuck.frame();
if stuck.launchUntil>0.0 || stuck.pos.z<0.50 || mag(stuck.hostV)>25.0 {throw "takeoff handoff";}
// Fixed full-speed reference runs.
s.cfg.poweredAcceleration=s.cfg.reelAcceleration;s.cfg.startReelSpeed=s.cfg.maximumReelSpeed;s.cfg.baseReelSpeed=s.cfg.maximumReelSpeed;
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
if abs(initial-locked-13.95)>0.001 || q.demand!=0.0 || mag(q.live.tangent)<1.0 ||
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
// First grounded command for equal slopes at two distances.
let lift=0.0;let demand=0.0;
for reach in [10.0,100.0] {
    let shot=s;shot.dt=1.0/60.0;shot.keys=["PAD_RT","PAD_A"];
    shot.surface=vec3(0.0,0.9*reach,0.4*reach);
    shot.normal=unit(scale(shot.surface,-1.0));
    for i in 0..3 {shot.frame();}
    if shot.hostV.z<=lift || shot.hostV.z<=shot.hostV.y || shot.hostV.y<=0.0 || shot.demand<=demand {throw ["distance lift",reach,shot.hostV,shot.demand];}
    lift=shot.hostV.z;demand=shot.demand;
}
// C: support changes in both directions while A stays down.
let g=s;g.dt=1.0/60.0;g.keys=["PAD_RT","PAD_A"];
for i in 0..3 {g.frame();}
if g.hostV.z<6.0 || dot(g.hostV,unit(g.surface))<11.9 {throw ["first frame lift",g.hostV];}
let running=s;running.dt=g.dt;running.hostV=vec3(0.0,5.0,0.0);running.running=true;
running.keys=["PAD_RT"];for i in 0..8 {running.frame();}
running.keys.push("PAD_A");running.frame();
if running.hostV.z<4.0 || running.hostV.y<5.0 {throw ["running takeoff",running.hostV];}
for i in 3..26 {g.frame();}
let before=g.demand;
g.air=true;g.frame();
if abs(before-g.cfg.maximumReelSpeed)>0.001 || g.demand<before || g.groundedDrive || g.attempt.before!=before || g.attempt.after!=g.demand {throw ["transition",before,g.demand];}
g.air=false;g.hostV.z=0.0;g.frame(); // grounded again after the landing impact
if !g.groundedDrive || g.demand<before || g.attempt.transitions!=1 {throw "support";}
g.air=true;for j in 0..12 {g.frame();}
if abs(g.demand-g.cfg.maximumReelSpeed)>0.0001 || g.attempt.transitions!=2 {throw "persistent";}
// D: discard a quarter second of motion. No debt or phantom release.
let r=s;r.dt=g.dt;r.keys=["PAD_RT","PAD_A"];r.surface=vec3(0.0,0.0,135.0);r.normal=vec3(0.0,0.0,-1.0);r.noFloor=true;
for j in 0..3 {r.frame();}
r.air=true;for j in 0..15 {
    let old=r.demand;r.hostV=zero();r.frame();
    if r.demand<old || abs(r.paid-135.0)>0.00001 || mag(r.hostV)>r.demand+0.1 {throw ["rejection",j,r.paid,r.demand,r.hostV];}
}
if r.demand<9.99 || mag(r.hostV)>r.cfg.reelAcceleration*r.dt+0.001 {throw ["stored launch",r.demand,r.hostV];}
let stop=r;stop.hostV=zero();stop.keys=[];stop.frame();
if mag(stop.hostV)>0.00001 {throw "phantom momentum";}
for i in 0..35 {
    let previous=r.paid;r.frame();
    if previous-r.paid>r.cfg.maximumReelSpeed*r.dt+0.00001 || r.paid>previous || r.demand>r.cfg.maximumReelSpeed {throw "debt";}
}
if r.paid>=134.0 {throw "restart";}
["rooftop, control, transition, rejection",initial,locked,before,r.paid,v]
