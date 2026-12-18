// Highline 4.4-L2b Locking Winch / game 1794606036 / RhaiHook 0.1.0

// ---- settings.rhai ----
// Highline 4.4-L2b locking winch. SI units, +Z up.
fn swingSettings() {
    #{customCollisionPrevention:false, mass:80.0, gravity:9.81, hz:120.0, maximumReelSpeed:8.0, reelAcceleration:12.0, minLength:2.0,
      steering:10.0, dive:9.0, damping:0.0, autoAim:false, autoForward:0.0,
      autoUp:0.0, elasticity:0.0, assist:false, showHud:false,
      velocityScale:0.23, forceScale:0.003, bodyRadius:0.39, halfHeight:0.91}
}
fn checkSettings(c) {
    // An elastic rope, auto launch or automatic thrust would change the
    // physical model. Reject incompatible settings instead of ignoring them.
    c.mass>0.0 && c.gravity>=0.0 && c.maximumReelSpeed>0.0 && c.reelAcceleration>0.0 && c.minLength>=0.20
    && c.hz>=60.0 && c.hz<=240.0 && c.damping>=0.0 && c.steering>=0.0
    && c.dive>=0.0 && c.autoUp==0.0 && c.autoForward==0.0 && c.elasticity==0.0
    && c.bodyRadius>0.0 && c.halfHeight>=c.bodyRadius
}

// ---- vec.rhai ----
fn limit(v, lo, hi) { if v < lo { lo } else if v > hi { hi } else { v } }
fn plus(a,b) { vec3(a.x+b.x, a.y+b.y, a.z+b.z) }
fn diff(a,b) { vec3(a.x-b.x, a.y-b.y, a.z-b.z) }
fn scale(a,s) { vec3(a.x*s, a.y*s, a.z*s) }
fn dot(a,b) { a.x*b.x + a.y*b.y + a.z*b.z }
fn mag(a) { sqrt(dot(a,a)) }
fn finite(a) { abs(a.x) < 50000.0 && abs(a.y) < 50000.0 && abs(a.z) < 50000.0 }
fn cap(v, top) {
    let speed = mag(v);
    if speed > top { return scale(v,top/speed); }
    v
}
fn cross(a,b) { vec3(a.y*b.z-a.z*b.y,a.z*b.x-a.x*b.z,a.x*b.y-a.y*b.x) }
fn plane(v,n) { diff(v,scale(n,dot(v,n))) }
fn horizontal(v) { vec3(v.x,v.y,0.0) }
fn unit(v) { scale(v,1.0/limit(mag(v),0.001,100000.0)) }
fn zero() { vec3(0.0,0.0,0.0) }
fn ease(t) { let x=limit(t,0.0,1.0); x*x*(3.0-2.0*x) }

// ---- solver.rhai ----
// Pure Rhai dynamics. One body, no input API, game state or wall clock.
// Radial vectors point away from the anchor. Positive radial speed is outward.
fn bodyState(p,v,c) {
    #{p:p,v:v,a:zero(),mass:c.mass,g:vec3(0.0,0.0,-c.gravity),anchor:zero(),
      linked:false,length:0.0,taut:false,tension:0.0,impulse:0.0,contacts:0,
      radial:zero(),tangent:v,pull:zero(),motor:false,reelSpeed:0.0,clock:0.0,count:0,h:1.0/c.hz}
}
fn kinetic(b) {0.5*b.mass*dot(b.v,b.v)}
fn potential(b) {-b.mass*dot(b.g,b.p)}
fn ballistic(p,v,a,h) {plus(p,scale(plus(v,scale(a,0.5*h)),h))}
fn radiusDir(b) {
    let r=diff(b.p,b.anchor);let d=mag(r);
    if d<1.0e-8 {zero()} else {scale(r,1.0/d)}
}
fn radialSpeed(b) {if b.linked {dot(b.v,radiusDir(b))} else {0.0}}
fn sampleMotion() {
    this.radial=if this.linked {scale(radiusDir(this),radialSpeed(this))} else {zero()};
    this.tangent=diff(this.v,this.radial);
}
fn setMotor(on,c) {
    let lock=this.motor && !on && this.linked;
    this.motor=this.linked && on;
    if !this.motor {this.reelSpeed=0.0;this.pull=zero();}
    if lock {
        let n=radiusDir(this);let tangent=plane(this.v,n);
        let d=mag(diff(this.p,this.anchor));
        let support=dot(this.g,n)+dot(tangent,tangent)/limit(d,0.001,1.0e9);
        // Intentional gameplay brake. Lock at the attained radius only
        // when a tensile reaction can support the body. Never push it out.
        if d>=c.minLength-1.0e-8 && support>=0.0 {
            this.length=d;this.v=tangent;this.taut=true;
            this.tension=this.mass*support;this.sampleMotion();
        } else {this.taut=false;this.tension=0.0;}
    }
}
fn bindLine(anchor) {
    let d=mag(diff(this.p,anchor));
    if this.linked || !finite(anchor) || d<1.0e-6 {return false;}
    this.anchor=anchor;this.length=d;this.linked=true;
    this.impulse=0.0;this.tension=0.0;
    let speed=radialSpeed(this);
    if speed>0.0 {
        this.v=diff(this.v,scale(radiusDir(this),speed));
        this.impulse=this.mass*speed;
    }
    this.sampleMotion();this.taut=speed>=0.0;
    if this.taut {
        this.tension=this.mass*limit(dot(this.g,radiusDir(this))+dot(this.tangent,this.tangent)/d,0.0,1.0e30);
    }
    true
}
fn unhook() {
    this.linked=false;this.taut=false;this.tension=0.0;this.impulse=0.0;
    this.motor=false;this.reelSpeed=0.0;this.pull=zero();this.length=0.0;
    this.sampleMotion();this.a=this.g;this.v
}
fn fixedCount(dt) {
    this.clock+=dt;
    let n=((this.clock+1.0e-11)/this.h).floor().to_int();
    this.clock-=n.to_float()*this.h;
    if this.clock<0.0 {this.clock=0.0;}
    n
}

// Constant radius only. Implicit midpoint tangent plus a rotation on the
// sphere. The work of constant external acceleration equals the change
// in specific kinetic energy up to midpoint iteration error.
fn orbit(n,a,h) {
    let k=0.5*h/this.length;
    let vt=plane(this.v,n);
    let normal=dot(a,n);let lateral=plane(a,n);let u=vt;
    for j in 0..6 {
        let f=0.5*h/(1.0+k*k*dot(u,u));
        u=scale(plus(vt,scale(lateral,f)),1.0/(1.0+f*k*normal));
    }
    let arm=plus(n,scale(u,k));let factor=2.0/(1.0+k*k*dot(u,u));
    let dest=unit(diff(scale(arm,factor),n));
    let tmp=diff(scale(u,2.0),vt);
    this.v=plane(diff(tmp,scale(arm,k*factor*dot(tmp,u))),dest);
    this.p=plus(this.anchor,scale(dest,this.length));
}
// Rescaling the tangent during the changing-radius drift conserves
// angular momentum about the hook. Orbit supplies the entire curvature.
fn wind(n,a,h,start,finish,speed) {
    // Two external half-kicks around a torque-free drift. For linear
    // radius change the integral of 1/r^2 is h/(start*finish).
    let u=plane(plus(this.v,scale(a,0.5*h)),n);
    let speedT=mag(u);let angle=h*speedT/finish;
    let dest=n;let tangent=u;
    if speedT>1.0e-10 {
        dest=plus(scale(n,cos(angle)),scale(u,sin(angle)/speedT));
        tangent=diff(scale(u,cos(angle)),scale(n,speedT*sin(angle)));
    }
    this.length=finish;this.p=plus(this.anchor,scale(dest,finish));
    this.v=plus(scale(tangent,start/finish),scale(plane(a,dest),0.5*h));
    this.v=diff(this.v,scale(dest,speed));
}
fn integrateLine(a,c,h) {
    let n=radiusDir(this);let r=diff(this.p,this.anchor);
    let d=mag(r);let l=this.length;
    let radial=dot(this.v,n);
    let speed=this.reelSpeed;
    let next=if this.motor {limit(speed+c.reelAcceleration*h,0.0,c.maximumReelSpeed)} else {0.0};
    let finish=limit(l-next*h,limit(c.minLength,0.0,l),l);
    if finish<=c.minLength {next=0.0;}
    let rate=(l-finish)/h;
    let accel=limit((next-speed)/h,0.0,c.reelAcceleration);
    this.reelSpeed=next;
    let vt=plane(this.v,n);
    if d>=l-1.0e-9 && radial>= -speed-1.0e-7 && dot(a,n)+dot(vt,vt)/l+accel>=0.0 {
        if radial>0.0 {this.impulse=this.mass*radial;}
        if finish<l {this.wind(n,a,h,l,finish,next);}
        else {this.v=vt;this.orbit(n,a,h);}
        return;
    }
    // True slack. Intersect the ballistic path with the contracting sphere.
    let p1=ballistic(r,this.v,a,h);
    if mag(p1)<=finish {
        this.p=plus(this.anchor,p1);this.v=plus(this.v,scale(a,h));
        this.length=finish;return;
    }
    let lo=0.0;let hi=h;
    for j in 0..29 {
        let mid=0.5*(lo+hi);let q=ballistic(r,this.v,a,mid);
        let bound=l-rate*mid;
        if dot(q,q)>bound*bound {hi=mid;} else {lo=mid;}
    }
    n=unit(ballistic(r,this.v,a,hi));
    this.v=plus(this.v,scale(a,hi));
    this.impulse=this.mass*limit(dot(this.v,n)+rate,0.0,1.0e30);
    this.wind(n,a,h-hi,l-rate*hi,finish,next);
}
fn loads(c,stick,dive) {
    let a=this.g;
    if !this.linked {return a;}
    let n=radiusDir(this);
    if mag(stick)>0.0 {a=plus(a,scale(plane(cap(stick,1.0),n),c.steering));}
    if dive {a=plus(a,plane(vec3(0.0,0.0,-c.dive),n));}
    if c.assist && c.damping>0.0 {a=diff(a,scale(this.v,c.damping));}
    a
}
fn advance(c,stick,dive,planes,h) {
    let oldP=this.p;let oldV=this.v;
    this.impulse=0.0;this.tension=0.0;this.taut=false;
    let a=this.loads(c,stick,dive);
    let paid=this.length;let prior=this.reelSpeed;
    this.pull=zero();
    if this.linked {this.integrateLine(a,c,h);}
    else {this.p=ballistic(this.p,this.v,a,h);this.v=plus(this.v,scale(a,h));}
    if planes.len()>0 {this.contacts(oldP,oldV,planes,a,paid);}
    this.sampleMotion();
    if this.linked {
        let n=radiusDir(this);
        let load=dot(a,n)+dot(this.tangent,this.tangent)/this.length;
        if this.motor {load+=limit((this.reelSpeed-prior)/h,0.0,c.reelAcceleration);}
        this.taut=mag(diff(this.p,this.anchor))>=this.length-1.0e-8
            && radialSpeed(this)>= -this.reelSpeed-1.0e-7 && load>=0.0;
        if this.taut {
            this.tension=this.mass*load;
            // Diagnostic only. The winch never adds a second force.
            if this.motor && this.reelSpeed>0.0 {this.pull=scale(n,-load);}
        }
    }
    this.a=scale(diff(this.v,oldV),1.0/h);this.count+=1;
}

