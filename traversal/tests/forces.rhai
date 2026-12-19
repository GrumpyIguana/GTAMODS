let c=swingSettings();let h=1.0/c.hz;
let b=bodyState(vec3(9.0,0.0,-12.0),zero(),c);b.bindLine(zero());
let bottom=0.0;let reverse=false;let passed=false;
for i in 0..950 {
    b.advance(c,zero(),false,[],h);
    if mag(b.v)>bottom {bottom=mag(b.v);}
    if b.p.x< -3.0 {passed=true;}
    if passed && b.v.x>0.1 {reverse=true;}
}
if !reverse || abs(bottom-sqrt(2.0*9.81*3.0))>0.0001 {throw ["oscillation",bottom];}
let x=bodyState(vec3(0.0,10.0,0.0),zero(),c);x.bindLine(zero());
let d=x.loads(c,vec3(0.0,1.0,0.0),false);
if d!=x.g {throw "radial steering";}
let dive=x.loads(c,zero(),true);
if dive.z>=x.g.z || abs(dot(diff(dive,x.g),radiusDir(x)))>0.0001 {throw "dive";}
let f=bodyState(vec3(0.0,0.0,-10.0),vec3(0.0,0.0,6.0),c);
f.bindLine(zero());let seen=false;let impulse=0.0;
for j in 0..210 {
    f.advance(c,zero(),false,[],h);
    if !f.taut && f.tension!=0.0 {throw "slack load";}
    if f.impulse>0.0 {impulse=f.impulse;seen=true;}
}
if !seen || abs(impulse-480.0)>0.00001 {throw ["ballistic recatch",impulse];}
let vacuum=c;vacuum.gravity=0.0;
for dir in [vec3(1.0,0.0,0.0),vec3(0.0,0.0,1.0),unit(vec3(-2.0,1.0,3.0))] {
    let s=bodyState(zero(),zero(),vacuum);s.bindLine(scale(dir,100.0));s.setMotor(true,vacuum);
    for j in 0..240 {s.advance(vacuum,zero(),false,[],h);}
    if mag(diff(s.v,scale(dir,c.maximumReelSpeed)))>1.0e-7 || abs(s.length-68.05)>1.0e-7 {throw "force bias";}
}
["bottom, reverse, dive, recatch, three axes",bottom,reverse,impulse]
