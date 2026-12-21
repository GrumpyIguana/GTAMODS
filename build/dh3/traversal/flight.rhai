// Only commit a solver step after every swept sample resolves. Keep the
// original ray handles across ticks; a failed query never supplies a plane.
fn wallSlide(v,n) {
    let into=dot(v,n);
    if into<0.0 {diff(v,scale(n,into))} else {v}
}
fn classifyContact(n,v,attached) {
    if n.z>0.65 && v.z<0.0 && !attached {return "landing";}
    if n.z>0.65 {return "ground";}
    if n.z< -0.65 {return "ceiling";}
    if -dot(n,v)<0.20*mag(v) {"glance"} else {"wall"}
}
fn rideChip(ped,before,after,now) {
    if !this.hitReady || this.guard_on || now<this.hitNext || !hardHit(before,after,true) {return;}
    let hp=native_int("0x158C3F087DC97878",[ped]);
    let top=native_int("0x92E8F3C3EA28A89F",[ped,false]);
    if hp>0 {
        if chipAllowed(hp,top,this.hitHP) {native("0x742054EA53D89812",[ped,hp-1,0,false,false]);}
        this.hitFlash=now+0.16;this.hitNext=now+1.5;
        log("DH3 impact mph "+mag(before)*2.236936+" hp "+hp);
    }
}
fn rideMove(ped,b,h,now) {
    let delta=diff(b.p,this.ridePos);
    if !finite(b.p) || !finite(b.v) || mag(delta)>14.0 || b.p.z< -60.0 {
        this.deferRide("invalid step",false,now);return false;
    }
    this.dhSweep=#{body:b,at:this.ridePos,delta:delta,dt:h,started:now,rays:[],passes:0,land:false,contact:false};
    this.resumeSweep(ped,now)
}
fn resumeSweep(ped,now) {
    let s=this.dhSweep;
    if s==() || !this.riding {return false;}
    let b=s.body;
    for pass in 0..3 {
        let travel=mag(s.delta);
        if travel<0.000001 || s.passes>=3 {break;}
        let d=unit(s.delta);
        if s.rays.len()==0 {
            let side=scale(unit(cross(d,if abs(d.z)>0.95 {vec3(1.0,0.0,0.0)} else {vec3(0.0,0.0,1.0)})),0.29);
            for off in [zero(),vec3(0.0,0.0,0.60),vec3(0.0,0.0,-0.62),side,scale(side,-1.0)] {
                let origin=plus(s.at,off);
                let end=plus(origin,scale(d,travel+0.32));
                let id=native_int("0x5CE1AA79C886F927",[origin,end,19,ped,0]);
                s.rays.push([id,origin,[1]]);
            }
        }
        let wait=false;let bad=false;let best=travel+1.0;let normal=();
        for i in 0..s.rays.len() {
            let hit=s.rays[i][2];
            if hit[0]==1 {hit=readShape(s.rays[i][0]);s.rays[i][2]=hit;}
            if hit[0]==1 {wait=true;continue;}
            if hit[0]==0 {continue;}
            if hit[0]!=2 {bad=true;continue;}
            let n=hit[2];
            if dot(n,d)>= -0.00001 {continue;}
            let along=dot(diff(hit[1],s.rays[i][1]),d);
            if along< -0.01 || along>travel+0.33 {bad=true;continue;}
            let dist=limit(along-0.32,0.0,travel);
            if dist<best {best=dist;normal=n;}
        }
        if wait || bad {
            if now>=this.dhQueryLog {
                log(if bad {"DH3 sweep invalid; holding"} else {"DH3 sweep pending; holding"});
                this.dhQueryLog=now+1.0;
            }
            s.body=b;
            this.dhSweep=if now-s.started>0.12 || !wait {()} else {s};
            this.paid=this.live.length;return false;
        }
        if normal==() {s.at=plus(s.at,s.delta);break;}
        s.contact=true;s.passes+=1;s.rays=[];
        s.at=plus(s.at,scale(d,best));
        let before=b.v;
        b.v=wallSlide(before,normal);
        s.delta=wallSlide(scale(d,travel-best),normal);
        let kind=classifyContact(normal,before,b.linked);
        if now>=this.dhHitAt || kind=="landing" {
            log("DH3 collision "+kind+" incoming="+before+" outgoing="+b.v);
            this.dhHitAt=now+0.25;
            if kind=="wall" && -dot(normal,before)>4.0 {this.dhReaction=now+0.25;}
        }
        this.rideChip(ped,before,b.v,now);
        if kind=="landing" {s.land=true;break;}
    }
    this.dhSweep=();b.p=s.at;
    if s.contact && b.linked {
        // Commit only shortening that the swept body achieved.
        b.length=limit(mag(diff(b.p,b.anchor)),b.length,this.live.length);
        if b.motor && b.length>=this.live.length-0.0001 {b.reelSpeed=0.0;}
    }
    b.sampleMotion();this.live=b;this.paid=b.length;this.incoming=b.v;this.presentation=b.v;this.bodyPoint=b.p;
    this.ridePlace(b.p,b.v,s.dt);
    if s.land {
        this.dismount("landing");this.rideLanding=now+0.45;
        this.transition("LANDING","confirmed floor");return false;
    }
    this.transition(if b.linked {"SWINGING"} else {"RELEASED"},"swept motion");
    true
}
fn rideCoast(ped,dt,now) {
    let b=this.live;let left=limit(dt,0.0,8.0*b.h);
    for k in 0..8 {
        if left<=0.00000001 {break;}
        let h=limit(left,0.0,b.h);b.advance(this.cfg,zero(),false,[],h);left-=h;
    }
    this.rideMove(ped,b,dt,now);
}
