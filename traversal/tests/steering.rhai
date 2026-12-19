let base=s;base.air=true;base.noFloor=true;base.keys=["PAD_RT"];
base.surface=vec3(0.0,0.0,60.0);base.normal=vec3(0.0,0.0,-1.0);
for j in 0..4 {base.frame();}
if !base.live.linked {throw "attach";}
// A midair press must retain downward momentum while the cable reels.
let falling=base;falling.live.anchor=plus(falling.pos,vec3(0.0,60.0,8.0));
falling.paid=mag(diff(falling.live.anchor,falling.pos));falling.live.length=falling.paid;
falling.hostV=vec3(3.0,0.0,-22.0);falling.keys.push("PAD_A");falling.frame();
if falling.hostV.z>=0.0 || falling.liftLeft!=0.0 || !falling.live.motor {throw "midair height lock";}
let before=falling.paid;for i in 0..10 {falling.frame();}
if falling.paid>=before || falling.hostV.z>=0.0 {throw "falling reel";}
let trim=base;trim.keys.push("PAD_LT");trim.pressureInput=1.0;
for j in 0..10 {trim.frame();}
if trim.live.motor || trim.boostTime!=0.0 {throw "LT without A";}
trim.keys=["PAD_RT","PAD_A"];
for j in 0..21 {trim.frame();}
if abs(trim.demand-20.0)>0.001 {throw "base speed";}
trim.keys.push("PAD_LT");let half=trim;half.pressureInput=0.5;
for j in 0..4 {trim.frame();half.frame();}
let early=trim.demand;
let dropout=half;dropout.pressureInput=0.0;dropout.frame();
if dropout.pressure!=0.5 {throw "LT dropout";}
if half.demand<=20.0 || half.demand>=early {throw "pressure";}
if early<37.0 {throw ["slow boost",early];}
for j in 0..6 {trim.frame();half.frame();}
if early>=trim.demand || abs(trim.demand-42.0)>0.001 || abs(half.demand-31.0)>0.001 {throw ["ramp",early,trim.demand,half.demand];}
trim.keys=["PAD_RT","PAD_A"];
for j in 0..18 {trim.frame();}
if abs(trim.demand-20.0)>0.001 || trim.boostTime!=0.0 {throw "LT release";}
trim.keys=["PAD_RT"];trim.frame();
if !trim.live.linked || trim.live.motor {throw "A release";}
trim.keys=[];trim.frame();if trim.live.linked {throw "RT release";}
let rows=[];
for motor in [true,false] {
    for raw in [true,false] {
        let q=base;q.raw=raw;
        if motor {q.keys.push("PAD_A");}
        let neutral=q;let left=q;let forward=q;let rotated=q;
        q.axes=vec3(1.0,0.0,0.0);left.axes=vec3(-1.0,0.0,0.0);
        neutral.axes=vec3(0.08,0.08,0.0);forward.axes=vec3(0.0,1.0,0.0);
        rotated.angle=1.57079632679;rotated.axes=q.axes;
        for j in 0..16 {q.frame();left.frame();neutral.frame();forward.frame();rotated.frame();}
        if q.pos.x<1.0 || left.pos.x> -1.0 || rotated.pos.y<1.0 || forward.pos.y<1.0 {throw ["direction",q.pos,left.pos,rotated.pos,forward.pos];}
        if mag(horizontal(neutral.steerInput))>0.0 || abs(q.paid-neutral.paid)>0.0001 {throw "drift or payout";}
        q.axes=zero();q.frame();
        if q.live.v.x<1.0 {throw "coast";}
        let decay=q;for k in 0..14 {decay.frame();}
        if mag(decay.steerInput)>0.003 {throw "stale steering";}
        rows.push([motor,raw,q.pos.x,left.pos.x]);
    }
}
let fly=base;fly.allowOrbit=true;fly.tumbling=true;fly.pan=1.0;fly.lookAxis= -1.0;
for i in 0..42 {fly.frame();}
if fly.mockRot.z> -3.2 || fly.mockRot.x<1.56 {throw "orbit capped";}
fly.keys=[];fly.frame();fly.frame();
if fly.orbit==0 || fly.live.linked || fly.look.z<0.99 {throw ["release aim",fly.look];}
fly.tumbling=false;fly.air=false;fly.frame();
for i in 0..12 {fly.frame();}
if fly.rendering || fly.orbit!=0 {throw "camera cleanup";}
for fps in [30.0,60.0,120.0,144.0] {
    let follow=s;follow.orbit=0;follow.boom=4.2;let step=1.0/fps;
    follow.followPivot(zero(),step);follow.orbit=3;
    let last=zero();let jitter=0.0;
    for j in 1..160 {
        let goal=vec3(j.to_float()*step*42.0,0.0,if j%2==0 {0.13} else {-0.13});
        let smooth=follow.followPivot(goal,step);
        if mag(diff(goal,smooth))>0.801 {throw "camera lag";}
        if j>80 {jitter+=abs(smooth.z-last.z);}
        last=smooth;
    }
    if jitter>7.5 {throw ["camera vibration",fps,jitter];}
}
let line=bodyState(zero(),vec3(70.0,0.0,0.0),s.cfg);
line.bindLine(vec3(0.0,80.0,0.0));
for fps in [30.0,60.0,120.0,144.0] {
    let speed=smoothDrum(line,s.cfg,42.0,1.0/fps);
    if speed>=30.0 || speed<20.0 || mag(line.v)!=70.0 {throw ["speed headroom",speed];}
}
line.tangent=zero();line.length=2.5;
if smoothDrum(line,s.cfg,42.0,0.02)>10.0 {throw "abrupt stop";}
["camera steering",rows]
