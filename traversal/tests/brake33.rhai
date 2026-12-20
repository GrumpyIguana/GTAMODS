let result=[];
for hz in [30.0,60.0,120.0,144.0] {
    let c=s.cfg;let h=1.0/hz;
    let b=bodyState(zero(),vec3(0.0,0.0,20.0),c);
    b.bindLine(vec3(0.0,0.0,24.0));b.setMotor(true,c);b.reelSpeed=20.0;
    for i in 0..600 {
        c.maximumReelSpeed=min(20.0,b.brakeApproach(c,h));
        b.advance(c,zero(),false,[],h);
        if b.length<2.1 {break;}
    }
    if b.length>=2.1 || abs(b.v.z)>0.3 {throw ["approach",hz,b.length,b.v.z];}
    result.push(b.v.z);
    b.v=vec3(7.0,0.0,5.0);b.brakeApproach(c,h);
    if b.v.x!=7.0 {throw "tangent";}
    let v=b.v;if mag(diff(b.unhook(),v))>0.0001 {throw "release";}
}
result
