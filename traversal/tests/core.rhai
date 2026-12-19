let c=swingSettings();let h=1.0/c.hz;
let b=bodyState(vec3(9.0,0.0,-12.0),vec3(0.0,5.0,0.0),c);b.bindLine(zero());
let energy=kinetic(b)+potential(b);let error=0.0;let stretch=0.0;
for i in 0..7200 {
    b.advance(c,zero(),false,[],h);
    let drift=abs(kinetic(b)+potential(b)-energy);
    if drift>error {error=drift;}
    let excess=mag(b.p)-15.0;
    if excess>stretch {stretch=excess;}
}
if error>0.00001 || stretch>1.0e-8 {throw [error,stretch];}
let a=bodyState(vec3(0.0,0.0,-100.0),zero(),c);
a.bindLine(zero());a.setMotor(true,c);
for i in 0..240 {a.advance(c,zero(),false,[],h);}
if abs(a.v.z-c.maximumReelSpeed)>1.0e-6 || abs(a.length-68.05)>0.00001 {throw a;}
let left=a.length;let previous=a.v;
a.setMotor(false,c);if mag(a.v)>1.0e-8 || a.pull!=zero() {throw "A release";}
a.advance(c,zero(),false,[],h);
if !a.taut || abs(a.length-left)>1.0e-8 || abs(a.tension-784.8)>0.001 || abs(a.v.z)>1.0e-8 {throw "lock";}
let x=bodyState(vec3(5.0,0.0,0.0),vec3(4.0,-2.0,6.0),c);
x.bindLine(zero());if x.v!=vec3(0.0,-2.0,6.0) {throw "attach impulse";}
x.p.x=5.4;x.v.x= -4.0;x.solveLimits(vec3(5.0,0.0,0.0),[]);
if abs(x.p.x-5.0)>1.0e-8 || x.v!=vec3(-4.0,-2.0,6.0) {throw "inward lost";}
["passive 60 s",error,stretch,"pull 2s",previous.z,left]
