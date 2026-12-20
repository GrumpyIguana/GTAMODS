let tap=s;tap.keys=["PAD_RB"];tap.blasts=0;tap.frame();tap.keys=[];
if tap.cast!="WINDUP" {throw ["wind",tap.cast,tap.castSlot];}
for i in 0..10 {tap.frame();}
if tap.castSlot!=4 || tap.cast!="FORMING" || tap.lit!=true {throw ["form",tap.cast];}
let move=tap;move.hostV=vec3(4.0,0.0,0.0);
for i in 0..18 {
    move.frame();if move.cast=="RELEASE" {break;}
}
if move.suns.len()!=1 {throw ["tap",move.cast];}
let shot=move.suns[0];
if abs(mag(shot.v)-45.0)>0.001 || mag(diff(shot.p,plus(move.pos,vec3(0.16,0.55,0.47))))>0.001 || mag(move.hostV)<3.9 {throw "moving origin";}
let miss=move;miss.noImpact=true;miss.cfg.solarLife=0.10;
for i in 0..6 {miss.frame();}
if miss.suns.len()>0 || miss.blasts!=0 {throw "expiry";}
move.frame();if move.blasts!=1 || move.power!=3.0 || move.cast!="RECOVERY" || move.sweepRadius!=0.18 {throw "blast";}
for i in 0..35 {move.frame();}
if move.cast!="IDLE" || move.bursts.len()!=0 {throw "cleanup";}
let hold=s;hold.blasts=0;hold.keys=["PAD_RB"];
for i in 0..84 {hold.frame();}
if hold.cast!="CHARGING" || hold.charge!=1.0 || hold.suns.len()!=0 {throw "held";}
hold.keys=[];hold.angle=1.3;
for i in 0..10 {hold.frame();if hold.cast=="RELEASE" {break;}}
if abs(mag(hold.suns[0].v)-75.0)>0.001 || mag(cross(unit(hold.suns[0].v),diff(hold.crossPoint,hold.suns[0].p)))>0.001 {throw "speed or aim";}
hold.frame();if hold.sweepRadius!=0.50 || hold.power!=7.5 {throw "charged hit";}
let q=s;q.air=true;q.noFloor=true;q.keys=["PAD_RT"];q.blasts=0;
for i in 0..6 {q.frame();}
q.keys.push("PAD_RB");q.tumbling=true;
for i in 0..21 {q.frame();}
if !q.live.linked || q.castSlot+q.lead!=7 {throw ["grip",q.castSlot,q.lead];}
q.keys=["PAD_RT"];for i in 0..11 {q.frame();}
if !q.live.linked || q.blasts!=1 {throw "swing release";}
let chord=s;chord.keys=["PAD_RB"];chord.frame();chord.keys.push("PAD_RIGHT");chord.frame();chord.keys=[];
for i in 0..29 {chord.frame();}
if chord.cast!="IDLE" || chord.suns.len()!=0 || chord.lit==true {throw "chord";}
let old=s;old.press=["F10"];old.frame();if old.cfg.solarShot {throw "rollback";}
let delayed=move;delayed.suns=[shot];delayed.suns[0].id=83;
delayed.suns[0].tip=plus(shot.p,scale(shot.v,0.025));delayed.blasts=0;
delayed.frame();if delayed.suns.len()!=1 || mag(diff(delayed.suns[0].p,shot.p))>0.00001 {throw "pending sweep advanced";}
delayed.readyHit=true;delayed.frame();if delayed.blasts!=1 || delayed.suns.len()!=0 {throw "pending hit lost";}
["solar",move.power,hold.power,hold.sweepRadius,q.blasts]
