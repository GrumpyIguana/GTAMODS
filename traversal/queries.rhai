// RhaiHook shape tests. World mask 17 and result protocol are the
// same as the working Arc 1.6 probes. Zero handles never authorize hits.
fn worldRay(ped,a,b) { native_int("0xC22B06F181160A27",[a,b,17,ped,0]) }
// Add vehicle intersections only to web targeting, never floor/clearance.
fn webRay(ped,a,b) {native_int("0xC22B06F181160A27",[a,b,19,ped,0])}
fn readShape(h) {
    if h==0 {return [-1];}
    let found=out();let point=out();let normal=out();let actor=out();
    let state=native_int("0xAEF704E212175383",[h,found,point,normal,actor,false]);
    if state==1 {return [1];}
    if state!=2 {return [-1];}
    if !found.bool() {return [0];}
    let p=point.vec3();let n=normal.vec3();
    if !finite(p) || !finite(n) || mag(n)<0.80 || mag(n)>1.25 {return [-1];}
    [2,p,unit(n),actor.entity()]
}
fn beginFan(ped,eye,view,yaw,now) {
    this.fan=[];this.ranked=[];this.fanAt=now;
    let rays=searchFan(view,yaw,this.cfg.assist && this.cfg.autoAim);
    for i in 0..rays.len() {
        let ray=rays[i];
        let reach=if i==0 {198.0} else {155.0};
        let id=webRay(ped,eye,plus(eye,scale(ray,reach)));
        if id!=0 {
            this.fan.push(#{id:id,ray:ray,view:view,direct:i==0,checking:false,eye:eye});
        }
    }
}
fn scanAnchors(ped,pos,eye,view,yaw,stick,v,now,held) {
    let pending=[];
    let force=now-this.fanAt>0.18 || dot(this.look,view)<0.88;
    if force {this.fan=[];this.options=[];this.fanAt= -10.0;}
    let expired=false;
    for job in this.fan {
        let hit=readShape(job.id);
        if hit[0]==1 {pending.push(job);continue;}
        if hit[0]== -1 {expired=true;continue;}
        if job.checking {
            // A clear second ray must terminate just short of the hit.
            let sameCar=job.pin!=() && hit[0]==2 && hit.len()>3 && hit[3]==job.pin.car;
            if hit[0]==0 || sameCar {
                job.visible=true;job.checked=now;this.ranked.push(job);
            }
            continue;
        }
        if hit[0]!=2 {continue;}
        let p=hit[1];let n=hit[2];
        job.pinTime=now;job.pin=if hit.len()>3 {this.vehiclePin(hit[3],p)} else {()};
        if type_of(job.pin)=="bool" {continue;}
        if mag(diff(pos,p))<this.cfg.minLength || scoreHit(pos,v,view,stick,p,n,job.direct)<=0.0 {continue;}
        let from=plus(pos,vec3(0.0,0.0,0.34));
        let tip=plus(p,scale(n,0.085));
        if dot(diff(from,p),n)<0.02 {continue;}
        job.id=webRay(ped,from,tip);
        job.p=p;job.n=n;job.source=pos;job.checking=true;
        if job.id!=0 {pending.push(job);}
    }
    let wasBusy=this.fan.len()>0;
    this.fan=pending;
    if wasBusy && pending.len()==0 {this.options=this.ranked;this.ranked=[];}
    let best=rankHits(pos,v,view,stick,this.options,now);
    if this.fan.len()==0 && (now-this.fanAt>=0.115 || (held && best==() && (expired || now-this.fanAt>=0.048))) {
        this.look=view;
        this.beginFan(ped,eye,view,yaw,now);
    }
    best
}
// Visibility is required to attach. Once linked, a blocked view never
// releases the rope. Only short, recent character sweeps constrain motion.
fn contactsAt(ped,pos,v,now) {
    let pending=[];let keep=[];
    let cfg=this.cfg;
    let range=limit(0.22*mag(v)+1.4,2.0,40.0);
    for obs in this.near {
        if now-obs.at<0.105 && mag(diff(pos,obs.hit))<range {keep.push(obs);}
    }
    for job in this.probes {
        let res=readShape(job.id);
        if res[0]==1 && now-job.at<0.1 {pending.push(job);continue;}
        if res[0]!=2 || now-job.at>0.13 {continue;}
        let p=res[1];let n=res[2];
        if mag(diff(p,pos))>range || dot(diff(pos,p),n)< -0.02 {continue;}
        let support=cfg.bodyRadius+(cfg.halfHeight-cfg.bodyRadius)*abs(n.z);
        let sample=#{wall:barrier(p,n,support),hit:p,at:now};
        let seen=false;
        for i in 0..keep.len() {
            if dot(keep[i].wall.n,n)>0.99 && abs(keep[i].wall.b-sample.wall.b)<0.18 {
                keep[i]=sample;seen=true;break;
            }
        }
        if !seen && keep.len()<5 {keep.push(sample);}
    }
    this.near=keep;this.probes=pending;
    if this.probes.len()<6 {
        let offset=cfg.halfHeight-cfg.bodyRadius;
        let motion=scale(v,0.16);
        motion.z-=0.5*cfg.gravity*0.16*0.16;
        let d=cap(plus(motion,scale(unit(motion),0.65)),range);
        for height in [-offset,0.0,offset] {
            let a=plus(pos,vec3(0.0,0.0,height));
            let h=native_int("0x7075537FD7A862E4",[a,plus(a,d),cfg.bodyRadius,17,ped,0]);
            if h!=0 {this.probes.push(#{id:h,at:now});}
        }
    }
    let planes=[];
    for item in keep {planes.push(item.wall);}
    let ray=diff(pos,this.live.anchor);
    // A known wall is local to the hit. It is not an infinite plane
    // extending underneath a ledge or through the back of a bridge.
    if mag(plane(ray,this.face))<1.0 && dot(ray,this.face)>=0.0 && mag(ray)<range {
        planes.push(barrier(this.live.anchor,this.face,cfg.bodyRadius+(cfg.halfHeight-cfg.bodyRadius)*abs(this.face.z)));
    }
    planes
}