// ---- contact.rhai ----
// A contact describes the solid side of a plane, already expanded
// by the body support radius. Polygon acquisition belongs to the host.
fn barrier(p,normal,radius) {
    let n=unit(normal);
    #{n:n,b:dot(n,p)+radius}
}
fn stopIn(v,n) {
    let inward=dot(v,n);
    if inward<0.0 {diff(v,scale(n,inward))} else {v}
}
// Clip the whole displacement, not just the end point. A steep approach
// cannot pass through a thin face whose far side is already behind us.
fn contacts(oldP,oldV,planes,accel,paid) {
    let impacts=0;
    for pass in 0..4 {
        let first=1.01;let normal=zero();
        for w in planes {
            let start=dot(oldP,w.n)-w.b;
            let end=dot(this.p,w.n)-w.b;
            let wall=if start<0.0 {start} else {0.0};
            if end<wall-1.0e-10 {
                let toi=(start-wall)/(start-end);
                if toi<first {first=toi;normal=w.n;}
            }
        }
        if first>1.0 {break;}
        let segment=diff(this.p,oldP);
        let hit=plus(oldP,scale(segment,first));
        let tail=plane(scale(segment,1.0-first),normal);
        this.p=plus(hit,tail);
        this.v=stopIn(this.v,normal);
        impacts+=1;
    }
    if impacts==0 {return;}
    this.contacts+=impacts;
    if this.motor && this.length<paid {
        let achieved=mag(diff(this.p,this.anchor));
        if achieved>this.length+1.0e-8 {
            this.length=limit(achieved,this.length,paid);
            this.reelSpeed=0.0;
        }
    }
    this.solveLimits(oldP,planes);
    // A contact can remove energy, but may not create energy by lifting
    // a body to an expanding contact plane or beyond its allowed motion.
    let available=dot(oldV,oldV)+2.0*dot(accel,diff(this.p,oldP));
    if this.motor && this.length<paid {available=dot(this.v,this.v);}
    if available<0.0 {this.p=oldP;this.v=cap(this.v,mag(oldV));}
    else {this.v=cap(this.v,sqrt(available));}
}
// Alternating contact and ball projections, with the last feasible pose
// as the conservative fallback at a corner. Neither constraint pushes
// through the other. Only outward velocity is lost at a taut boundary.
fn solveLimits(safe,planes) {
    for pass in 0..12 {
        let changed=false;
        if this.linked {
            let r=diff(this.p,this.anchor);
            if mag(r)>this.length+1.0e-9 {
                this.p=plus(this.anchor,scale(unit(r),this.length));changed=true;
            }
        }
        for w in planes {
            let depth=limit(dot(safe,w.n),-1.0e12,w.b)-dot(this.p,w.n);
            if depth>1.0e-9 {this.p=plus(this.p,scale(w.n,depth));changed=true;}
        }
        if !changed {break;}
        if pass==11 {this.p=safe;}
    }
    for pass in 0..6 {
        let old=this.v;
        for w in planes {
            if dot(this.p,w.n)<=w.b+1.0e-7 {this.v=stopIn(this.v,w.n);}
        }
        if this.linked && mag(diff(this.p,this.anchor))>=this.length-1.0e-8 {
            let outward=radialSpeed(this);
            if outward>0.0 {this.v=diff(this.v,scale(radiusDir(this),outward));}
        }
        if mag(diff(old,this.v))<1.0e-9 {break;}
    }
}

// ---- targeting.rhai ----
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

// ---- queries.rhai ----
// RhaiHook shape tests. World mask 17 and result protocol are the
// same as the working Arc 1.6 probes. Zero handles never authorize hits.
fn worldRay(ped,a,b) { native_int("0xC22B06F181160A27",[a,b,17,ped,0]) }
fn readShape(h) {
    if h==0 {return [-1];}
    let found=out();let point=out();let normal=out();let actor=out();
    let state=native_int("0xAEF704E212175383",[h,found,point,normal,actor,false]);
    if state==1 {return [1];}
    if state!=2 {return [-1];}
    if !found.bool() {return [0];}
    let p=point.vec3();let n=normal.vec3();
    if !finite(p) || !finite(n) || mag(n)<0.80 || mag(n)>1.25 {return [-1];}
    [2,p,unit(n)]
}
fn beginFan(ped,eye,view,yaw,now) {
    this.fan=[];this.ranked=[];this.fanAt=now;
    let rays=searchFan(view,yaw,this.cfg.assist && this.cfg.autoAim);
    for i in 0..rays.len() {
        let ray=rays[i];
        let reach=if i==0 {198.0} else {155.0};
        let id=worldRay(ped,eye,plus(eye,scale(ray,reach)));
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
            if hit[0]==0 {
                job.visible=true;job.checked=now;this.ranked.push(job);
            }
            continue;
        }
        if hit[0]!=2 {continue;}
        let p=hit[1];let n=hit[2];
        if mag(diff(pos,p))<this.cfg.minLength || scoreHit(pos,v,view,stick,p,n,job.direct)<=0.0 {continue;}
        let from=plus(pos,vec3(0.0,0.0,0.34));
        let tip=plus(p,scale(n,0.085));
        if dot(diff(from,p),n)<0.02 {continue;}
        job.id=worldRay(ped,from,tip);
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
    let ray=diff(pos,this.sim.anchor);
    // A known wall is local to the hit. It is not an infinite plane
    // extending underneath a ledge or through the back of a bridge.
    if mag(plane(ray,this.face))<1.0 && dot(ray,this.face)>=0.0 && mag(ray)<range {
        planes.push(barrier(this.sim.anchor,this.face,cfg.bodyRadius+(cfg.halfHeight-cfg.bodyRadius)*abs(this.face.z)));
    }
    planes
}

