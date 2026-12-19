fn worldRay(ped,a,b) {
    this.calls+=1;
    if mag(a)<0.1 {return if this.calls==1 {51} else {52};}
    if b.x>0.5 {return 62;}
    61
}
fn readShape(id) {
    if id==51 {return [2,vec3(0.0,24.0,12.0),vec3(0.0,-1.0,0.0)];}
    if id==52 {return [2,vec3(8.0,23.0,10.0),vec3(-1.0,0.0,0.0)];}
    if id==61 {return [2,vec3(0.0,3.0,2.0),vec3(0.0,-1.0,0.0)];}
    if id==62 {return [0];}
    [-1]
}
let view=unit(vec3(0.0,1.0,0.45));let yaw=vec3(0.0,1.0,0.0);
let s=#{fanAt:-10.0,look:view,calls:0,fan:[],ranked:[],options:[],cfg:swingSettings()};
s.cfg.autoAim=true;s.cfg.assist=true;let best=();
for i in 0..3 {
    best=s.scanAnchors(1,zero(),zero(),view,yaw,yaw,zero(),i.to_float()*0.017,true);
    if i<2 && best!=() {throw "no visibility confirmation";}
}
if best==() || best.p.x<7.0 || s.calls!=14 {throw ["through wall",s.calls,best];}
s.cfg=swingSettings();s.calls=0;
for i in 0..3 {best=s.scanAnchors(1,zero(),zero(),view,yaw,yaw,zero(),1.0+i.to_float()*0.017,true);}
if best!=() || s.calls!=2 {throw "pure obstructed";}
["sensors","pass"]

