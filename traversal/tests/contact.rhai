let c=swingSettings();let h=1.0/c.hz;
let panel=barrier(zero(),vec3(0.0,-1.0,0.0),0.38);
let floorWall=barrier(zero(),vec3(0.0,0.0,1.0),0.95);
let q=bodyState(vec3(0.0,-0.50,1.10),vec3(6.0,130.0,-40.0),c);
let before=kinetic(q)+potential(q);
for i in 0..120 {
    q.advance(c,zero(),false,[panel,floorWall],h);
    if q.p.y> -0.3799999 || q.p.z<0.9499999 || kinetic(q)+potential(q)>before+0.00001 {throw "collision";}
}
if abs(q.p.x-6.0)>0.00001 || abs(q.v.y)>0.0001 || abs(q.v.z)>0.0001 {throw ["slide",q];}
let b=bodyState(vec3(0.0,-4.0,1.10),vec3(0.0,80.0,0.0),c);
b.bindLine(vec3(0.0,2.0,12.0));b.setMotor(true,c);
for i in 0..160 {
    b.advance(c,zero(),false,[panel],h);
    if b.p.y> -0.37999 || mag(diff(b.p,b.anchor))>b.length+0.000001 {throw "line and wall";}
}
// Ceiling prevents any shortening, even after 120 powered steps.
let blocked=bodyState(zero(),zero(),c);
blocked.bindLine(vec3(0.0,0.0,30.0));blocked.setMotor(true,c);
let ceiling=barrier(zero(),vec3(0.0,0.0,-1.0),0.0);
for i in 0..120 {blocked.advance(c,zero(),false,[ceiling],h);}
if blocked.length!=30.0 || blocked.reelSpeed>0.00001 || mag(blocked.v)>0.00001 {throw "blocked winch";}
let circle=bodyState(vec3(0.0,0.0,-10.0),vec3(25.0,0.0,0.0),c);circle.bindLine(zero());
let top=false;let side=false;let bottom=false;
for i in 0..550 {
    circle.advance(c,zero(),false,[],h);
    if !circle.taut || circle.tension<=0.0 {throw "circle slack";}
    if circle.p.z>9.95 {top=true;}
    if top && circle.p.x< -8.0 {side=true;}
    if side && circle.p.z< -9.9 && circle.v.x>0.0 {bottom=true;}
}
if !bottom {throw "circle incomplete";}
let low=bodyState(vec3(0.0,0.0,10.0),vec3(1.0,0.0,0.0),c);low.bindLine(zero());
low.advance(c,zero(),false,[],h);if low.taut || low.tension!=0.0 {throw "pushing";}
let m=bodyState(vec3(-2.0,0.0,0.0),vec3(20.0,0.0,0.0),c);
m.bindLine(zero());m.setMotor(true,c);
for i in 0..16 {m.advance(c,zero(),false,[],h);}
if m.length!=2.0 || mag(m.p)>=1.0 || m.tension!=0.0 || m.taut {throw ["minimum",m];}
m.setMotor(false,c);let found=false;
for i in 0..55 {
    m.advance(c,zero(),false,[],h);
    if mag(m.p)>2.000001 {throw "stretch";}
    if m.impulse>0.0 {found=true;}
}
if !found || !m.linked {throw "recatch";}
["contacts, circle, minimum, recatch",q.p,b.contacts,bottom,m.length]
