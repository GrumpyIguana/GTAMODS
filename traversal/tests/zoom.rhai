s.command=#{mode:"on",switchId:"old"};
s.start();s.allowOrbit=true;s.pan=0.0;s.keys=[];s.frame();
if s.enabled || s.fpId!=0 {throw "stale launch switch";}
s.keys=["PAD_RB","PAD_LEFT"];s.frame();s.frame();
if !s.enabled || s.fpId==0 || !s.hidden {throw "entry";}
let gap=mag(diff(s.fpEye,s.fpTarget));
if gap<2.0 {throw "instant snap";}
for i in 0..18 {
    s.frame();let next=mag(diff(s.fpEye,s.fpTarget));
    if next>gap+0.001 {throw "zoom reversed";}
    gap=next;
}
if gap>0.01 {throw "zoom incomplete";}
s.keys=[];s.frame();s.keys=["PAD_RB","PAD_LEFT"];
for i in 0..47 {s.frame();}
if s.enabled || s.fpId!=0 || s.hidden || s.rendering {throw "exit or hold retrigger";}
"third person / zoom / held exit passed"
