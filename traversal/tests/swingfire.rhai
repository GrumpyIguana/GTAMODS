let ground=s;ground.shots=0;ground.gunId=123;ground.armed=true;
ground.keys=["PAD_RB"];ground.frame();let target=ground.crossPoint;
ground.keys=[];ground.angle=1.2;ground.frame();
if ground.shots!=1 || mag(cross(diff(target,ground.shotStart),ground.shotDir))>0.0001 {throw "ground reticle";}
let q=s;q.air=true;q.noFloor=true;q.armed=true;q.gunId=123;q.shots=0;
q.keys=["PAD_RT"];for j in 0..5 {q.frame();}
if !q.live.linked || q.shots!=0 {throw "RT only";}
let launcher=q;launcher.tumbling=true;launcher.gun=0;
launcher.gunId=1897255226;launcher.weaponFlag=2;
launcher.keys.push("PAD_RB");launcher.frame();launcher.keys=["PAD_RT"];launcher.frame();
if launcher.shots!=0 || launcher.rounds.len()!=1 || !launcher.live.linked || launcher.gun!=launcher.gunId {throw "launcher rejected";}
launcher.blasts=0;launcher.noImpact=true;launcher.frame();
if launcher.blasts!=0 || launcher.rounds.len()!=1 {throw "premature impact";}
let free=launcher;free.keys=[];free.frame();free.noImpact=false;free.frame();
if free.blasts!=1 || free.live.linked {throw "detach lost projectile";}
launcher.noImpact=false;launcher.frame();launcher.frame();
if launcher.blasts!=1 || launcher.rounds.len()!=0 || !launcher.live.linked {throw "launcher collision";}
let melee=q;melee.weaponFlag=1;if melee.captureGun(player())!=0 {throw "melee accepted";}
let chord=q;chord.keys.push("PAD_RB");chord.frame();chord.keys.push("PAD_RIGHT");
for j in 0..10 {chord.frame();}
if chord.shots!=0 {throw "shortcut fired";}
let tap=q;tap.keys.push("PAD_RB");tap.frame();tap.keys=["PAD_RT"];tap.frame();
if tap.shots!=1 || mag(cross(diff(tap.crossPoint,tap.shotStart),tap.shotDir))>0.0001 {throw "tap";}
q.tumbling=true;q.armed=false;q.keys.push("PAD_A");let control=q;q.keys.push("PAD_RB");
for j in 0..24 {q.frame();control.frame();}
if q.shots<3 || q.shots>5 || q.live.v!=control.live.v || q.paid!=control.paid {throw ["burst",q.shots];}
let count=q.shots;q.keys=["PAD_RB"];for j in 0..10 {q.frame();}
if q.shots<=count || q.live.linked {throw "freefall burst";}
let simultaneous=control;simultaneous.keys=["PAD_RB"];simultaneous.frame();
simultaneous.keys=[];simultaneous.frame();
if simultaneous.shots!=1 || simultaneous.live.linked {throw "fire on detach";}
["tap, hold, shortcut, ragdoll, detach",count]
