let c=playSettings();let results=[];
for fps in [30,60,120,144] {
    let b=bodyState(zero(),vec3(0.0,0.0,5.0),c);
    b.bindLine(vec3(0.0,0.0,75.0));
    let prev=b.length;let v=zero();let dt=1.0/fps.to_float();
    for frame in 0..fps {
        let on=frame<fps/2;v=b.v;b.setMotor(on,c);
        if b.v!=v || !b.linked || (!on && mag(b.pull)>0.0) {throw "edge";}
        let n=b.fixedCount(dt);
        for i in 0..n {
            b.advance(c,zero(),false,[],b.h);
            if b.length>prev+1.0e-8 || (!on && mag(b.pull)>0.0) {throw "reel";}
            if abs(b.work)>0.000001 || b.turn>c.turnLimit+0.000001 {throw "energy";}
            if b.length-mag(diff(b.p,b.anchor))>0.0001 {throw "transition";}
            prev=b.length;
        }
    }
    if b.turn<0.02 || b.count!=120 || b.v.z<4.0 {throw ["redirect",b.turn,b.count,b.v.z];}
    if results.len()>0 && (mag(diff(b.p,results[0][1]))>0.01 || mag(diff(b.v,results[0][2]))>0.05) {throw "fps";}
    results.push([fps,b.p,b.v,b.turn,b.work]);
    let prior=b.v;b.unhook();if prior!=b.v || b.follow {throw "detach";}
}
let t=bodyState(zero(),vec3(0.0,18.0,4.0),c);
t.bindLine(vec3(0.0,0.0,20.0));t.setMotor(true,c);t.setMotor(false,c);
t.advance(c,zero(),false,[],t.h);if t.turn>0.0 {throw "unneeded bend";}
["play release",results]
