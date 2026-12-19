let q=s;q.air=true;q.noFloor=true;q.tumbling=true;q.hostV=vec3(10.0,4.0,-3.0);
let baseline=q;baseline.cfg.bodyStabilization=false;baseline.cfg.airbornePosing=false;
baseline.cfg.bodyTelemetry=false;
for i in 0..26 {
    q.roll=0.12*i.to_float();baseline.roll=q.roll;
    q.keys=if i<4 || (i>=12 && i<16) {[]} else if i==10 {["PAD_RT","PAD_A","PAD_LT"]} else {["PAD_RT"]};
    baseline.keys=q.keys;q.frame();baseline.frame();
    if q.hostV!=baseline.hostV || q.pos!=baseline.pos || q.live.length!=baseline.live.length {throw ["linear motion changed",i];}
    if i==3 && (q.spinCmd==() || abs(q.omega.y-4.8)>0.001 || mag(q.spinCmd)>=mag(q.omega) || mag(diff(q.spinCmd,q.omega))>0.801) {throw ["spin damping",q.omega,q.spinCmd];}
    if i==12 && (q.live.linked || q.poseAt==() || q.bodyPhase!="fall") {throw "release continuity";}
}
if baseline.contains("angularRequest") || !q.live.linked {throw "switch or reacquisition";}
q.keys=[];q.air=false;q.tumbling=false;
for i in 0..10 {q.frame();}
if q.bodyPhase!="ground" || q.axisF!=() {throw "landing";}
let b=bodyState(vec3(0.0,0.0,-34.0),vec3(52.0,0.0,0.0),s.cfg);
b.g=zero();b.bindLine(zero());b.audit=true;b.setMotor(true,s.cfg);
let start=kinetic(b);
for j in 0..60 {b.advance(s.cfg,zero(),false,[],b.h);}
if b.windJ<=0.0 || abs(kinetic(b)-start-b.windJ)>0.01 || abs(b.driftJ)>0.01 {throw ["energy accounting",b.windJ,b.driftJ];}
b.setMotor(false,s.cfg);let saved=b.windJ;
for j in 0..30 {b.advance(s.cfg,zero(),false,[],b.h);}
if b.windJ!=saved || abs(b.driftJ)>0.01 {throw "passive gain";}
let missing=s;missing.spinWrite=false;missing.air=true;missing.tumbling=true;
for j in 0..4 {missing.roll=j.to_float()*0.2;missing.frame();}
if missing.contains("angularRequest") {throw "unsupported writer";}
["spin damping, pose persistence, trajectory parity, work accounting"]