// ---- bindings.rhai ----
// Existing RhaiHook input, projection and silk renderer bindings.
fn facing(rot) {
    let yaw = rot.z;
    vec3(-sin(yaw),cos(yaw),0.0)
}
fn readMove() {
    let x=0.0; let y=0.0;
    if this.analog {
        x=native_float("0xACD84A9C13C36472",[0,this.moveX]);
        y=-native_float("0xACD84A9C13C36472",[0,this.moveY]);
        if !(abs(x)>0.16 && abs(x)<1.05) {x=0.0;}
        if !(abs(y)>0.16 && abs(y)<1.05) {y=0.0;}
    }
    if key_down("W") {y=1.0;} else if key_down("S") {y=-1.0;}
    if key_down("D") {x=1.0;} else if key_down("A") {x=-1.0;}
    cap(vec3(x,y,0.0),1.0)
}
fn moveDir(dir,axes) {
    plus(scale(dir,axes.y),scale(vec3(dir.y,-dir.x,0.0),axes.x))
}
fn screen(point) {
    let x = out(); let y = out();
    if !native_bool("0x3374F13934AF2850",[point,x,y]) { return (); }
    let u=x.float(); let v=y.float();
    if u >= 0.0 && u <= 1.0 && v >= 0.0 && v <= 1.0 { return [u,v]; }
    ()
}
// Clip on the real wrist-to-anchor segment, including near-plane crossings.
// Perspective sends a 3D line to a 2D line. Only continue toward the
// viewport edge for a confirmed viewport exit with two
// distinct visible points. A near-axial strand has no reliable direction.
fn silk_exit(base,uv,hidden,start,fraction) {
    if uv[0]<0.001 || uv[0]>0.999 || uv[1]<0.001 || uv[1]>0.999 {return uv;}
    let x=uv[0]-base[0];let y=uv[1]-base[1];
    if x*x+y*y<0.000016 {return uv;}
    let rot=native_vec3("0x7A22D9359FD97A42",[2]);
    let eye=native_vec3("0x13D4BE90ACAD1FDA",[]);
    if !finite(eye) || !finite(rot) {return uv;}
    let forward=vec3(-sin(rot.z)*cos(rot.x),cos(rot.z)*cos(rot.x),sin(rot.x));
    let depth=dot(diff(hidden,eye),forward);
    let startZ=dot(diff(start,eye),forward);
    if startZ<=0.0 {return uv;}
    let q=1.0e6;
    if x>0.000001 {q=(1.0-uv[0])/x;} else if x< -0.000001 {q= -uv[0]/x;}
    if y>0.000001 {q=limit((1.0-uv[1])/y,0.0,q);} else if y< -0.000001 {q=limit(-uv[1]/y,0.0,q);}
    if depth>0.0 {
        // A point in front of the camera can fail the engine screen test
        // before reaching the viewport border. Continue only if the real
        // endpoint projects beyond that border by perspective division.
        if fraction<0.0001 || fraction>=1.0 {return uv;}
        let available=startZ*(1.0-fraction)/(fraction*depth);
        if q>available {return uv;}
    }
    [limit(uv[0]+q*x,0.0,1.0),limit(uv[1]+q*y,0.0,1.0)]
}
fn silk_border(origin,span,inside,outside,uv) {
    let from=inside;let to=outside;
    let base=uv;let hidden=plus(origin,scale(span,outside));
    for j in 0..16 {
        let t=(inside+outside)*0.5;
        let pt=screen(plus(origin,scale(span,t)));
        if pt==() {outside=t;} else {inside=t;uv=pt;}
    }
    silk_exit(base,uv,hidden,plus(origin,scale(span,from)),(inside-from)/(to-from))
}
fn silk(pos,hook,age,tension,seed) {
    let a=screen(pos);let b=screen(hook);
    let tip=if b!=() {1.0} else {0.0};
    let span=diff(hook,pos);
    if a==() || b==() {
        let part=if a!=() {0.0} else {1.0};
        let uv=if a!=() {a} else {b};
        if uv==() {
            for step in [0.001,0.002,0.004,0.008,0.016,0.032,0.064,0.125,0.25,0.5,0.75,0.875] {
                uv=screen(plus(pos,scale(span,step)));
                if uv!=() {part=step;break;}
            }
            if uv==() {return;}
        }
        if a==() {a=silk_border(pos,span,part,0.0,uv);}
        if b==() {b=silk_border(pos,span,part,1.0,uv);}
    }
    draw_silk([a[0],a[1],b[0],b[1],age,mag(diff(hook,pos)),tension,tip,seed]);
}
fn marker() {
    draw_rect(0.4965,0.4988,0.007,0.0024,"#c2fff6");
    draw_rect(0.4993,0.4938,0.0014,0.0124,"#c2fff6");
}
fn bracket(x,y) {
    for a in [-1.0,1.0] {
        draw_rect(x+0.0075*a-0.0006,y-0.0037,0.0012,0.0074,"#82ffdd");
        draw_rect(x-0.0021,y+0.0133*a-0.001,0.0042,0.002,"#82ffdd");
    }
}

// ---- grip.rhai ----
// Render-only. Never rotate the actor or write movement from a pose.
fn armBasis(ped) {
    if this.yaw {
        let angle=native_float("0x91D0AAF83DCF226A",[ped]);
        if abs(angle)<6.31 {return vec3(-sin(angle),cos(angle),0.0);}
    }
    if this.armForward!=() {this.armForward} else {this.dir}
}
fn sampleGrip(ped,pos,age,tumbling) {
    let forward=if tumbling {this.dir} else {this.armBasis(ped)};
    if !tumbling {this.armForward=forward;}
    let side=vec3(forward.y,-forward.x,0.0);
    if this.lead==0 {
        let chest=plus(pos,vec3(0.0,0.0,0.44));
        this.lead=if dot(diff(this.hook,chest),side)< -0.02 {3} else {4};
        this.handBone=if this.lead==3 {34606} else {7966};
    }
    if tumbling {this.palmLocal=();}
    if !this.bones || this.lead==0 {return ();}
    let wrist=native_vec3("0xBF1794B1E83F8039",[ped,this.handBone,zero()]);
    let offset=diff(wrist,pos);
    let valid=finite(wrist) && mag(offset)>0.035 && mag(offset)<1.48;
    // Follow a valid sample even during a fast change of pose. Only bridge a missing sample.
    // Never drive the IK solver from wrist feedback.
    if this.palmLocal!=() && !this.skipBone && !valid {
        this.skipBone=true;
        return this.palmLocal;
    }
    this.skipBone=false;
    this.palmLocal=if valid {offset} else {()};
    this.palmLocal
}

// Use the measured root. The game accepts a world-space IK point.
// Leave a little elbow bend and stop short of very close surfaces.
// Neither velocity, camera, cast age nor the free hand biases this ray.
fn aimGrip(ped,root,offset,age,tumbling) {
    if this.lead==0 {return ();}
    if tumbling {
        if offset==() {return ();}
        return plus(root,offset);
    }
    let side=vec3(this.armForward.y,-this.armForward.x,0.0);
    let sign=if this.lead==3 {-1.0} else {1.0};
    let socket=plus(scale(side,sign*0.184),vec3(0.0,0.0,0.44));
    let shoulder=plus(root,socket);
    let ray=diff(this.hook,shoulder);
    let span=mag(ray);
    if !finite(ray) || span<0.001 {return ();}
    let axis=scale(ray,1.0/span);
    let reach=limit(span-0.055,0.0,0.60);
    let target=plus(shoulder,scale(axis,reach));
    if this.ik {
        let reachRelative=diff(target,root);
        let localTarget=vec3(dot(reachRelative,side),dot(reachRelative,this.armForward),reachRelative.z);
        native("0x903113263CD8863E",[ped,this.lead,ped,-1,localTarget,0,75,125]);
    }
    if offset==() {return ();}
    plus(root,offset)
}

