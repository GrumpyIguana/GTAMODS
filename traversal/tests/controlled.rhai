// No automatic change to the mock's air or ragdoll flags. A prevention
// request is never taken as proof that a native transition succeeded.
let a=s;let b=s;
a.keys=["PAD_RT","PAD_A"];b.keys=a.keys;b.press=["F5"];
for i in 0..3 {a.frame();b.frame();}
if !b.experimental || b.rag!=false || b.guardPed28!=1 || b.controlPose!="departure" {throw "pre-lift guard";}
if b.hostV!=a.hostV || b.hostV.z<17.0 {throw "lost drive";}
a.air=true;b.air=true;
for i in 0..10 {
    if i==2 {a.keys.push("PAD_LT");b.keys=a.keys;a.pressureInput=0.75;b.pressureInput=0.75;}
    a.frame();b.frame();
    if a.pos!=b.pos || a.hostV!=b.hostV || a.paid!=b.paid {throw "P28 altered motor";}
}
if b.controlPose!="retract" || b.trackingError>0.01 || b.travelDelta.z<=0.0 {throw ["command comparison",b.trackingError];}
let impact=b;impact.mockCollision=true;impact.hostV=zero();impact.frame();
if impact.bypass!="impact" || impact.rag!=true || !impact.live.linked {throw "impact handoff";}
let stopped=b;
for j in 0..14 {stopped.hostV=zero();stopped.frame();}
if stopped.bypass!="blocked" || stopped.rag!=true || !stopped.live.linked {throw ["stall recovery",stopped.bypass,stopped.rag,stopped.live.linked,stopped.missTime,stopped.hostV];}
a.keys=["PAD_RT"];b.keys=a.keys;a.frame();b.frame();
if b.live.motor || !b.live.linked || a.hostV!=b.hostV {throw "A release";}
a.keys=[];b.keys=[];a.frame();b.frame();
if b.live.linked || b.guardPed28!=1 || b.braceChanges!=1 || !b.gravityOn || a.hostV!=b.hostV {throw "handoff";}
let land=b;land.air=false;for j in 0..9 {land.frame();}
if land.guardPed28!=() || land.rag!=true || land.braceChanges!=2 {throw "landing cleanup";}
b.keys=["PAD_RT"];for j in 0..5 {b.frame();}
if !b.live.linked || b.braceChanges!=1 {throw "chain gap";}
b.press=["F4"];b.frame();
if b.experimental || !b.brace || b.guardPed28!=() || b.braceChanges!=1 {throw "mode handoff";}
b.keys=[];b.frame();if b.rag!=true {throw "legacy cleanup";}
let jam=s;jam.keys=["PAD_RT","PAD_A"];jam.press=["F5"];
for i in 0..22 {jam.hostV=zero();jam.frame();}
if jam.guardPed28!=() || jam.bypass=="" || jam.braceChanges!=2 {throw ["ground fallback",jam.braceChanges,jam.bypass];}
let rag=s;rag.air=true;rag.tumbling=true;rag.press=["F5"];rag.hostV=vec3(8.0,1.0,-5.0);
for j in 0..3 {rag.frame();}
if !rag.actualRag || rag.rag!=false || rag.braceChanges!=1 || rag.hostV.x!=8.0 || rag.spinCmd!=() {throw "existing ragdoll";}
rag.tumbling=false;rag.frame();
if rag.actualRag || rag.braceChanges!=1 || rag.hostV.x!=8.0 {throw "recovery";}
rag.car=true;rag.frame();if rag.rag!=true {throw "vehicle cleanup";}
["guard on departure, paired motor, release, native recovery, chain, F4, landing"]
