let q=s;q.air=true;q.noFloor=true;q.carTarget=true;q.keys=["PAD_RT"];
q.surface=vec3(0.0,30.0,4.0);q.normal=vec3(0.0,-1.0,0.0);
q.carPos=vec3(0.0,31.0,4.0);
for j in 0..3 {q.frame();}
if !q.live.linked || q.pin==() || q.pin.car!=55 {throw "car miss";}
// A low bumper moving away must tow on RT even without A.
let road=s;road.carTarget=true;road.keys=["PAD_RT"];
road.surface=vec3(0.0,22.0,-0.5);road.carPos=vec3(0.0,23.0,0.0);
road.normal=vec3(0.0,-1.0,0.0);
for j in 0..3 {road.frame();}
let parked=road;parked.keys.push("PAD_A");parked.frame();
if parked.hostV.y<1.0 || parked.hostV.z<=0.0 {throw "parked grapple";}
let slack=road;slack.carPos.y-=1.0;slack.frame();
if slack.towActive || abs(slack.hostV.y)>0.1 {throw "approaching vehicle pushed player";}
road.carPos.y+=0.35;road.frame();
if !road.towActive || road.hostV.y<13.9 || road.hostV.z<4.0 {throw ["ground tow",road.hostV];}
road.air=true;road.keys.push("PAD_A");
let initial=road.paid;
for j in 0..11 {road.carPos.y+=0.35;road.frame();}
if road.hostV.y<21.0 || road.paid>=initial-1.0 {throw ["relative winch",road.hostV,road.paid];}
road.keys=["PAD_RT"];road.carPos.y+=0.35;road.frame();
if !road.live.linked || road.live.motor || road.hostV.y<13.0 {throw "resume tow";}
let lost=q;lost.gone=true;lost.frame();
if lost.live.linked || !lost.gravityOn {throw "missing target";}
q.carPos.y+=0.25;q.frame();
if abs(q.live.anchor.y-30.25)>0.001 || q.hostV.y<8.0 {throw ["moving car",q.live.anchor,q.hostV];}
q.turn=true;q.frame();
if mag(diff(q.hook,plus(q.carPos,vec3(1.0,0.0,0.0))))>0.001 {throw "rotation";}
let v=q.live.v;q.keys=[];q.frame();
if q.live.linked || mag(diff(q.hostV,v))>0.001 {throw "world release";}
["vehicle attach, translation, rotation, removal, release"]