// ---- hud.rhai ----
// Endpoints are in world coordinates. RhaiHook exposes rectangles and
// text, so project, clip and rasterize the diagnostic arrows here.
fn d1(x) { ((x*10.0).round()/10.0).to_string() }
fn xyz(v) { d1(v.x)+"   "+d1(v.y)+"   "+d1(v.z) }
fn caption(t,x,y,color) {draw_text(t,x,y,#{size:15,color:color,shadow:true});}
fn pixel(pt,c,s) {
    draw_rect(pt[0]-s,pt[1]-s*1.77,2.0*s,3.54*s,c);
}
fn glyph(base,delta,color,label) {
    if mag(delta)<0.00001 {return;}
    let a=screen(base);if a==() {return;}
    let tip=screen(plus(base,delta));
    if tip==() {
        let lo=0.0;let hi=1.0;tip=a;
        for k in 0..8 {
            let mid=(lo+hi)*0.5;
            let pt=screen(plus(base,scale(delta,mid)));
            if pt==() {hi=mid;} else {lo=mid;tip=pt;}
        }
    }
    let dx=tip[0]-a[0];let dy=(tip[1]-a[1])/1.77778;
    let len=sqrt(dx*dx+dy*dy);
    if len<0.001 {return;}
    let steps=limit(len*360.0,3.0,42.0).to_int();
    for i in 0..steps {
        let f=i.to_float()/steps.to_float();
        pixel([a[0]+dx*f,a[1]+1.77778*dy*f],color,0.00145);
    }
    for sign in [-1.0,1.0] {
        for j in 1..5 {
            let t=0.002*j.to_float()/len;
            pixel([tip[0]-t*(dx+sign*dy*0.52),tip[1]-1.77778*t*(dy-sign*dx*0.52)],color,0.0016);
        }
    }
    caption(label,limit(tip[0]+0.006,0.01,0.93),limit(tip[1],0.01,0.88),color);
}
fn showPhysics(b,at,view,stick,dive,want,now,planes) {
    let live=b.linked;let c=this.cfg;
    let green="#53F689";let red="#FF5454";let blue="#509BFF";let yellow="#FFDA36";
    let white="#FFFFFF";let mint="#67EADA";
    let r=if live {diff(b.anchor,b.p)} else {zero()};
    let state=if !live {"FREE"} else if b.taut {"TAUT"} else {"SLACK"};
    let count=0;
    if !live {
        for hit in this.options {
            if eligibleHit(at,b.v,view,stick,hit,now)>0.0 {count+=1;}
        }
    }
    if this.project {
        if live {
            glyph(at,diff(b.anchor,at),white,"WEB");
            glyph(at,scale(unit(r),b.tension*c.forceScale),yellow,"T");
            glyph(at,scale(b.pull,b.mass*c.forceScale),red,"PULL");
            if now>=this.forecastAt {
                this.forecast=[];this.forecastAt=now+0.15;
                let copy=b;
                for k in 0..24 {
                    copy.advance(c,stick,dive,planes,0.025);
                    if k%2==1 {this.forecast.push([copy.p,ballistic(b.p,b.v,b.g,0.025*(k+1).to_float())]);}
                }
            }
            for pair in this.forecast {
                let s=screen(pair[0]);if s!=() {pixel(s,mint,0.0015);}
                let f=screen(pair[1]);if f!=() {pixel(f,"#FFAF70",0.0015);}
            }
        }
        glyph(at,scale(b.g,b.mass*c.forceScale),blue,"G");
        glyph(at,scale(b.v,c.velocityScale),green,"V");
    }
    let motor=if want {"DOWN"} else {"UP"};
    let name=if live {xyz(b.anchor)} else {"--"};
    let x=0.028;let y=0.099;
    draw_rect(0.018,y-0.015,0.335,0.394,"#091524DB");
    draw_rect(0.018,y-0.015,0.002,0.394,mint);
    caption("HIGHLINE   /   "+state+"     A "+motor+"     "+c.hz.to_int()+" Hz",x,y,mint);
    caption("Speed   "+d1(mag(b.v))+" m/s    "+d1(mag(b.v)*2.23693629)+" mph",x,y+0.028,green);
    caption("Velocity XYZ    "+xyz(b.v)+" m/s",x,y+0.054,green);
    caption("Radial    "+d1(radialSpeed(b))+" m/s     "+xyz(b.radial),x,y+0.080,white);
    caption("Tangent    "+d1(mag(b.tangent))+" m/s     "+xyz(b.tangent),x,y+0.106,white);
    caption("Pull    "+xyz(b.pull)+" m/s^2     "+d1(mag(b.pull)*b.mass)+" N",x,y+0.132,red);
    caption("Gravity    "+xyz(b.g)+" m/s^2",x,y+0.158,blue);
    caption("Passive tension    "+d1(b.tension)+" N",x,y+0.184,yellow);
    caption("Length    "+d1(b.length)+" m      Distance    "+d1(mag(r))+" m",x,y+0.210,white);
    caption("Anchor    "+name,x,y+0.236,white);
    caption("Net accel    "+xyz(b.a)+" m/s^2",x,y+0.262,white);
    caption("KE    "+d1(kinetic(b))+" J     PE    "+d1(potential(b))+" J",x,y+0.288,white);
    caption("Hits    "+count+"     Contacts    "+b.contacts+"     Error    "+d1(this.error)+" m",x,y+0.314,white);
    caption("0.6 s    Swing",x,y+0.344,mint);
    caption("Release",x+0.08,y+0.344,"#FFAF70");
}

// ---- outdoor.rhai ----
fn liveDevelopment(){true}
fn localSession(ped) {
    native_exists("0xBD224F14ACBC17C1") && native_exists("0xB8623387387D86A6") && native_exists("0x9616ACA1D6EF9966") &&
    !native_bool("0xBD224F14ACBC17C1",[]) && native_int("0xB8623387387D86A6",[ped])==0 && native_int("0x9616ACA1D6EF9966",[])==0
}
fn outdoor(ped) {
 if this.roofDeadline>0.0 && seconds()>this.roofDeadline {this.outside=true;return;}
 if !ped.valid || in_vehicle() || !localSession(ped) || !native_bool("0x0430B50DC8065BD9",[]) || !native_bool("0xAD4630A3414E9FF6",[ped]) {return;}
 if this.roofDeadline==0.0 {this.roofDeadline=seconds()+12.0;}
 let p=native_vec3("GET_ENTITY_COORDS",[ped,false]);
 if liveDevelopment() || mag(diff(p,vec3(-22.12,-926.37,184.4-L2b6)))>2.5 {
    this.outside=true;
    // Re-arm a manual reload only after the offline on-foot checks above.
    if !this.enabled {
        this.enabled=true;notify("Highline 4.4-L2b ON  |  Hold RT + A to reel");
    }
    return;
 }
 if native_bool("0x7F07AEBCA854B5CF",[ped,false]) {
    if !this.leave {native("0xE9500D321E10C3ED",[ped,true,false]);this.leave=true;}
    this.awake=seconds();return;
 }
 if seconds()-this.awake<0.65 {return;}
 let site=vec3(-34.0,-901.0,34.4-L2b2);
 if this.floorTest==0 {
   native("0x9D5FCC36F5C8DF0E",[site]);
   this.floorTest=worldRay(ped,plus(site,vec3(0.0,0.0,5.0)),diff(site,vec3(0.0,0.0,2.0)));return;
 }
 let result=readShape(this.floorTest);
 if result[0]==1 {return;}
 this.floorTest=0;
 if result[0]!=2 || result[2].z<0.94 || mag(diff(result[1],site))>0.45 {this.awake=seconds();return;}
 let dest=plus(result[1],vec3(0.0,0.0,1.03));
 native("0x53E25C7ADC65CCAE",[ped,dest,false,false,false,0.0]);
 if native_exists("0xBA3B9AE430D463F9") {native("0xBA3B9AE430D463F9",[ped,1.047]);}
 this.outside=true;this.enabled=true;this.actor=();this.lastPos=();
 log("Outdoor launch "+dest);notify("Highline 4.4-L2b Locking Winch ON   |   RT web   A pull   Release A to swing");
}
fn prepareRoof(){
 this.roofDeadline=0.0;this.outside=false;this.leave=false;this.awake=seconds();this.floorTest=0;
 for id in ["0x53E25C7ADC65CCAE","0xE9500D321E10C3ED","0x9D5FCC36F5C8DF0E","0x7F07AEBCA854B5CF","0xAD4630A3414E9FF6"] {if !native_exists(id) {this.outside=true;}}
}

// ---- adapter.rhai ----
// Preserve observed direction. Scale only plausible free-fall samples,
// never a reset, a stationary reading or a contradictory speed.
fn fallSpeed(measured,speed) {
    let sample=mag(measured);
    if sample>0.6 && speed>0.6 && speed<150.0 && abs(sample-speed)<0.12*speed {
        return scale(measured,speed/sample);
    }
    measured
}
// An engine contact can arrive before a capsule result. Recover only the
// velocity rejected twice by a solid during passive travel. No position
// correction or lasting plane. An ordinary catch and release are unchanged.
fn slideReaction(v,travel,period,solid,last) {
    if !solid || period<0.003 || period>0.06 || mag(v)<6.0 {return [v,()];}
    let observed=scale(travel,1.0/period);
    let lost=diff(v,observed);
    if !finite(observed) || mag(observed)>0.78*mag(v) || mag(lost)<4.0 {return [v,()];}
    let normal=unit(lost);
    if last==() || dot(normal,last)<0.92 {return [v,normal];}
    let outV=diff(v,scale(normal,limit(dot(v,normal),0.0,mag(lost))));
    [outV,()]
}
fn skinPoint(palm,v,dt) {
    if dt<=0.0 || dt>0.055 || !finite(v) {return palm;}
    diff(palm,cap(scale(v,dt),1.05))
}
// Host adapter for the Swing profile. One velocity output owns movement.
// Only the free-flight observer reads displacement to estimate momentum.
fn wipeQueries() {
    this.options=[];this.fan=[];this.ranked=[];this.fanAt= -10.0;this.look=zero();
    this.near=[];this.probes=[];this.forecast=[];this.forecastAt= -1.0;
}
fn clearPose() {
    this.lead=0;this.armForward=();this.palmLocal=();this.skipBone=false;
}
fn finishPull(pos,reason) {
    if this.attempt==() {return;}
    let d=this.attempt;
    log("HL44 summary / RT "+d.hit+" A+ "+d.at+" "+reason+" "+seconds()+" req "+d.req+" delta "+diff(pos,d.p)+" clearance "+d.gap+" airAt "+d.airAt+" blocked "+d.blocked+" pending "+d.pending+" invalid "+d.invalid+" assistTicks "+d.assisted);
    this.attempt=();
}
fn start() {
    this.attempt=();
    this.prepareRoof();this.owner=();this.enabled=false;this.ready=false;
    this.cfg=swingSettings();this.hud=this.cfg.showHud;
    this.gameClock=native_exists("0x030EFF3E882056A7") && native_exists("0x582C0998B0981713");
    this.tickNo= -1;this.stamp=0;this.prevStick=zero();this.missed=0.0;this.interval=0.0;
    this.last=seconds();this.nextToggle= -1.0;this.rbAt= -1.0;this.leftAt= -1.0;this.wasRB=false;this.wasLeft=false;this.toggleUntil= -1.0;this.keyToggle=false;
    this.dir=();this.lastDive=false;
    this.actor=();this.lastPos=();this.incoming=zero();this.freeAge=10.0;
    this.footJob=0;this.foot=();this.stride=false;this.rt=false;this.error=0.0;this.trace= -1.0;
    this.clearPose();this.wipeQueries();
    if !checkSettings(this.cfg) {notify("Highline settings invalid");return;}
    this.sim=bodyState(zero(),zero(),this.cfg);this.live=this.sim;
    this.moveX=joaat("INPUT_MOVE_LR");this.moveY=joaat("INPUT_MOVE_UD");
    this.attack=joaat("INPUT_ATTACK");this.altAttack=joaat("INPUT_ATTACK2");
    this.jump=joaat("INPUT_JUMP");this.sprint=joaat("INPUT_SPRINT");
    this.analog=native_exists("0xACD84A9C13C36472");
    this.project=native_exists("0x3374F13934AF2850");
    this.bones=native_exists("0xBF1794B1E83F8039");
    this.ik=native_exists("0x903113263CD8863E");
    this.yaw=native_exists("0x91D0AAF83DCF226A");
    // All hashes are checked against the local SDK when bundling.
    for id in ["GET_ENTITY_COORDS","0x91692E90E3664484","0x5EF7C058F31248D7","0xEB31C3C7A18DFDD6",
        "0xC22B06F181160A27","0x7075537FD7A862E4","0xAEF704E212175383",
        "0xD1F0E9882BD42914","0xF863094301664992","0x7A22D9359FD97A42","0x13D4BE90ACAD1FDA",
        "0x18AFB44582A4E077","0xA7E3A4AAB81B1688","0x0430B50DC8065BD9","0xB68DFF497791C813"] {
        if !native_exists(id) {log("Missing required binding "+id);notify("Highline unavailable. See RhaiHook.log");return;}
    }
    for k in ["PAD_RB","PAD_LEFT","PAD_RT","PAD_A","PAD_LB","PAD_DOWN","SPACE","SHIFT","F6","F7"] {key_down(k);}
    this.ready=true;
    notify("Highline Arc 4.4-L2b Locking Winch ready   |   RT web   |   RB + D-pad Left toggles");
    log("Highline 4.4-L2b Locking Winch ready / continuous / Hz "+this.cfg.hz+" / reel limit "+this.cfg.maximumReelSpeed);
}
fn restore(release) {
    if this.owner==() {return;}
    this.finishPull(this.live.p,"stop");
    let who=this.owner;
    let b=this.live;
    let keepNative=!this.cfg.customCollisionPrevention && b.motor;
    let v=b.unhook();
    // Restore per-actor gravity on RT up, shutdown, script reload, and
    // invalid gameplay transitions. No global physics changes.
    if !this.stride && native_bool("0xD1F0E9882BD42914",[who]) {
        native("0x5EF7C058F31248D7",[who,true]);
        if this.brace {native("0xA95AB1D54ED7C88F",[who,true]);}
        if release && !keepNative && finite(v) {native("0x91692E90E3664484",[who,v]);}
    }
    this.stride=false;this.owner=();this.live=b;this.sim=b;
    this.freeAge=if release {0.0} else {10.0};this.releaseV=v;
    this.incoming=v;this.error=0.0;this.clearPose();this.wipeQueries();
    log("Detach / handoff "+release+" / velocity "+v);
}
fn stop() {this.restore(true);hide();}
// The gait flags can persist in open air. Require a recent walkable floor
// under the character and expire it on a miss or a change of location.
fn floorBelow(pos,now) {
    if this.foot==() {return false;}
    // The native may retire handles before a callback. Reuse the last
    // stationary footprint only when the actor has not left that spot.
    let stationary=this.stride && mag(diff(pos,this.foot.origin))<0.02;
    if now-this.foot.at> (if stationary {0.6} else {0.17}) {return false;}
    let d=diff(pos,this.foot.p);
    d.z>=0.42 && d.z<=1.25 && d.x*d.x+d.y*d.y<0.81
}
fn watchFloor(ped,pos,now) {
    if this.footJob!=0 {
        let r=readShape(this.footJob);
        if r[0]==1 && now-this.footSince<=0.1 {return;}
        // An expired query handle gives no new information. A clear
        // result or a steep face invalidates support immediately.
        this.footJob=0;
        if r[0]==0 || r[0]==2 {this.foot=();}
        if r[0]==2 && r[2].z>=0.7 && now-this.footSince<=0.1 {
            this.foot=#{p:r[1],origin:this.footOrigin,at:this.footSince};
        }
    }
    this.footOrigin=pos;this.footSince=now;
    this.footJob=worldRay(ped,pos,diff(pos,vec3(0.0,0.0,1.28)));
}
fn latch(ped,pos,hit,now) {
    let b=bodyState(pos,this.incoming,this.cfg);
    if !b.bindLine(hit.p) {return;}
    this.live=b;this.sim=b;this.hook=b.anchor;this.face=hit.n;
    this.struck=now;this.trace=now;this.error=0.0;
    this.seed=sin(0.41*b.anchor.x+0.17*b.anchor.y+0.15*b.anchor.z)*3.14;
    this.clearPose();this.wipeQueries();
    this.sweep=();this.stepRate=0.0;this.departure=0.0;this.launchZ=pos.z;this.waitLift=0.0;this.driveV=zero();this.reject=();this.limiter=b.length;this.seatedAt=pos;this.still=0.0;this.reaction=false;this.returnRate=0.0;
    this.owner=ped;this.brace=false;
    // An inward run or a supported standing start can leave the line unloaded.
    // Keep the game's gait, gravity and controls until the line engages.
    let resting=mag(this.incoming)<0.36;
    this.stride=this.floorBelow(pos,now) && !native_bool("0xB68DFF497791C813",[ped])
        && !native_bool("0xA7E3A4AAB81B1688",[ped])
        && (resting || (radialSpeed(b)< -0.05 && ((native_exists("0xE890D75D3AD79003") && native_bool("0xE890D75D3AD79003",[ped]))
          || (native_exists("0xD3F03E97A81BA832") && native_bool("0xD3F03E97A81BA832",[ped])))));
    this.strideFirst=true;
    if !this.stride {this.takePhysics(ped);}
    log("Attach / anchor "+b.anchor+" / length "+b.length+" / incoming "+this.incoming+" / v "+b.v);
}
fn takePhysics(ped) {
    native("0x5EF7C058F31248D7",[ped,false]);
    // Keep normal ground departure available. The controller needs the
    // falling state to hand movement to physics during takeoff.
    this.brace=native_exists("0xA95AB1D54ED7C88F") && native_bool("0xB68DFF497791C813",[ped]) && !native_bool("0xA7E3A4AAB81B1688",[ped]);
    if this.brace {native("0xA95AB1D54ED7C88F",[ped,false]);}
}
fn observeFree(ped,pos,dt) {
    if this.lastPos==() {this.lastPos=pos;return;}
    if this.interval>dt {dt=this.interval;}
    let measured=scale(diff(pos,this.lastPos),1.0/dt);
    this.incoming=measured;
    if native_exists("0x0E3B205C046D5EFD") && native_exists("0x5ACC207E04945AEF")
       && native_bool("0x0E3B205C046D5EFD",[ped]) && !native_bool("0xB68DFF497791C813",[ped]) {
        this.incoming=fallSpeed(measured,native_float("0x5ACC207E04945AEF",[ped]));
    }
    // Prefer the exact launch over the chord average during an immediate
    // airborne recast only when the observed motion agrees with it.
    if this.freeAge<0.22 && native_bool("0xB68DFF497791C813",[ped]) {
        this.freeAge+=dt;
        let v=plus(this.releaseV,scale(this.live.g,this.freeAge));
        if mag(diff(v,measured))<0.20+this.cfg.gravity*dt {this.incoming=v;}
        else {this.freeAge=10.0;}
    } else {this.freeAge=10.0;}
}
// Authoritative full steps plus a read-only remainder sample. Commit the
// remainder at input edges to avoid retroactively applying a new force.
fn catchUp(old,dt,planes) {
    let c=this.cfg;
    let missed=limit(this.interval-dt,0.0,0.075);
    if missed>0.003 && old.count>0 {
        for k in 0..10 {
            if missed<=1.0e-8 {break;}
            let h=limit(missed,0.0,old.h);
            old.advance(c,this.prevStick,this.lastDive,planes,h);
            missed-=h;
        }
        old.clock=0.0;return old;
    }
    ()
}
// A step requires a completed, unobstructed capsule corridor at all
// three heights. Do not spend time accumulated during a stall or a hitch.
fn clearStep(ped,pos,u,now,distance) {
    let c=this.cfg;let ready=false;
    if this.sweep!=() {
        let job=this.sweep;let pending=false;let blocked=false;
        for i in 0..job.ids.len() {
            if job.ids[i]==0 {continue;}
            let hit=readShape(job.ids[i]);
            if hit[0]==1 {pending=true;}
            else if hit[0]==0 {job.ids[i]=0;}
            else {
                blocked=true;
                if hit[0]==2 {this.attempt.blocked+=1;} else {this.attempt.invalid+=1;}
            }
        }
        let delta=diff(pos,job.p);let along=dot(delta,job.u);
        let fresh=now-job.at<0.105 && along>= -0.025 && along+distance<=job.span
            && mag(plane(delta,job.u))+distance*mag(diff(u,job.u))<0.045;
        if fresh && pending && !blocked {this.attempt.pending+=1;this.sweep=job;return false;}
        ready=fresh && !pending && !blocked;
    }
    let span=limit(mag(diff(this.hook,pos))-c.minLength,0.0,0.64);
    let ids=[];this.sweep=();
    let offset=c.halfHeight-c.bodyRadius;
    let base=0.09-offset;
    if this.floorBelow(pos,now) && u.z>0.0 {
        base=limit(this.foot.p.z-pos.z+c.bodyRadius+0.075,base,0.0);
    }
    for z in [base,0.0,offset] {
        let a=plus(pos,vec3(0.0,0.0,z));
        let id=native_int("0x7075537FD7A862E4",[a,plus(a,scale(u,span)),c.bodyRadius+0.05,17,ped,0]);
        if id==0 {this.attempt.invalid+=1;return false;}
        ids.push(id);
    }
    this.sweep=#{ids:ids,p:pos,u:u,span:span,at:now};
    ready
}
fn directPull(ped,pos,b,dt,now,stick,dive,planes,actual,period,sensed) {
    let c=this.cfg;let u=unit(diff(b.anchor,pos));
    let remaining=limit(actual-c.minLength,0.0,1.0e6);
    let top=limit(sqrt(2.0*c.reelAcceleration*remaining),0.0,c.maximumReelSpeed);
    let rate=limit(this.stepRate+c.reelAcceleration*dt,0.0,top);
    let step=limit(rate*dt,0.0,limit(remaining,0.0,0.27));
    for w in planes {
        let into= -dot(u,w.n);
        if into>0.0001 {step=limit((dot(pos,w.n)-w.b)/into,0.0,step);}
    }
    for ctl in [this.moveX,this.moveY,this.jump,this.sprint] {
        native("0xF863094301664992",[0,ctl,true]);
    }
    // Legacy checked steps are opt-in.
    let next=pos;
    if step<=0.000001 && remaining>0.001 {this.attempt.blocked+=1;}
    if step/dt>mag(this.attempt.req) && (this.attempt.airAt==() || mag(this.attempt.req)==0.0) {this.attempt.req=scale(u,step/dt);}
    let pendingBefore=this.attempt.pending;
    if step>0.000001 && this.clearStep(ped,pos,u,now,step) {
        native("0x53E25C7ADC65CCAE",[ped,plus(pos,scale(u,step)),true,true,false,0.0]);
        next=native_vec3("GET_ENTITY_COORDS",[ped,false]);
        if !finite(next) {this.restore(false);return;}
    }
    let achieved=mag(diff(b.anchor,next));
    let progress=limit(actual-achieved,0.0,step);
    this.stepRate=if achieved<=c.minLength+0.00001 {0.0} else if this.attempt.pending>pendingBefore {this.stepRate} else {progress/dt};
    b.p=next;b.length=limit(achieved,c.minLength,1.0e6);b.clock=0.0;
    let previous=b.v;b.v=scale(u,if progress>0.0 {this.stepRate} else {0.0});b.a=scale(diff(b.v,previous),1.0/dt);
    b.setMotor(true,c);b.reelSpeed=this.stepRate;b.sampleMotion();
    b.taut=true;b.impulse=0.0;b.pull=scale(u,limit(dot(diff(b.a,b.g),u),0.0,1.0e4));
    b.tension=b.mass*mag(b.pull);
    this.limiter=b.length;this.live=b;this.sim=b;this.driveV=b.v;
    this.reaction=false;this.still=0.0;this.returnRate=0.0;
    this.renderDt=0.0;this.displayLine(ped,next,now,b,stick,dive,true,planes,b.v);
}
// L2: GTA resolves the velocity command against its own world.
fn tug(ped,pos,dt,now,stick,dive) {
    let c=this.cfg;let b=this.live;
    let delta=diff(b.anchor,pos);let u=unit(delta);
    let remaining=limit(mag(delta)-c.minLength,0.0,1.0e6);
    let grounded=this.floorBelow(pos,now) && !native_bool("0xB68DFF497791C813",[ped]);
    if !b.motor {
        this.stepRate=limit(dot(b.v,u),0.0,c.maximumReelSpeed);
        log("HL44 tug / grounded "+grounded+" / anchor "+b.anchor);
    }
    let top=limit(sqrt(2.0*c.reelAcceleration*remaining),0.0,c.maximumReelSpeed);
    let lift=grounded && delta.z>0.15 && remaining>0.25;
    this.stepRate=limit(this.stepRate+c.reelAcceleration*dt,if lift && top>5.0 {5.0} else {0.0},top);
    let tangent=scale(plane(b.v,u),limit(1.0-3.0*dt,0.0,1.0));
    let cmd=plus(scale(u,this.stepRate),tangent);
    if lift && cmd.z<4.0 {cmd.z=limit(4.0,0.0,top);}
    cmd=cap(cmd,c.maximumReelSpeed);
    if !finite(cmd) {this.restore(false);return;}
    for ctl in [this.moveX,this.moveY,this.jump,this.sprint] {
        native("0xF863094301664992",[0,ctl,true]);
    }
    b.p=pos;b.length=limit(mag(delta),c.minLength,1.0e6);b.clock=0.0;
    b.a=scale(diff(cmd,b.v),1.0/dt);b.v=cmd;b.setMotor(true,c);
    b.reelSpeed=dot(cmd,u);b.taut=true;b.sampleMotion();
    b.pull=scale(u,limit(dot(diff(b.a,b.g),u),0.0,1.0e4));b.tension=b.mass*mag(b.pull);
    // Correct sustained under-travel along the rope only. No stored impulse.
    let span=if this.interval>dt {this.interval} else {dt};
    let along=dot(diff(pos,this.seatedAt),u)/span;
    let deficit=dot(cmd,u)-along;
    let assist=if remaining>1.0 && now-this.attempt.at>0.05 && span<=0.08 {
        limit((deficit-0.6)*3.0,0.0,12.0)
    } else {0.0};
    this.seatedAt=pos;this.limiter=b.length;this.live=b;this.sim=b;this.driveV=cmd;
    this.still=0.0;this.reaction=false;this.returnRate=0.0;this.reject=();
    if this.attempt.airAt==() || mag(this.attempt.req)==0.0 {this.attempt.req=cmd;}
    native("0x91692E90E3664484",[ped,cmd]);
    if assist>0.0 && native_exists("0xACCB24C8CE258313") {
        native("0xACCB24C8CE258313",[ped,0,scale(u,assist),false,false,true,false]);
        this.attempt.assisted+=1;
    }
    this.renderDt=dt;this.displayLine(ped,pos,now,b,stick,dive,true,[],cmd);
}
fn drive(ped,pos,dt,now,stick,dive,want) {
    let c=this.cfg;
    if !want {this.finishPull(pos,"A-");}
    else {
        let air=native_bool("0xB68DFF497791C813",[ped]);
        if this.attempt==() {
            let gap=if this.floorBelow(pos,now) {pos.z-this.foot.p.z-c.halfHeight} else {()};
            this.attempt=#{hit:this.live.anchor,at:now,p:pos,req:zero(),gap:gap,airAt:(),blocked:0,pending:0,invalid:0,assisted:0};
            log("HL44 A+ "+pos+" clearance "+gap);
        }
        if air && this.attempt.airAt==() {this.attempt.airAt=now-this.attempt.at;}
    }
    if this.stride {
        let g=this.live;
        let period=if this.interval>dt {this.interval} else {dt};
        if !this.strideFirst {
            let estimate=scale(diff(pos,this.seatedAt),1.0/period);
            if finite(estimate) && mag(estimate)<18.0 {g.v=estimate;}
        }
        this.strideFirst=false;
        this.seatedAt=pos;g.p=pos;g.sampleMotion();
        let idleAllowance=if mag(g.v)<0.36 {0.012} else {0.0001};
        let inside=mag(diff(pos,g.anchor))<=g.length+idleAllowance;
        let future=plus(pos,scale(g.v,dt));
        let resting=mag(g.v)<0.36;
        let clear=mag(diff(future,g.anchor))<g.length-0.00001 || resting;
        if !want && !dive && inside && clear && this.floorBelow(pos,now) && !native_bool("0xB68DFF497791C813",[ped])
            && !native_bool("0xA7E3A4AAB81B1688",[ped]) {
            g.tension=0.0;g.impulse=0.0;g.taut=false;
            g.a=scale(diff(g.v,this.live.v),1.0/period);
            this.live=g;this.sim=g;this.error=0.0;
            this.displayLine(ped,pos,now,g,stick,dive,false,[],g.v);
            return;
        }
        // This sample already includes every elapsed ground interval.
        // Do not integrate them again on transition to the pendulum.
        this.stride=false;this.interval=0.0;
        if !inside {g.solveLimits(this.live.p,[]);g.sampleMotion();}
        this.live=g;this.sim=g;this.takePhysics(ped);
    }
    let b=this.sim;let old=this.live;
    if !c.customCollisionPrevention && want {
        this.tug(ped,pos,dt,now,stick,dive);return;
    }
    let planes=if c.customCollisionPrevention {this.contactsAt(ped,pos,old.v,now)} else {[]};
    if !c.customCollisionPrevention && old.motor {
        // Lock at actual A-up position. Use observed travel after native impacts.
        let elapsedStep=if this.interval>dt {this.interval} else {dt};
        old.p=pos;old.clock=0.0;old.v=cap(scale(diff(pos,this.seatedAt),1.0/elapsedStep),c.maximumReelSpeed);
        old.length=limit(mag(diff(pos,old.anchor)),c.minLength,1.0e6);
        old.sampleMotion();this.limiter=old.length;b=old;this.interval=0.0;
    }
    // A sustained grounded obstruction can have no sweep hit (walking
    // controller or a railing). Infer support only from consecutive actual
    // positions. Never touch an airborne, moving or newly attached body.
    let period=if this.interval>dt {this.interval} else {dt};
    let solid=native_exists("0x38B06F0020E78AE1") && native_bool("0x38B06F0020E78AE1",[ped]);
    let travel=diff(pos,this.seatedAt);
    this.presentation=if period>=0.003 && period<=0.06 {scale(travel,1.0/period)} else {zero()};
    let response=if c.customCollisionPrevention {slideReaction(old.v,travel,period,solid,this.reject)} else {[old.v,()]};
    this.reject=response[1];
    if mag(diff(old.v,response[0]))>0.00001 {
        old.v=response[0];old.clock=0.0;old.contacts+=1;old.sampleMotion();b=old;
    }
    this.seatedAt=pos;
    let sensed=scale(travel,1.0/period);
    let ask=mag(this.driveV);
    let speed=dot(sensed,unit(this.driveV));
    let resisted=c.customCollisionPrevention && period<=0.10 && ask>0.025 && speed<0.55*ask;
    if resisted {this.still+=period;} else {this.still=0.0;}
    this.reaction=this.still>=0.075;
    if this.reaction && this.attempt!=() && this.still-period<0.075 {this.attempt.blocked+=1;}
    if this.reaction && this.still-period<0.075 {
        log("Winch rejected / request "+this.driveV+" / observed "+sensed+" / contact "+solid);
    }
    // Predict missed time only until the next trustworthy observation.
    if !this.reaction {
        let caught=this.catchUp(old,dt,planes);
        if caught!=() {old=caught;b=old;}
    }
    this.prevStick=stick;
    this.error=mag(diff(pos,old.p));
    let actual=mag(diff(pos,old.anchor));
    let edge=want!=old.motor;
    if edge || !want {
        this.sweep=();this.stepRate=0.0;this.departure=0.0;this.waitLift=0.0;this.launchZ=pos.z;
    }
    // A grounded start gets a checked step immediately, even while walking.
    if want && this.departure==0.0 && actual>c.minLength && this.floorBelow(pos,now)
       && !native_bool("0xB68DFF497791C813",[ped]) && !native_bool("0x0E3B205C046D5EFD",[ped]) {
        if edge || resisted || (mag(sensed)<2.0 && now-this.attempt.at<0.18) {
            this.departure=period;
            this.stepRate=limit(dot(sensed,unit(diff(old.anchor,pos))),0.0,c.maximumReelSpeed);
        }
    }
    if want && this.departure>0.0 {
        this.directPull(ped,pos,old,dt,now,stick,dive,planes,actual,period,sensed);
        return;
    }
    let missed=old.motor && actual>old.length+0.00001 && old.length<this.limiter;
    if missed {
        old.length=limit(actual,old.length,this.limiter);
        // Never accumulate powered speed against a rejected shortening.
        let paid=limit((this.limiter-actual)/period,0.0,c.maximumReelSpeed);
        old.reelSpeed=limit(old.reelSpeed,0.0,paid);
        let n=radiusDir(old);
        if radialSpeed(old)< -paid {old.v=diff(plane(old.v,n),scale(n,paid));}
    }
    if this.reaction {
        // Remove only unsupported velocity along the measured deficit.
        let lost=diff(old.v,sensed);let axis=unit(lost);
        old.v=diff(old.v,scale(axis,limit(dot(old.v,axis),0.0,mag(lost))));
        old.reelSpeed=0.0;
    }
    if edge || missed || this.reaction || this.error>0.025 || old.contacts!=b.contacts || this.lastDive!=dive {
        let previous=old.p;
        old.p=pos;old.clock=0.0;
        if !(edge && !want) {old.solveLimits(previous,planes);}
        old.sampleMotion();b=old;
    }
    this.limiter=old.length;
    if edge {
        log("Motor "+want+" / pos "+b.p+" / v "+b.v+" / radial "+radialSpeed(b)+" / length "+b.length);
        this.forecastAt= -1.0;
    }
    let reconciled=if this.error>0.025 {b.p} else {old.p};
    b.setMotor(want,c);
    if edge && !want {this.limiter=b.length;this.returnRate=0.0;}
    let total=b.fixedCount(dt);
    for j in 0..total {b.advance(c,stick,dive,planes,b.h);}
    let live=b;
    if b.clock>1.0e-10 {live.advance(c,stick,dive,planes,b.clock);}
    live.clock=0.0;
    if !finite(live.v) || !finite(live.p) {
        log("Invalid body state");this.restore(true);this.enabled=false;return;
    }
    this.sim=b;this.live=live;this.lastDive=dive;
    // Match the integrated chord with a velocity, never a coordinate
    // write. Continuous momentum lives in live.v, not the chord average.
    // Keep a missed host displacement separate from the integrated
    // chord. Resolve an overstretched web over several callbacks instead
    // of demanding an unbounded one-frame correction through an obstacle.
    let cmd=scale(diff(live.p,reconciled),1.0/dt);
    // Smooth out actor-side delays, only along an overstretched radius.
    // The limited correction is never stored as momentum or passed to RT up.
    let stretch=limit(actual-this.limiter,0.0,1.0e4);
    let desired=limit(stretch/(0.12+dt),0.0,6.0);
    this.returnRate=limit(desired,0.0,this.returnRate+dt*25.0);
    if this.returnRate>0.0 {
        cmd=plus(cmd,scale(unit(diff(live.anchor,pos)),this.returnRate));
    }
    for w in planes {
        let gap=limit(dot(pos,w.n)-w.b,0.0,1.0e9);
        let normal=dot(cmd,w.n);
        if normal< -gap/dt {cmd=plus(cmd,scale(w.n,-gap/dt-normal));}
    }
    for ctl in [this.moveX,this.moveY,this.jump,this.sprint] {
        native("0xF863094301664992",[0,ctl,true]);
    }
    if want && (this.attempt.airAt==() || mag(this.attempt.req)==0.0) {this.attempt.req=cmd;}
    this.driveV=cmd;
    if this.reaction && live.motor {
        // The chord remains a bounded probe. Commit only observed motion.
        live.p=pos;live.length=this.limiter;live.v=old.v;live.reelSpeed=0.0;
        live.sampleMotion();this.live=live;this.sim=live;
    }
    native("0x91692E90E3664484",[ped,cmd]);
    this.renderDt=dt;this.displayLine(ped,pos,now,live,stick,dive,want,planes,cmd);
}
fn displayLine(ped,pos,now,live,stick,dive,want,planes,cmd) {
    let tumble=native_bool("0xA7E3A4AAB81B1688",[ped]);
    let wrist=this.sampleGrip(ped,pos,now-this.struck,tumble);
    let palm=this.aimGrip(ped,pos,wrist,now-this.struck,tumble);
    if this.project && palm!=() {
        // Rendered camera and wrist use adjacent game frames. Reproject
        // at the presentation time, independent of missed script callbacks.
        let strand=palm;
        if !this.stride && !tumble && this.contains("renderDt") {
            // A nearby sweep may be well ahead of the actual impact. Use
            // measured motion here so a pending wall does not snap the
            // wrist forward or keep moving it after the actor is blocked.
            let speed=if planes.len()>0 {this.presentation} else {live.v};
            strand=skinPoint(palm,speed,this.renderDt);
        }
        silk(strand,live.anchor,now-this.struck,if live.taut {1.0} else {0.06},this.seed);
    }
    if this.hud {this.showPhysics(live,pos,this.dir,stick,dive,want,now,planes);}
    let status=if want {"PULL"} else if live.taut {"TAUT"} else {"SLACK"};
    draw_text(status+"    |    Hold A to pull    Release RT to let go",0.327,0.89);
    if this.hud && now>=this.trace {
        log("Body / "+status+" / pos "+pos+" / velocity "+live.v+" / command "+cmd+" / length "+live.length+" / distance "+mag(diff(live.p,live.anchor))+" / tension "+live.tension+" / drift "+this.error);
        this.trace=now+0.65;
    }
}
fn tick() {
    if !this.ready {return;}
    if !this.outside && !this.enabled && this.owner==() {this.outdoor(player());}
    let now=seconds();let elapsed=now-this.last;this.last=now;
    let rb=key_down("PAD_RB");let left=key_down("PAD_LEFT");
    let rbEdge=(rb && !this.wasRB) || key_pressed("PAD_RB");
    let leftEdge=(left && !this.wasLeft) || key_pressed("PAD_LEFT");
    if rbEdge {this.rbAt=now;log("HL44 RB down");}
    if leftEdge {this.leftAt=now;log("HL44 Left down");}
    let combo=(leftEdge && (rb || now-this.rbAt<=0.22)) ||
              (rbEdge && (left || now-this.leftAt<=0.22));
    this.wasRB=rb;this.wasLeft=left;
    let f6=key_down("F6");
    let toggle=combo || (f6 && !this.keyToggle) || key_pressed("F6");
    this.keyToggle=f6;
    if now<this.toggleUntil {draw_text(if this.enabled {"HIGHLINE ON"} else {"HIGHLINE OFF"},0.43,0.78);}
    if toggle && now>=this.nextToggle {
        this.rbAt= -1.0;this.leftAt= -1.0;this.toggleUntil=now+2.0;this.nextToggle=now+0.24;this.restore(true);this.enabled=!this.enabled;this.outside=true;
        this.rt=false;this.lastPos=();this.actor=();this.wipeQueries();
        notify(if this.enabled {"Physics ON   |   RT web   Hold A to pull   Release A to lock"} else {"Highline OFF"});
        log("Toggle / enabled "+this.enabled);return;
    }
    if !this.enabled {return;}
    if key_pressed("F7") || (rb && !left && key_pressed("PAD_DOWN")) {
        this.hud=!this.hud;this.forecastAt= -1.0;
        notify(if this.hud {"Physics debug ON"} else {"Physics debug OFF"});
    }
    let ped=player();
    if !ped.valid || in_vehicle() || native_bool("0x18AFB44582A4E077",[ped]) {
        this.restore(false);this.actor=();this.lastPos=();this.rt=false;this.wipeQueries();return;
    }
    if this.actor!=ped {
        this.restore(false);this.actor=ped;this.lastPos=();this.freeAge=10.0;
        this.wipeQueries();this.rt=false;
    }
    let held=key_down("PAD_RT") || key_down("SPACE");
    // Suppress native jump before A-down, including anchor acquisition.
    if held {
        native("0xF863094301664992",[0,this.jump,true]);
        native("0xF863094301664992",[0,this.sprint,true]);
    }
    let want=key_down("PAD_A") || key_down("SHIFT");
    let pos=native_vec3("GET_ENTITY_COORDS",[ped,false]);
    if !finite(pos) {this.restore(false);this.lastPos=();return;}
    this.interval=0.0;this.missed=0.0;
    if this.gameClock {
        let frame=native_int("0x030EFF3E882056A7",[]);
        let stamp=native_int("0x582C0998B0981713",[]);
        let gap=(stamp-this.stamp).to_float()*0.001;
        if this.tickNo>=0 && frame-this.tickNo>1 && gap>0.0 && gap<=0.12 && elapsed<0.2 {
            this.interval=gap;
        }
        this.tickNo=frame;this.stamp=stamp;
    }
    if !held && this.live.linked {
        this.finishPull(pos,if want {"RT-"} else {"A-/RT-"});
        log("HL44 RT- "+pos);
        if !this.cfg.customCollisionPrevention && this.live.motor {
            // Leave the engine's current velocity untouched, including impacts.
            let h=native_float("0xEB31C3C7A18DFDD6",[]);
            if this.interval>h {h=this.interval;}
            if h>0.0 {this.live.v=cap(scale(diff(pos,this.seatedAt),1.0/h),this.cfg.maximumReelSpeed);}
            this.restore(true);this.rt=false;this.lastPos=pos;return;
        }
        // Account only for whole missing host callbacks before RT-up.
        // Keep the last accepted contact velocity when motion was blocked.
        let releaseDt=native_float("0xEB31C3C7A18DFDD6",[]);
        if !this.reaction && releaseDt>0.0 && this.interval-releaseDt>0.003
            && native_bool("0x0430B50DC8065BD9",[]) {
            let planes=if this.cfg.customCollisionPrevention {this.contactsAt(ped,pos,this.live.v,now)} else {[]};
            let caught=this.catchUp(this.live,releaseDt,planes);
            if caught!=() && finite(caught.v) {this.live=caught;}
        }
        if !this.stride && releaseDt>0.0 && this.live.motor {
            let observed=mag(diff(pos,this.live.anchor));
            if observed>this.live.length+0.001 && observed>=this.limiter-0.001 {
                this.live.v=plane(this.live.v,radiusDir(this.live));
            }
        }
        this.restore(true);this.rt=false;this.lastPos=pos;
        return;
    }
    let dt=native_float("0xEB31C3C7A18DFDD6",[]);
    if elapsed>0.25 || !(dt>0.0 && dt<=0.12) || !native_bool("0x0430B50DC8065BD9",[]) {
        this.lastPos=pos;return;
    }
    let rot=native_vec3("0x7A22D9359FD97A42",[2]);
    let camera=finite(rot);
    if camera {this.dir=facing(rot);}
    else if this.dir==() {this.dir=vec3(0.0,1.0,0.0);}
    let gaitCheck=!this.live.linked && !want && !native_bool("0xB68DFF497791C813",[ped])
        && ((native_exists("0xE890D75D3AD79003") && native_bool("0xE890D75D3AD79003",[ped]))
         || (native_exists("0xD3F03E97A81BA832") && native_bool("0xD3F03E97A81BA832",[ped])));
    if gaitCheck || (held && (want || this.stride || !this.live.linked)) {
        this.watchFloor(ped,pos,now);
    } else {this.foot=();this.footJob=0;}
    let axes=this.readMove();let stick=moveDir(this.dir,axes);
    let dive=key_down("PAD_LB") || key_down("C");
    native("0xF863094301664992",[0,this.attack,true]);
    native("0xF863094301664992",[0,this.altAttack,true]);
    if !this.live.linked {
        let sampled=this.lastPos!=();
        this.observeFree(ped,pos,dt);
        if held && !this.rt {this.wipeQueries();}
        let view=this.dir;
        if camera {
            view=scale(this.dir,cos(rot.x));view.z=sin(rot.x);
            let eye=native_vec3("0x13D4BE90ACAD1FDA",[]);
            if finite(eye) && mag(diff(pos,eye))<42.0 {
                let hit=this.scanAnchors(ped,pos,eye,view,this.dir,stick,this.incoming,now,held);
                if hit!=() {
                    if this.project {
                        let xy=screen(hit.p);if xy!=() {bracket(xy[0],xy[1]);}
                    }
                    if held && sampled {this.latch(ped,pos,hit,now);}
                }
            }
        }
        if !this.live.linked {
            marker();
            if this.hud {this.showPhysics(bodyState(pos,this.incoming,this.cfg),pos,view,stick,dive,want,now,[]);}
            draw_text(if held {"Seeking clear anchor"} else {"RT web    RB + D-pad Down debug"},0.38,0.89);
        }
    }
    this.lastPos=pos;this.rt=held;
    if this.live.linked {this.drive(ped,pos,dt,now,stick,dive,want);}
}
