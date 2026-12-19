fn trial(frames,fps,c) {
    for i in 0..frames {
        let steps=this.fixedCount(1.0/fps.to_float());
        for j in 0..steps {this.advance(c,zero(),false,[],this.h);}
    }
}
let rows=[];let c=swingSettings();
let fast=bodyState(vec3(0.0,0.0,-50.0),vec3(25.0,0.0,0.0),c);
fast.bindLine(zero());fast.setMotor(true,c);fast.trial(12,120,c);
if mag(fast.tangent)<24.99 || mag(fast.v)<=c.maximumReelSpeed {throw "25 m/s tangent";}

for fps in [30,60,120,144] {
    // 1. Jump forward with an inward velocity. Wait for a real catch.
    let jump=bodyState(vec3(0.0,0.0,12.0),vec3(8.0,0.0,3.0),c);
    let launch=jump.v;
    jump.bindLine(vec3(0.0,0.0,32.0));
    if jump.v!=launch || jump.motor {throw "1 attach";}
    jump.trial(fps,fps,c);
    if !jump.taut || jump.p.x<6.0 || jump.tension<=0.0 || jump.pull!=zero() {throw ["1",jump];}
    // 2. 3D retraction maintains angular momentum around the vertical.
    let b=bodyState(vec3(0.0,-108.0,-81.0),vec3(8.0,0.0,0.0),c);
    b.bindLine(zero());let angular=cross(b.p,b.v).z;let energy=kinetic(b)+potential(b);
    b.setMotor(true,c);b.trial(2*fps,fps,c);
    let motorSpeed=mag(b.v);
    if abs(cross(b.p,b.v).z-angular)>1.0e-6 || abs(radialSpeed(b)+c.maximumReelSpeed)>1.0e-7
       || abs(b.length-103.05)>0.00001 || abs(mag(b.p)-b.length)>1.0e-7
       || kinetic(b)+potential(b)<=energy {throw ["2",b];}
    let pre=b.v;let side=b.tangent;let len=b.length;let p=b.p;b.setMotor(false,c);
    let change=mag(diff(b.v,pre));
    if mag(diff(b.v,side))>1.0e-7 || b.p!=p || !b.linked || b.pull!=zero() || !b.taut {throw "lock edge";}
    b.trial(fps/2,fps,c);
    if !b.taut || abs(b.length-len)>0.00001 || b.tension<=0.0 {throw "lock lost";}
    // 4. A high fall onto a diagonal anchor has a nonzero tangent.
    let fall=bodyState(vec3(0.0,0.0,80.0),vec3(0.0,0.0,-26.0),c);
    let line=vec3(12.0,0.0,16.0);let expected=plane(fall.v,unit(line));
    fall.bindLine(plus(fall.p,line));
    if mag(diff(fall.v,expected))>1.0e-8 {throw "4 catch";}
    fall.trial(fps/2,fps,c);if fall.p.x<=4.0 || fall.v.x<8.0 {throw "4 arc";}
    // 5. Detach on the upswing, test ballistic motion analytically.
    let up=bodyState(vec3(0.0,0.0,10.0),vec3(14.0,0.0,0.0),c);
    up.bindLine(vec3(0.0,0.0,30.0));up.trial(fps,fps,c);
    let start=up.p;let v=up.v;let release=up.unhook();
    if release!=v || v.x<=0.0 || v.z<=0.0 || up.tension!=0.0 || up.motor {throw "5 release";}
    up.trial(fps/2,fps,c);
    if mag(diff(up.p,ballistic(start,v,up.g,0.5)))>1.0e-7 {throw "5 flight";}
    // 6. Immediate second attachment removes exactly the outward component.
    let w=up.v;up.bindLine(plus(up.p,vec3(2.0,10.0,8.0)));
    let carry=up.unhook();let target=vec3(-8.0,2.0,7.0);
    up.bindLine(plus(up.p,target));
    let want=stopIn(carry,unit(target));
    if mag(diff(w,carry))>1.0e-8 || mag(diff(want,up.v))>1.0e-8 {throw "6 chain";}
    // 7. Static suspension.
    let rest=bodyState(vec3(0.0,0.0,-12.0),zero(),c);rest.bindLine(zero());rest.trial(fps,fps,c);
    if mag(rest.v)>1.0e-8 || mag(diff(rest.p,vec3(0.0,0.0,-12.0)))>1.0e-8 || abs(rest.tension-784.8)>1.0e-6 {throw "7 hang";}
    // 8. Frame schedule equivalence of all seven checkpoints.
    let snap=[jump.p,p,b.v,fall.p,up.p,up.v,rest.p];
    if rows.len()>0 {
        for i in 0..snap.len() {
            if mag(diff(snap[i],rows[0][6][i]))>1.0e-8 {throw ["8 FPS",i,fps];}
        }
    }
    rows.push([fps,motorSpeed,len,change,mag(expected),rest.tension,snap]);
}
["mandatory 1-8",rows]
