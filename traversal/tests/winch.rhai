fn runFor(fps,seconds,c) {
    for i in 0..(fps*seconds) {
        let steps=this.fixedCount(1.0/fps.to_float());
        for k in 0..steps {this.advance(c,zero(),false,[],this.h);}
    }
}
let c=swingSettings();let rows=[];
for fps in [30,60,120,144] {
    let b=bodyState(zero(),zero(),c);b.bindLine(vec3(0.0,0.0,40.0));
    b.setMotor(true,c);b.runFor(fps,2,c);
    let height=b.p.z;let speed=b.v.z;
    if abs(height-31.95)>0.04 || abs(speed-c.maximumReelSpeed)>0.00001 {throw "A";}
    b.setMotor(false,c);b.runFor(fps,5,c);
    let drift=mag(diff(b.p,vec3(0.0,0.0,height)));
    if !b.linked || !b.taut || drift>0.00001 || mag(b.v)>0.00001 || abs(b.tension-784.8)>0.001 {throw "B";}
    let h=bodyState(zero(),zero(),c);h.bindLine(vec3(0.0,0.0,40.0));h.setMotor(true,c);h.runFor(fps,1,c);h.setMotor(false,c);
    let l=h.length;h.runFor(fps,2,c);
    if abs(h.length-l)>0.00001 || !h.taut {throw "H1";}
    h.setMotor(true,c);h.runFor(fps,1,c);h.setMotor(false,c);h.runFor(fps,2,c);
    if mag(h.v)>0.00001 || !h.taut || abs(40.0-l-13.95)>0.0001 || abs(l-h.length-13.95)>0.0001 {throw "H2";}
    let last=h.length;h.setMotor(true,c);h.runFor(fps,2,c);
    if abs(h.length-c.minLength)>0.00001 || mag(h.v)>0.00001 || abs(h.p.z-38.0)>0.00001 {throw "minimum";}
    let a=bodyState(zero(),zero(),c);a.bindLine(vec3(0.0,10.0,20.0));
    a.runFor(fps,5,c);let far=a.p.y;a.runFor(fps,5,c);
    if far<19.0 || a.p.y>1.0 || !a.taut {throw ["C",far,a.p];}
    let x=bodyState(zero(),vec3(10.0,0.0,0.0),c);x.bindLine(vec3(0.0,0.0,20.0));
    if x.v.x!=10.0 {throw "D entry";}
    let e=x;x.runFor(fps,3,c);
    if x.v.x>=0.0 || x.p.z<2.0 || !x.taut {throw "D";}
    e.setMotor(true,c);e.runFor(fps,1,c);let prev=e.tangent;e.setMotor(false,c);
    if !e.taut || mag(diff(prev,e.v))>1.0e-7 || abs(e.length-6.05)>0.00001 {throw "E";}
    let g=e;let v=g.v;let p=g.p;g.unhook();g.runFor(fps,1,c);
    let error=mag(diff(g.p,ballistic(p,v,g.g,1.0)));
    if g.linked || error>0.00001 {throw "G";}
    e.runFor(fps,1,c);if !e.taut || mag(e.v)<0.1 {throw "E swing";}
    let row=[fps,height,speed,drift,far,a.p.y,x.p.z,x.v.x,e.length,mag(prev),error,b.length,l,last];
    if rows.len()>0 {for i in 1..row.len() {if abs(row[i]-rows[0][i])>0.00001 {throw ["I",fps,i];}}}
    rows.push(row);
}
["fps, A height/speed, B drift, C y5/y10, D z3/vx3, E radius/tangent, G flight error, H radii",rows]