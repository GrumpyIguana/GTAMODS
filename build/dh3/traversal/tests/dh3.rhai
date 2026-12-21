let ctrl=s;ctrl.tumbling=true;ctrl.keys=["PAD_RT","PAD_A"];ctrl.frame();
if ctrl.live.linked || ctrl.lifecycle!="RECOVERING" {throw ["unsafe attachment",ctrl.lifecycle];}
ctrl.tumbling=false;
for j in 0..21 {ctrl.frame();}
if !ctrl.riding || !ctrl.live.linked || !ctrl.live.motor || ctrl.writes!=0 || ctrl.plays<1 {throw ["held input resume",ctrl.lifecycle,ctrl.rideReason,ctrl.live.linked,ctrl.plays];}
ctrl.keys=["PAD_RT"];ctrl.frame();
if !ctrl.live.linked || ctrl.live.motor {throw "A lock";}
ctrl.keys=[];ctrl.frame();
if ctrl.live.linked || ctrl.lifecycle!="RELEASED" || !ctrl.riding {throw "RT release";}
let stop=s;stop.tumbling=true;stop.keys=["PAD_RT"];stop.frame();stop.keys=[];stop.tumbling=false;
for j in 0..18 {stop.frame();}
if stop.live.linked || stop.dhIntent || stop.riding || stop.lifecycle!="READY" {throw "stale latch";}
let dmg=s;dmg.hp=200;
dmg.rideChip(1,vec3(0.0,89.3,0.0),zero(),1.0);
dmg.rideChip(1,vec3(0.0,95.0,0.0),vec3(0.0,90.0,0.0),1.1);
if dmg.hp!=200 {throw "soft contact damage";}
dmg.rideChip(1,vec3(0.0,95.0,0.0),zero(),1.2);
dmg.rideChip(1,vec3(0.0,95.0,0.0),zero(),1.3);
if dmg.hp!=199 || dmg.hitFlash<=1.2 {throw "impact chip";}
dmg.hp=100;dmg.rideChip(1,vec3(0.0,95.0,0.0),zero(),3.2);
if dmg.hp!=100 {throw "reserve";}
let ceiling=vec3(0.0,0.0,-1.0);let rise=vec3(4.0,5.0,6.0);
if classifyContact(ceiling,rise,true)!="ceiling" || wallSlide(rise,ceiling)!=vec3(4.0,5.0,0.0) {throw "ceiling";}
let incoming=vec3(IMPACT_V);
s.live=bodyState(zero(),incoming,s.cfg);
s.live.bindLine(vec3(0.0,0.0,60.0));s.owner=1;
if !s.rideTake(1) {throw "take";}
s.mockResult=2;
let b=s.live;b.p=scale(incoming,0.02);
s.rideMove(1,b,0.02,1.1);
if !s.riding || !s.live.linked || s.live.v.y< -0.001 || abs(s.live.v.x-incoming.x)>0.001 || s.live.p.y< -0.11 {throw ["impact",s.live.p,s.live.v];}
for i in 0..20 {
    s.probes=[];let b=s.live;b.v=vec3(5.0,-12.0,0.0);b.p=plus(b.p,scale(b.v,0.02));
    s.rideMove(1,b,0.02,1.2);
    if !s.riding || s.live.v.y!=0.0 || s.live.v.x!=5.0 {throw "slide";}
}
s.rideIntent(true);s.tumbling=true;s.rideTick(1,2.0);
if s.riding || s.lifecycle!="RECOVERING" || s.live.linked || !s.dhIntent {throw "ragdoll";}
s.rideIntent(false);if s.dhIntent {throw "RT cancel";}
s.rideIntent(true);s.tumbling=false;s.rideTick(1,2.3);s.rideTick(1,2.41);
if !s.rideVerified || !s.dhIntent || !s.rideAnim {throw "resume";}
s.live=bodyState(zero(),vec3(5.0,0.0,0.0),s.cfg);
if !s.rideTake(1) {throw "reacquire";}
s.mockResult=1;s.probes=[];
let b=s.live;b.p=vec3(0.1,0.0,0.0);
s.rideMove(1,b,0.02,2.6);
if s.ridePos!=zero() || s.dhSweep==() || !s.riding {throw "pending";}
s.mockResult=0;s.resumeSweep(1,2.62);
if s.ridePos!=b.p || s.probes.len()!=5 {throw "poll handles";}
s.mockResult= -1;b.p.x=0.2;s.rideMove(1,b,0.02,2.65);
if s.ridePos.x!=0.1 || !s.riding || s.dhSweep!=() {throw "invalid";}
s.mockResult=0;
for i in 0..100 {
    s.probes=[];s.owner=1;
    s.live.bindLine(plus(s.live.p,vec3(0.0,0.0,30.0)));
    if !s.rideTake(1) {throw "chain";}
    let b=s.live;b.advance(s.cfg,zero(),false,[],0.008);
    s.rideMove(1,b,0.008,3.0);let v=s.live.v;s.restore(true);
    if s.live.v!=v || !s.riding || !s.rideAnim || s.live.linked {throw ["release",i];}
}
s.rideRelease=0.0;s.dhReaction=0.0;
s.rideClips(4.0);s.mockPhase=0.12;s.rideClips(4.05);s.mockPhase=0.16;s.rideClips(4.1);
if !s.dhConfirmed || s.plays!=1 {throw "verify";}
s.playing=false;s.rideClips(4.4);s.playing=true;s.rideClips(4.5);
if s.plays!=2 || s.startPhase!=0.16 {throw ["interrupt",s.plays,s.startPhase];}
s.live.bindLine(plus(s.live.p,vec3(0.0,0.0,30.0)));
for i in 0..10 {s.live.motor=i%2==0;s.mockPhase+=0.01;s.rideClips(4.6+i.to_float()*0.03);}
if s.plays!=2 || s.stops!=0 {throw "flapping";}
s.loadedAnim=false;s.live.motor=true;s.rideClips(5.0);s.rideClips(5.1);
if s.plays!=2 || s.stops!=0 {throw "lost prior pose";}
s.loadedAnim=true;s.rideClips(5.2);if s.plays!=3 || s.dhConfirmed {throw "replacement";}
s.missingObject=true;s.carriedMock=false;s.rideTick(1,5.3);
if s.lifecycle!="REINITIALIZING" || s.rideVerified {throw "destroyed";}
s.missingObject=false;s.rideTick(1,5.8);
if !s.rideVerified || !s.rideTake(1) {throw "recreate";}
s.mockResult=2;s.mockN=vec3(0.0,0.0,1.0);s.probes=[];
let body=bodyState(s.ridePos,vec3(4.0,0.0,-9.0),s.cfg);body.p=plus(body.p,scale(body.v,0.04));
s.time=6.0;s.rideMove(1,body,0.04,6.0);
if s.riding || s.lifecycle!="LANDING" || s.live.v.x!=4.0 {throw "land";}
s.rideTick(1,6.6);if s.lifecycle!="READY" || !s.rideTake(1) {throw "landing recovery";}
s.time=6.7;s.retireRide("shutdown");
if s.riding || s.releases!=s.requests {throw ["leak",s.requests,s.releases];}
["DH3 PASS",100,21,"ceiling + chip damage","ragdoll cancel/recover","pending + invalid","animation retry + hysteresis","recreation + landing"]

