let results=[];
for fps in [30,60,120,144] {
    let q=s;q.dt=1.0/fps.to_float();q.keys=["PAD_RT","PAD_A"];
    for i in 0..2 {q.frame();if q.live.linked {throw "premature";}}
    for i in 0..(fps*2) {
        q.frame();
        if !q.live.linked || q.gravityOn || q.live.anchor!=q.surface {throw "attach";}
        if i==0 {q.angle=1.6;q.heading=2.7;}
    }
    let pre=q.live.v;let p=q.live.p;let len=q.live.length;let arm=q.lead;
    if abs(radialSpeed(q.live)+8.0)>0.00001 || abs(len-121.633333333)>0.00001 || q.live.count<239 {throw ["speed",pre,q.live.count];}
    q.keys=["PAD_RT"];q.occluded=true;q.surface=vec3(50.0,4.0,9.0);
    for i in 0..(fps/2) {
        q.frame();
        if abs(q.live.length-len)>0.00001 || !q.live.taut || q.live.tension<=0.0 || q.live.motor || !q.live.linked || q.lead!=arm || q.live.anchor==q.surface {throw ["A release",fps,i,q.live];}
    }
    if abs(radialSpeed(q.live))>0.00001 || mag(q.live.tangent)<1.0 {throw "pendulum";}
    q.keys=["PAD_RT","PAD_A"];q.frame();if !q.live.motor || q.live.length>=len {throw "reengage";}
    let prior=q.live.v;q.keys=[];q.air=true;q.frame();
    if !q.gravityOn || q.toggles!=2 || q.live.linked || q.hostV!=prior || q.live.pull!=zero() || q.live.tension!=0.0 {throw ["exit",q.hostV,prior];}
    let launch=q.pos;
    for i in 0..(fps/2) {q.frame();}
    if mag(diff(q.pos,ballistic(launch,prior,q.live.g,0.5)))>0.00001 {throw "gravity twice";}
    if results.len()>0 && mag(diff(results[0][1],p))>0.000001 {throw ["host fps",results,p];}
    let wall=s;wall.noFloor=true;wall.dt=q.dt;wall.surface=vec3(0.0,0.0,30.0);
    wall.normal=vec3(0.0,0.0,-1.0);wall.keys=["PAD_RT","PAD_A"];
    for j in 0..(fps+2) {wall.hostV=zero();wall.frame();}
    if !wall.live.linked || !wall.reaction || abs(wall.live.length-30.0)>0.00001 || mag(wall.live.v)>0.001 {throw ["blocked",fps,wall.live];}
    let probe=mag(wall.hostV);if probe>0.45 {throw "stored drive";}
    for j in 0..fps {wall.frame();}
    if wall.pos.z<5.0 || wall.pos.z>5.9 || mag(wall.live.v)>8.001 {throw ["resume",fps,wall.pos];}
    let ground=s;ground.dt=q.dt;ground.surface=vec3(-54.55,18.62,37.29);
    ground.keys=["PAD_RT","PAD_A"];ground.normal=unit(scale(ground.surface,-1.0));
    for j in 0..(fps+2) {
        if ground.hostV.z<2.0 {ground.hostV=zero();}
        ground.frame();
    }
    if ground.pos.z<1.0 || mag(diff(ground.surface,ground.pos))>=mag(ground.surface)-1.0 {throw ["terrace",fps,ground.pos,ground.live];}
    if ground.steps==0 {throw "no direct pull";}
    ground.keys=["PAD_RT"];ground.frame();
    if ground.departure!=0.0 || ground.live.motor || !ground.live.taut {throw "lift stuck";}
    // Reproduce the user's 11 m pull with every native velocity discarded.
    let low=s;low.dt=q.dt;low.angle= -2.09;low.surface=vec3(9.10,-5.16,4.38);
    low.normal=unit(scale(low.surface,-1.0));low.keys=["PAD_RT","PAD_A"];
    for j in 0..(fps*2+2) {low.hostV=zero();low.frame();}
    let distance=mag(diff(low.surface,low.pos));
    if low.steps==0 || abs(distance-2.0)>0.001 || mag(cross(low.pos,unit(low.surface)))>0.001 {throw ["direct",fps,low.pos,low.steps,low.live.linked,low.departure,low.waitLift];}
    let count=low.steps;low.keys=["PAD_RT"];low.frame();
    if low.steps!=count || low.live.motor || !low.live.taut {throw "continued drive";}
    let block=s;block.dt=q.dt;block.angle=1.05;block.surface=vec3(-14.74,8.53,0.46);
    block.normal=unit(scale(block.surface,-1.0));block.keys=["PAD_RT","PAD_A"];
    for j in 0..(fps/2) {block.hostV=zero();block.frame();}
    if block.steps<1 {throw "low anchor";}
    block.panel=true;block.wall=block.pos;let stop=block.pos;
    for j in 0..(fps/2) {block.hostV=zero();block.frame();}
    if block.pos!=stop || block.stepRate>0.0001 {throw "obstruction";}
    results.push([fps,p,mag(pre),len,q.toggles,probe,wall.pos.z,mag(prior)]);
}
["host 2s / lock / repull / ballistic",results]
