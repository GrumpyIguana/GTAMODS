let results=[];
for point in [vec3(0.0,15.0,0.0),vec3(0.0,15.0,15.0),vec3(0.0,0.0,15.0)] {
    let b=bodyState(zero(),zero(),s.cfg);
    b.bindLine(point);
    let normal=b.loads(s.cfg,zero(),false);
    let delta=diff(b.loads(s.cfg,zero(),true),normal);
    if abs(dot(delta,radiusDir(b)))>0.00001 {throw "radial force";}
    results.push(delta.z);
}
if abs(results[0]+90.0)>0.001 || abs(results[1]+45.0)>0.001 || abs(results[2])>0.001 {throw results;}
results
