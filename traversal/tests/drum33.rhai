let result=[];
for fps in [30.0,60.0,120.0,144.0] {
    let c=s.cfg;let dt=1.0/fps;
    let b=bodyState(zero(),vec3(0.0,0.0,0.0),c);
    b.bindLine(vec3(0.0,163.0,0.0));
    if smoothDrum(b,c,42.0,dt)!=42.0 {throw "straight pull";}
    b.v=vec3(70.0,0.0,0.0);
    if smoothDrum(b,c,42.0,dt)!=0.0 || mag(b.v)!=70.0 {throw "coast";}
    b.v=vec3(30.0,0.0,0.0);b.g=zero();b.setMotor(true,c);
    let peak=0.0;
    for i in 0..360 {
        c.maximumReelSpeed=smoothDrum(b,c,42.0,dt);
        b.advance(c,zero(),false,[],b.h);
        peak=max(peak,mag(b.v));
    }
    if peak>52.5 || peak<48.0 {throw ["peak",peak];}
    let prior=b.v;let exitV=b.unhook();
    if mag(diff(prior,exitV))>0.0001 {throw "release";}
    result.push(peak);
}
result
