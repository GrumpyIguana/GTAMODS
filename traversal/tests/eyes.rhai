// No game input. Exercise the actual camera module with the offline fake host.
s.allowOrbit=true;s.fpRetry=0.0;s.pan=0.0;s.angle=0.35;s.frame();
if s.fpId==0 || s.hidden!=true || s.stances || s.experimental || s.rideMode {throw ["first-person default",s.fpId,s.hidden,s.firstPerson,s.fpSafe,s.fpRetry,s.bodyValid,s.orbitOK,s.actor,s.enabled,s.stances,s.experimental,s.rideMode];}
let saved=s.fpAngles;let id=s.fpId;
for hz in [30.0,60.0,120.0,144.0] {
    let h=1.0/hz;s.fpPrev=();s.fpYaw=saved.z;s.fpPitch=saved.x;
    for i in 0..24 {
        s.roll=i.to_float()*0.7;s.heading=i.to_float()*1.5;s.angle= -s.heading;
        s.actualRag=true;s.mockRot=vec3(s.roll,s.roll,s.heading);
        s.eyeLook(h,0.0,0.0,false);
        let pos=vec3(i.to_float()*h*38.0,0.0,2.0);
        let eye=s.eyeTrack(pos,h);
        if mag(diff(eye,s.fpTarget))>0.281 || s.fpAngles.y!=0.0 || mag(diff(saved,s.fpAngles))>0.00001 {throw "tumble leaked into view";}
    }
    s.eyeLook(h,0.8,-0.7,false);
    if s.fpPitch<=saved.x || s.fpYaw>=saved.z {throw "input ignored";}
}
s.tumbling=true;s.frame();
if s.fpId!=id || s.mockRot.y!=0.0 {throw "unstable view";}
s.air=true;s.fpYaw=0.0;s.fpPitch=0.42;
for cycle in 0..4 {
    s.gameTrigger=cycle==1;s.analogTrigger=cycle==2;
    let webKeys=if cycle==0 {["PAD_RT"]} else if cycle==3 {["MOUSELEFT"]} else {[]};
    s.keys=webKeys+["PAD_A"];
    for j in 0..7 {s.frame();if s.fpId!=id || !s.hidden || s.mockRot.y!=0.0 {throw "view reset on attachment";}}
    if s.lastEyeRay==() || !s.live.linked || !s.live.motor {throw ["first-person link",s.lastEyeRay,s.live.linked,s.live.motor];}
    if s.live.g.z!= -11.28 {throw "gravity on line";}
    s.keys=webKeys;s.frame();
    if s.live.motor || !s.live.linked {throw "winch release";}
    s.gameTrigger=false;s.analogTrigger=false;s.keys=[];s.frame();
    if s.live.g.z!= -9.81 {throw "gravity on release";}
    if s.live.linked || s.fpId!=id || !s.hidden {throw "RT release";}
}
s.tumbling=false;s.air=false;
s.press=["F1"];s.frame();
if s.fpId!=0 || s.hidden {throw "third person cleanup";}
s.press=["F1"];s.frame();
if s.fpId==0 || !s.hidden {throw "reactivation";}
s.press=["F6"];s.frame();
if s.enabled || s.fpId!=0 || s.hidden {throw "deactivation cleanup";}
for k in 0..11 {s.frame();}
s.press=["F6"];s.frame();s.frame();
if !s.enabled || s.fpId==0 || !s.hidden {throw "reactivation default";}
s.car=true;s.frame();
if s.fpId!=0 || s.hidden {throw "vehicle cleanup";}
["eyes",s.fpResets]
