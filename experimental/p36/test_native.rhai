s.allowOrbit=true;s.frame();
if !s.n36OK || s.fpId!=0 || s.firstPerson || s.hidden==true {throw "initial camera ownership";}
s.keys=["PAD_RT","PAD_A"];s.air=true;
for i in 0..10 {
    if i==5 {s.tumbling=true;}
    s.frame();
    if s.fpId!=0 || s.orbit!=0 || s.hidden==true || !s.n36OK {throw ["camera conflict",s.fpId,s.orbit,s.n36OK];}
}
if !s.live.linked || !s.live.motor || s.lead==0 || s.castRequest!=true {throw ["missing grip",s.live.linked,s.live.motor,s.lead,s.castRequest];}
s.keys=["PAD_RT"];s.frame();
if !s.live.linked || s.live.motor {throw "swing";}
s.keys=[];s.frame();
if s.live.linked || s.fpId!=0 || s.orbit!=0 {throw "release";}
s.tumbling=false;s.air=false;s.press=["F1"];s.frame();
if s.fpId==0 || s.hidden!=true {throw "stable view";}
s.press=["F1"];s.frame();
if s.fpId!=0 || s.hidden==true || s.orbit!=0 {throw "native return";}
s.press=["F7"];let oldHud=s.hud;s.frame();
if oldHud!=s.hud || !s.n36OK {throw "native key conflict";}
s.stop();
"native view ownership and controls OK"
