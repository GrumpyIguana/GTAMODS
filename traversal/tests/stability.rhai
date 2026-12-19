let q=s;q.air=true;q.noFloor=true;q.keys=["PAD_RT"];
for i in 0..5 {q.frame();}
if !q.live.linked {throw "fixture";}
q.raw=true;
for x in [0.17,0.19,0.13,0.11,0.09] {
    q.axes=vec3(x,0.0,0.0);q.frame();
    if q.activeStick!=(x!=0.17 && x!=0.09) {throw "hysteresis";}
}
q.axes=vec3(1.0,0.0,0.0);q.frame();q.axes=zero();q.frame();
if !q.activeStick {throw "one missing sample";}
q.frame();if !q.activeStick {throw "two missed samples";}
q.frame();if q.activeStick {throw "stuck stick";}
q.dt=0.10;q.frame();
if q.lostTime<0.033 || q.lostTime>0.042 || !finite(q.hostV) {throw ["work budget",q.lostTime];}
q.dt=0.025;q.commandAt=0.0;q.command=#{profileId:1,customCamera:false,controlledSwingPose:false,inputSmoothing:false,cameraSmoothing:false,diagnosticMode:true};
q.countdown=0;q.frame();
if q.orbit!=0 || q.rows[-1][1]!=31 || !q.live.linked {throw "comparison switches";}
q.detailUntil=0.0;q.frame();if q.cfg.diagnosticMode {throw "diagnostic timeout";}
q.commandAt=0.0;q.command=#{profileId:2,performanceLogging:false};q.frame();
if q.cfg.performanceLogging {throw "logging switch";}
["hysteresis, dropout, step budget and profile controls"]
