s.allowOrbit=true;s.frame();
if !s.enabled || s.fpId==0 || !s.hidden || s.camState!="STABILIZED_TRAVERSAL" {throw ["automatic ownership",s.fpId,s.hidden,s.firstPerson,s.fpRetry,s.camState,s.camRequest,s.bodyValid,s.enabled,s.orbitOK,s.loading,s.fpSafe,s.actor,s.camError];}
let id=s.fpId;let start=s.fpAngles;
s.air=true;s.tumbling=true;
for i in 0..2 {
    s.keys=["PAD_RT","PAD_A"];
    for j in 0..9 {
        s.frame();
        if s.fpId!=id || !s.hidden || s.orbit!=0 || s.camState!="STABILIZED_TRAVERSAL" {throw "unstable";}
    }
    if !s.live.linked || !s.live.motor {throw "missing link";}
    s.keys=["PAD_RT"];s.frame();
    if !s.live.linked || s.live.motor {throw "winch release";}
    s.keys=[];s.frame();
    if s.live.linked || s.fpId!=id || !s.hidden {throw "detach";}
}
s.rendering=false;s.hidden=false;s.frame();
if !s.rendering || !s.hidden || s.fpId!=id || mag(diff(s.fpAngles,start))>0.001 {throw "takeover";}
s.tumbling=false;s.air=false;s.frame();
if s.fpId!=id || !s.hidden {throw "landing";}
s.cinema=true;s.frame();
if s.hidden || s.fpId!=0 || s.camState!="NATIVE_GAMEPLAY" {throw "cinematic";}
s.cinema=false;s.frame();
if s.fpId==0 {throw "resume";}
s.keys=["PAD_RB","PAD_LEFT"];s.frame();
if s.enabled || s.hidden || s.camState!="NATIVE_GAMEPLAY" || s.fpId!=0 {throw "restore";}
if !s.vmOK || !(loadedGrip(1.0,0.8)>loadedGrip(0.1,0.0)) {throw "hand state";}
s.stop();
"hybrid ownership OK"