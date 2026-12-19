let active=s;active.air=true;active.tumbling=true;active.noFloor=true;
active.keys=["PAD_RT","PAD_A"];active.hostV=vec3(6.0,0.0,-9.0);
let original=active;original.cfg.controlledSwingPose=false;
for i in 0..36 {
    if i==14 {active.tumbling=false;original.tumbling=false;}
    if i==19 {active.keys=["PAD_RT"];original.keys=["PAD_RT"];}
    active.frame();original.frame();
    if active.hostV!=original.hostV || active.pos!=original.pos || active.paid!=original.paid ||
        active.demand!=original.demand || active.rag!=original.rag {throw ["physics changed",i];}
    if i==8 && (active.poseMode!="ragdoll" || !active.contains("freeAim") || original.contains("freeAim")) {throw "tumble IK";}
}
if active.poseMode!="flight" || mag(diff(active.aim,active.freeAim))<0.15 {throw "arm targets";}
active.keys=["PAD_RT","PAD_RB","PAD_RIGHT"];active.frame();
if active.cfg.controlledSwingPose || !active.live.linked {throw "pad toggle";}
active.keys=["PAD_RT"];for j in 0..14 {active.frame();}
active.keys.push("F8");active.frame();
if !active.cfg.controlledSwingPose || active.poseMode!="flight" {throw "key toggle";}
active.keys=[];active.frame();
if active.live.linked || active.poseAt!=() {throw "cleanup";}
["pose parity, tumble, toggle, release"]
