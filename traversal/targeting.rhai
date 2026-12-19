// No synthetic points. The host supplies a confirmed world hit, then
// a second segment query from the body before the candidate is eligible.
fn searchFan(view,yaw,autoAim) {
    let result=[view];if !autoAim {return result;}
    let right=vec3(yaw.y,-yaw.x,0.0);
    for item in [[0.0,0.59],[0.42,0.56],[-0.42,0.56],[0.82,0.82],[-0.82,0.82],[0.0,1.25]] {
        let ray=plus(yaw,scale(right,item[0]));ray.z=item[1];result.push(unit(ray));
    }
    result
}
fn scoreHit(pos,v,view,stick,p,n,direct) {
    if !finite(p) || !finite(n) || mag(n)<0.8 || mag(n)>1.25 {return -1.0;}
    let delta=diff(p,pos);let d=mag(delta);
    if d<2.0 || d>200.0 {return -1.0;}
    let aim=unit(delta);let camera=dot(view,aim);
    if camera<0.10 || dot(aim,n)>0.015 {return -1.0;}
    if !direct && (delta.z<2.4 || aim.z<0.12 || n.z>0.57) {return -1.0;}
    if direct && delta.z< -0.2 && abs(n.z)>0.6 && delta.z> -1.35 {return -1.0;}
    let height=limit(delta.z/24.0,0.0,1.0);
    let reach=1.0-limit(abs(d-35.0)/105.0,0.0,1.0);
    let travel=unit(horizontal(delta));
    let vel=dot(unit(horizontal(v)),travel)*limit(mag(horizontal(v))/7.0,0.0,1.0);
    let intent=dot(travel,cap(stick,1.0));
    let weight=0.52*camera+0.18*height+0.11*reach+0.11*vel+0.12*intent;
    if direct {weight+=0.26;}
    weight
}
fn eligibleHit(pos,v,view,stick,hit,now) {
    if !hit.visible || now-hit.checked>0.18 || mag(diff(pos,hit.source))>4.5 {return -1.0;}
    if hit.direct && dot(view,hit.ray)<0.986 {return -1.0;}
    if dot(view,hit.view)<0.88 {return -1.0;}
    scoreHit(pos,v,view,stick,hit.p,hit.n,hit.direct)
}
fn rankHits(pos,v,view,stick,items,now) {
    let best=();let highest= -1.0;
    for item in items {
        let value=eligibleHit(pos,v,view,stick,item,now);
        if value>highest {highest=value;best=item;}
    }
    best
}
