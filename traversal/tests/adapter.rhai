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
    if mag(pre)<40.0 || mag(pre)>55.0 || q.live.count<239 {throw ["speed",pre,q.live.count];}
    q.keys=["PAD_RT"];q.occluded=true;q.surface=vec3(50.0,4.0,9.0);
    for i in 0..(fps/2) {
        q.frame();
        if q.live.length!=len || q.live.taut || q.live.tension!=0.0 || q.live.motor || !q.live.linked || q.lead!=arm || q.live.anchor==q.surface {throw ["A release",fps,i,q.live];}
    }
    let air=ballistic(p,pre,q.live.g,0.5);
    if mag(diff(air,q.live.p))>0.000001 || mag(diff(q.live.v,plus(pre,scale(q.live.g,0.5))))>0.000001 {throw ["braking",fps,air,q.live.p];}
    q.keys=["PAD_RT","PAD_A"];q.frame();if !q.live.motor || q.live.length>=len {throw "reengage";}
    let prior=q.live.v;q.keys=[];q.air=true;q.frame();
    if !q.gravityOn || q.toggles!=2 || q.live.linked || q.hostV!=prior || q.live.pull!=zero() || q.live.tension!=0.0 {throw ["exit",q.hostV,prior];}
    let launch=q.pos;
    for i in 0..(fps/2) {q.frame();}
    if mag(diff(q.pos,ballistic(launch,prior,q.live.g,0.5)))>0.00001 {throw "gravity twice";}
    if results.len()>0 && mag(diff(results[0][1],p))>0.000001 {throw ["host fps",results,p];}
    results.push([fps,p,mag(pre),len,q.toggles]);
}
["host 2s / slack / repull / ballistic",results]
