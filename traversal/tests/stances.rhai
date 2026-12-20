// Paired host inputs compare P29's linear output to F4. The mock cannot
// establish whether the game's active ragdoll accepts a hand or root target.
let base=s;let active=s;active.press=["F3"];
for i in 0..46 {
    let keys=if i<20 {["PAD_RT","PAD_A"]} else if i<23 {["PAD_RT"]} else if i<33 {[]} else {["PAD_RT","PAD_A"]};
    if i>9 && i<18 {keys.push("PAD_LT");}
    active.keys=keys;base.keys=keys;
    if i>=4 {active.air=true;base.air=true;active.tumbling=true;base.tumbling=true;}
    active.roll=i.to_float()*0.13;base.roll=active.roll;
    active.frame();base.frame();
    if !active.stances || active.experimental || active.guardPed28!=() || active.braceChanges!=0 {throw "ragdoll permission";}
    if active.pos!=base.pos || active.hostV!=base.hostV || active.paid!=base.paid ||
        active.live.v!=base.live.v || active.gravityOn!=base.gravityOn {throw ["trajectory diverged",i];}
    if active.spinCmd!=() && (!finite(active.spinCmd) || mag(diff(active.spinCmd,active.omega))>0.80001) {throw "angular budget";}
    if i==10 && (active.stance!="power" || active.wristError==() || active.spinCmd==()) {throw ["no powered pose",active.stance,active.wristError];}
    if i==21 && active.stance!="swing" && active.stance!="hang" {throw "passive pose";}
    if i==26 && active.stance!="rise" && active.stance!="fall" {throw "release pose";}
    if i==41 && active.stance!="power" {throw "recatch";}
}
let handoff=active;handoff.press=["F5"];handoff.frame();
if handoff.guardPed28!=1 {throw "F5 missing guard";}
handoff.press=["F3"];handoff.frame();
if handoff.guardPed28!=() || handoff.rag!=true || !handoff.stances {throw "inherited F5 brace";}
handoff.press=["F4"];handoff.frame();
if handoff.stances || handoff.experimental {throw "F4 restore";}
active.live.motor=false;active.live.taut=true;
if active.chooseStance(zero(),true)!="hang" {throw "hang";}
active.live.linked=false;
if active.chooseStance(vec3(1.0,0.0,4.0),true)!="rise" || active.chooseStance(vec3(0.0,0.0,-4.0),true)!="fall" {throw "air phases";}
let up=vec3(0.0,0.0,1.0);let f=vec3(0.0,1.0,0.0);
if mag(active.stanceError(up,f,up,f))>0.0001 || abs(mag(active.stanceError(scale(up,-1.0),f,up,f))-3.14159265)>0.001 {throw "half turn";}
let land=s;land.press=["F3"];land.air=true;land.frame();land.air=false;
for j in 0..10 {land.frame();}
if land.poseAt!=() || land.stance!="ground" {throw "landing";}
["F4 trajectory parity, release, recatch, quaternion, switches, landing"]
