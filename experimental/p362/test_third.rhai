s.frame();
if s.firstPerson || s.fpId!=0 || s.hidden==true {throw "not third person";}
s.air=true;s.tumbling=true;s.keys=["PAD_RT","PAD_A"];
for i in 0..10 {s.frame();}
if !s.live.linked || !s.live.motor || s.orbit==0 || s.fpId!=0 || s.hidden==true {throw "airborne third person";}
s.keys=[];s.frame();
if s.live.linked || s.orbit==0 {throw "release";}
s.press=["F1"];s.frame();
if s.fpId==0 || s.orbit!=0 || !s.hidden {throw "hybrid";}
s.press=["F1"];s.frame();
if s.fpId!=0 || s.hidden || s.orbit==0 {throw "return";}
s.stop();
"third person OK"