// Highline 4.4-L5-P34.8 Locking Winch / game 1794606036 / RhaiHook 0.1.0

// ---- settings.rhai ----
// Highline 4.4-L5-P33 locking winch. SI units, +Z up.
fn swingSettings() {
    #{bodyStabilization:true,airbornePosing:true,winchTuning:false,bodyTelemetry:true,
      bodyFrequency:4.0,angularAccel:32.0,maxTurnRate:3.5,winchPower:160000.0,winchAccel:110.0,
      eyeHeight:0.69, eyeFrequency:34.0, eyePrediction:0.004, mouseGain:0.13,
      firstPersonArms:true,webCastAnimation:true,enhancedWebRendering:true,
      windAudio:true,windVolume:0.42,webAudio:true,dynamicFov:true,accelerationEffects:true,firstPersonHellfire:true,
      eyeSpeedFov:true, eyeFov:75.0, eyeMaxFov:90.0,
      cameraSmoothing:true, customCamera:true, inputSmoothing:true, performanceLogging:true, diagnosticMode:false,
      steerOn:0.18, steerOff:0.10, steerTime:0.05, dropoutTime:0.075,
      pivotTime:0.092, turnTime:0.032, lookAhead:0.006, fovTime:0.14, turnAccel:72.0,
      hellfire:true, solarShot:true, solarCharge:2.0, solarRadius:0.18, solarMaxRadius:0.50,
      solarSpeed:54.0, solarMaxSpeed:90.0, solarLife:6.0, solarPower:3.0, solarMaxPower:7.5,
      handCannon:true, impactGore:true, controlledSwingPose:true, customCollisionPrevention:false, mass:80.0, gravity:9.81, swingGravity:14.7, releaseRiseKnee:18.0, releaseRiseRange:18.0, hz:120.0, launchSpeed:24.0, startReelSpeed:16.0, boostSeconds:0.16, approachBrake:27.0, approachGain:2.4, swingBudget:52.0, boostSpeed:42.0, boostAcceleration:180.0, baseReelSpeed:20.0, poweredAcceleration:100.0, maximumReelSpeed:18.0, reelAcceleration:40.0, minLength:2.0,
      steering:26.0, dive:90.0, damping:0.0, autoAim:false, autoForward:0.0,
      autoUp:0.0, elasticity:0.0, assist:false, showHud:false,
      velocityScale:0.23, forceScale:0.003, bodyRadius:0.39, halfHeight:0.91}
}
fn checkSettings(c) {
    // An elastic rope, auto launch or automatic thrust would change the
    // physical model. Reject incompatible settings instead of ignoring them.
    c.bodyFrequency>0.0 && c.angularAccel>0.0 && c.maxTurnRate>0.0 && c.winchPower>0.0 && c.winchAccel>0.0
    && c.steerOn>c.steerOff && c.steerOff>=0.0 && c.steerOn<1.0 && c.steerTime>0.0 && c.mass>0.0 && c.gravity>=0.0 && c.maximumReelSpeed>0.0 && c.reelAcceleration>0.0 && c.minLength>=0.20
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
      audit:false,windJ:0.0,catchJ:0.0,otherJ:0.0,driftJ:0.0,linked:false,length:0.0,taut:false,tension:0.0,impulse:0.0,contacts:0,
      radial:zero(),tangent:v,pull:zero(),motor:false,motorTarget:0.0,reelSpeed:0.0,motorForce:0.0,clock:0.0,count:0,h:1.0/c.hz}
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
    if !this.motor {this.motorTarget=0.0;this.motorForce=0.0;this.reelSpeed=0.0;this.pull=zero();}
    if lock {
        let n=radiusDir(this);let tangent=plane(this.v,n);
        let d=mag(diff(this.p,this.anchor));
        let support=dot(this.g,n)+dot(tangent,tangent)/limit(d,0.001,1.0e9);
        // Intentional gameplay brake. Lock at the attained radius only
        // when a tensile reaction can support the body. Never push it out.
        if d>=c.minLength-1.0e-8 && support>=0.0 {
            this.length=limit(d,c.minLength,this.length);this.v=tangent;this.taut=true;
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
    this.motor=false;this.motorTarget=0.0;this.motorForce=0.0;this.reelSpeed=0.0;this.pull=zero();this.length=0.0;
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
        let nextU=scale(plus(vt,scale(lateral,f)),1.0/(1.0+f*k*normal));
        if nextU.x==u.x && nextU.y==u.y && nextU.z==u.z {break;}
        u=nextU;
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
    if this.audit {
        // Work on a contracting sphere: angular momentum gain, changing
        // radial speed, and radial load against the applied acceleration.
        let radial=dot(this.v,n);
        let ratio=start/finish;
        let closing=limit(-radial,0.0,1.0e6);
        this.catchJ-=0.5*this.mass*(radial*radial-closing*closing);
        this.windJ+=this.mass*(0.5*(speedT*speedT*(ratio*ratio-1.0)+speed*speed-closing*closing)
            +0.5*(start-finish)*dot(a,plus(n,dest)));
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
    // Motor target survives contact. The physical drum follows it with
    // bounded acceleration; passive tension and catches are independent.
    if this.motor {
        this.motorTarget=limit(this.motorTarget+c.reelAcceleration*h,0.0,c.maximumReelSpeed);
    }
    let next=if this.motor {limit(speed+c.reelAcceleration*h,0.0,this.motorTarget)} else {0.0};
    let finish=limit(l-0.5*(speed+next)*h,limit(c.minLength,0.0,l),l);
    if finish<=c.minLength {next=0.0;}
    let rate=(l-finish)/h;
    let accel=limit((next-speed)/h,0.0,c.reelAcceleration);
    this.reelSpeed=next;
    let vt=plane(this.v,n);
    if d>=l-1.0e-9 && radial>= -speed-1.0e-7 && dot(a,n)+dot(vt,vt)/l+accel>=0.0 {
        if radial>0.0 {this.impulse=this.mass*radial;}
        if finish<l {this.wind(n,a,h,l,finish,next);}
        else {
            if this.audit {this.catchJ-=0.5*this.mass*radial*radial;}
            this.v=vt;this.orbit(n,a,h);
        }
        return;
    }
    // True slack. Intersect the ballistic path with the contracting sphere.
    let p1=ballistic(r,this.v,a,h);
    if mag(p1)<=finish {
        this.p=plus(this.anchor,p1);this.v=plus(this.v,scale(a,h));
        this.length=finish;return;
    }
    let lo=0.0;let hi=h;
    let c0=dot(r,r)-l*l;let c1=2.0*(dot(r,this.v)+l*rate);
    let c2=dot(this.v,this.v)+dot(r,a)-rate*rate;
    let c3=dot(this.v,a);let c4=0.25*dot(a,a);
    for j in 0..29 {
        let mid=0.5*(lo+hi);
        if (((c4*mid+c3)*mid+c2)*mid+c1)*mid+c0>0.0 {hi=mid;} else {lo=mid;}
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
    if mag(stick)>0.0 {
        // Camera-relative thrust cannot pay out cable or pull radially.
        // Recover steering authority at oblique angles without normalizing
        // a near-zero projection or changing the stick's analog magnitude.
        let axis=cap(stick,1.0);
        let steer=plane(axis,n);
        let boost=limit(mag(axis)/limit(mag(steer),0.001,1.0),1.0,1.6);
        // Lean across the current arc at speed, without braking the forward component.
        let travel=plane(this.v,n);
        let side=plane(steer,unit(travel));
        let lean=limit((mag(travel)-4.0)/20.0,0.0,1.0);
        a=plus(a,scale(plus(steer,scale(side,0.45*lean)),c.steering*boost));
    }
    if dive {a=plus(a,plane(vec3(0.0,0.0,-c.dive),n));}
    if c.assist && c.damping>0.0 {a=diff(a,scale(this.v,c.damping));}
    a
}
fn advance(c,stick,dive,planes,h) {
    let oldP=this.p;let oldV=this.v;
    this.impulse=0.0;this.tension=0.0;this.taut=false;
    let a=this.loads(c,stick,dive);
    let paid=this.length;let prior=this.reelSpeed;
    this.pull=zero();this.motorForce=0.0;
    let accounted=this.windJ+this.catchJ;
    if this.linked {this.integrateLine(a,c,h);}
    else {this.p=ballistic(this.p,this.v,a,h);this.v=plus(this.v,scale(a,h));}
    if this.audit {
        let dx=diff(this.p,oldP);
        let change=0.5*this.mass*(dot(this.v,this.v)-dot(oldV,oldV));
        this.otherJ+=this.mass*dot(diff(a,this.g),dx);
        this.driftJ+=change-this.mass*dot(a,dx)-(this.windJ+this.catchJ-accounted);
    }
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
            if this.motor && this.reelSpeed>0.0 {
                this.motorForce=this.mass*limit((this.reelSpeed-prior)/h,0.0,c.reelAcceleration);
                this.pull=scale(n,-load);
            }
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

// ---- vehicle.rhai ----
// Convert the actual surface hit to the vehicle's frame once. Reconstruct
// from that point every tick, including rotation about the vehicle origin.
fn vehiclePin(actor,p) {
    if !actor.valid || !native_exists("0xA03313B33C26950B") ||
        !native_bool("0xD1F0E9882BD42914",[actor]) ||
        !native_bool("0xA03313B33C26950B",[actor]) {return ();}
    if !native_exists("0x4F1ED7B7E7660CD7") || !native_exists("0xD3651963B68394E5") ||
        !native_exists("0x6DEF2C9A2589560C") {return false;}
    let offset=native_vec3("0xD3651963B68394E5",[actor,p]);
    if !finite(offset) || mag(offset)>25.0 {return false;}
    let test=native_vec3("0x4F1ED7B7E7660CD7",[actor,offset]);
    if !finite(test) || mag(diff(test,p))>0.15 {return false;}
    #{car:actor,offset:offset,model:native_int("0x6DEF2C9A2589560C",[actor])}
}
fn pinPosition(pin) {
    if !native_bool("0xD1F0E9882BD42914",[pin.car]) ||
       !native_bool("0xA03313B33C26950B",[pin.car]) ||
       native_int("0x6DEF2C9A2589560C",[pin.car])!=pin.model {return ();}
    let point=native_vec3("0x4F1ED7B7E7660CD7",[pin.car,pin.offset]);
    if finite(point) {point} else {()}
}
fn updatePin(dt) {
    let point=this.pinPosition(this.pin);
    if point==() {return false;}
    let delta=diff(point,this.hook);
    if mag(delta)>0.5+110.0*dt {return false;}
    this.pinVelocity=cap(scale(delta,1.0/dt),110.0);
    this.hook=point;this.live.anchor=point;
    true
}

// Match the pin's outward travel only when tension can tow the player.
// Powered closing speed is relative to the car, never a cap on world speed.
fn towDrive(ped,pos,b,cmd,want,stopped,now) {
    let span=diff(b.anchor,pos);let distance=mag(span);
    let gap=distance-this.paid;
    if stopped || gap< -0.06 || distance<0.1 {
        this.towActive=false;return zero();
    }
    let onRoad=this.supported || (!native_bool("0xB68DFF497791C813",[ped]) &&
        !native_bool("0x0E3B205C046D5EFD",[ped]) && !native_bool("0xA7E3A4AAB81B1688",[ped]) &&
        native_exists("0x4C80A64DFE011982") && native_bool("0x4C80A64DFE011982",[ped]));
    let up=if this.supported {this.foot.normal} else {vec3(0.0,0.0,1.0)};
    let axis=if onRoad {plane(span,up)} else {span};
    if mag(axis)<0.3 {return zero();}
    let toward=unit(axis);
    let away=dot(this.pinVelocity,toward);
    let recovery=limit(gap*4.0,0.0,12.0);
    let wind=if want && distance>this.cfg.minLength+0.1 {b.reelSpeed} else {0.0};
    let target=away+wind+recovery;
    let pulling=target>0.5 && (away>0.5 || wind>0.0 || gap>0.12);
    let add=zero();
    if pulling {
        // Correct only a shortfall. Never double the solver's tow or remove coasting.
        add=scale(toward,limit(target-dot(cmd,toward),0.0,60.0));
        if onRoad && this.towStart<0.0 {
            this.towStart=now;
            if native_exists("0x0F1DF8CF8EFCEE52") {native("0x0F1DF8CF8EFCEE52",[ped]);}
        }
    }
    if onRoad {
        // Low bumpers should not drive the player down into the pavement.
        let lift=if pulling && now-this.towStart<0.30 {limit(target*0.50,1.5,6.5)} else {0.0};
        add=plus(add,scale(up,limit(lift-dot(cmd,up),0.0,90.0)));
    }
    if now>=this.towTrace || pulling!=this.towActive {
        log("Vehicle tow "+pulling+" A "+want+" car "+away+" reel "+wind+" gap "+gap+" closing "+this.achieved+" road "+onRoad);
        this.towTrace=now+0.75;
    }
    this.towActive=pulling;
    add
}

// ---- bindings.rhai ----
// Existing RhaiHook input, projection and silk renderer bindings.
fn facing(rot) {
    let yaw = rot.z;
    vec3(-sin(yaw),cos(yaw),0.0)
}
fn blendGain(dt,tau) {
    if tau<=0.0 {return 1.0;}
    1.0-exp(-dt/tau)
}
fn readMove(dt) {
    this.sinceEdge+=dt;
    let x=0.0;let y=0.0;let source=0;
    // Prefer the unsuppressed pair. Never mix axes across channels.
    if this.unboundMove && this.live.linked {
        x=native_float("0x13ADF63AA47B2F63",[0,this.moveX]);
        y=-native_float("0x13ADF63AA47B2F63",[0,this.moveY]);
        if abs(x)<=1.05 && abs(y)<=1.05 && x*x+y*y>0.0001 {source=1;}
    }
    if source==0 && this.analog {
        x=native_float("0xACD84A9C13C36472",[0,this.moveX]);
        y=-native_float("0xACD84A9C13C36472",[0,this.moveY]);
        if abs(x)<=1.05 && abs(y)<=1.05 && x*x+y*y>0.0001 {source=2;}
    }
    if source==0 {
        if this.activeStick {this.counts[1]+=1;}
        this.quiet+=dt;x=0.0;y=0.0;
        // Several missed frames are common even without changing channel.
        // Bridge the first, decay during the grace period, then expire.
        if this.activeStick && this.cfg.inputSmoothing && this.quiet<this.cfg.dropoutTime {
            let fade=1.0-blendGain(limit(this.quiet-0.032,0.0,0.1),0.055);
            x=this.rawStick.x*fade;y=this.rawStick.y*fade;
        }
    } else {
        if this.moveSource!=source {this.counts[2]+=1;}
        this.moveSource=source;this.quiet=0.0;this.rawStick=vec3(x,y,0.0);
    }
    let radius=sqrt(x*x+y*y);
    let bridging=source==0 && this.cfg.inputSmoothing && this.quiet<this.cfg.dropoutTime;
    let on=if this.activeStick {bridging || radius>this.cfg.steerOff} else {radius>=this.cfg.steerOn};
    if on!=this.activeStick {
        this.counts[0]+=1;
        if this.live.linked {
            if this.sinceEdge<0.05 {this.counts[9]+=1;}
            this.sinceEdge=0.0;
        }
        this.activeStick=on;
    }
    if !on {x=0.0;y=0.0;}
    else {
        let gain=limit((radius-this.cfg.steerOff)/(1.0-this.cfg.steerOff),0.0,1.0)/radius;
        x*=gain;y*=gain;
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
    for j in 0..10 {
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
// Screen-space reticle. Outline stays visible against sky and walls.
fn marker(held,now) {
    let ink="#10171f";
    let bright=if held {"#65ffcd"} else if sin(now*5.0)>0.0 {"#ffffff"} else {"#e2fff9"};
    for sign in [-1.0,1.0] {
        let x=0.5+sign*0.0075;let y=0.5+sign*0.0133;
        draw_rect(x-0.004,0.4972,0.008,0.0056,ink);
        draw_rect(0.4984,y-0.0071,0.0032,0.0142,ink);
        draw_rect(x-0.0033,0.4986,0.0066,0.0028,bright);
        draw_rect(0.4992,y-0.0058,0.0016,0.0116,bright);
    }
    draw_rect(0.498,0.4964,0.004,0.0072,ink);
    draw_rect(0.499,0.4982,0.002,0.0036,bright);
}
fn bracket(x,y) {
    for a in [-1.0,1.0] {
        draw_rect(x+0.0075*a-0.0006,y-0.0037,0.0012,0.0074,"#82ffdd");
        draw_rect(x-0.0021,y+0.0133*a-0.001,0.0042,0.002,"#82ffdd");
    }
}

// ---- orbit.rhai ----
// Independent yaw/pitch, in the same radians as the final rendered view.
fn initOrbit() {
    this.initEyes();
    this.orbit=0;this.orbitOK=true;this.orbitUntil= -1.0;this.boomRay=0;
    this.haveFov=native_exists("0x311391AF095691A5") && native_exists("0x77262BD6D89991A6");
    this.lookX=joaat("INPUT_LOOK_LR");
    for id in ["0x1B6BD1B0CCD7EE98","0x2802AEBAB1981F49","0x3AC92C60BBEA0759","0x611B6219061182BE","0x89B028FBEAC52BA8","0xB7CB1BED799F158E","0xD81D29F467466460","0xE1AF7095FB508868","0xF52878E69C20597E"] {
        if !native_exists(id) {this.orbitOK=false;log("Orbit unavailable "+id);break;}
    }
}
fn endOrbit() {
    if this.fpId!=0 || this.fpHidden!=() {this.closeEyes();}
    if this.orbit==0 {return;}
    let id=this.orbit;this.orbit=0;this.boomRay=0;this.orbitUntil= -1.0;
    if native_bool("0x89B028FBEAC52BA8",[id]) {
        if native_bool("0x3AC92C60BBEA0759",[id]) {
            native("0x1B6BD1B0CCD7EE98",[false,false,0,true,false,0]);
        }
        native("0x2802AEBAB1981F49",[id,false]);
    }
    log("Orbit released");
}
fn orbitAxis(control) {
    let v=0.0;
    if this.analog {v=native_float("0xACD84A9C13C36472",[0,control]);}
    if abs(v)<0.01 && this.unboundMove {v=native_float("0x13ADF63AA47B2F63",[0,control]);}
    if !(abs(v)>0.10 && abs(v)<=1.05) {return 0.0;}
    v*limit((abs(v)-0.10)/0.90,0.0,1.0)/abs(v)
}
// Follow travel without copying high-frequency ragdoll displacement.
// Critically damped position and velocity observer; never feeds the body.
fn followPivot(raw,h) {
    if !this.cfg.cameraSmoothing || h<=0.0 || this.orbit==0 || h>0.09 || mag(diff(raw,this.followAt))>7.5 {
        this.followAt=raw;this.followV=zero();return raw;
    }
    let predicted=plus(this.followAt,scale(this.followV,h));
    let error=diff(raw,predicted);
    let gain=blendGain(h,this.cfg.pivotTime);
    this.followV=cap(plus(this.followV,scale(error,gain*gain/h)),85.0);
    let lag=cap(scale(error,(1.0-gain)*(1.0-gain)),limit(this.boom*0.20,0.04,0.80));
    this.followAt=diff(raw,lag);
    plus(this.followAt,cap(scale(this.followV,this.cfg.lookAhead),0.22))
}
fn airOrbit(ped,pos,rot,dt,now) {
    if !this.cfg.customCamera {this.endOrbit();return;}
    if !this.orbitOK {return;}
    let airborne=this.riding || this.actualAir || this.actualFall || now<this.flightUntil;
    let tumble=this.actualRag;
    if airborne || (tumble && (this.live.linked || this.orbit!=0 || key_down("PAD_RT"))) {
        this.orbitUntil=now+0.18;
    } else if now>this.orbitUntil {this.endOrbit();return;}
    if this.riding {pos=this.ridePos;}
    let pivot=this.followPivot(plus(pos,vec3(0.0,0.0,0.55)),dt);
    if this.orbit==0 {
        if !native_bool("0xB7CB1BED799F158E",[]) {return;}
        let eye=native_vec3("0x13D4BE90ACAD1FDA",[]);
        let fov=native_float("0xE1AF7095FB508868",[]);
        if !finite(eye) || !(fov>0.01 && fov<179.0) {return;}
        let id=native_int("0xD81D29F467466460",[joaat("DEFAULT_SCRIPTED_CAMERA"),eye,rot,fov,true,2]);
        if id<=0 || !native_bool("0x89B028FBEAC52BA8",[id]) {
            this.orbitOK=false;log("Orbit creation failed "+id);return;
        }
        this.turn=zero();this.fov=fov;this.fovAt=now;this.goalFov=fov;this.orbit=id;this.orbitYaw=rot.z;this.orbitPitch=rot.x;
        this.boom=limit(mag(diff(eye,pivot)),0.45,4.2);this.clearBoom=this.boom;this.orbitStart=now;
        native("0x1B6BD1B0CCD7EE98",[true,false,0,true,false,0]);
        log("Orbit start "+id+" fov "+fov);
    } else if !native_bool("0x89B028FBEAC52BA8",[this.orbit]) ||
        (now-this.orbitStart>0.35 && !native_bool("0x3AC92C60BBEA0759",[this.orbit])) {
        this.endOrbit();this.orbitOK=false;log("Orbit lost");return;
    }
    let x=this.orbitAxis(this.lookX);
    let y=this.orbitAxis(this.lookY);
    let rate=vec3(x*3.8,y*2.8,0.0);
    if this.cfg.cameraSmoothing {
        let change=scale(diff(rate,this.turn),blendGain(dt,this.cfg.turnTime));
        rate=plus(this.turn,cap(change,this.cfg.turnAccel*dt));
    }
    this.turn=rate;
    this.orbitYaw-=rate.x*dt;
    this.orbitPitch=limit(this.orbitPitch-rate.y*dt,-1.5706,1.5706);
    if this.haveFov {
        if now>=this.fovAt {
            this.fovAt=now+0.20;
            let target=native_float("0x311391AF095691A5",[]);
            if target>0.01 && target<179.0 && target>this.fov*0.65 && target<this.fov*1.5 {this.goalFov=target;}
        }
        if abs(this.goalFov-this.fov)>0.0005 {
            let gain=if this.cfg.cameraSmoothing {blendGain(dt,this.cfg.fovTime)} else {1.0};
            this.fov+=(this.goalFov-this.fov)*gain;
            native("0x77262BD6D89991A6",[this.orbit,this.fov]);
        }
    }
    let angles=vec3(this.orbitPitch,0.0,this.orbitYaw);
    let view=scale(facing(angles),cos(angles.x));view.z=sin(angles.x);
    // Only shorten the camera arm near scenery. Never touch the cable.
    if this.boomRay!=0 {
        let hit=readShape(this.boomRay);
        if hit[0]!=1 || now-this.boomAt>0.1 {
            this.boomRay=0;
            if hit[0]==2 && mag(diff(pivot,this.boomOrigin))<2.0 && dot(view,this.boomView)>0.97 {
                this.clearBoom=limit(mag(diff(hit[1],this.boomOrigin))-0.25,0.25,4.2);
                if this.boom>this.clearBoom {this.boom=this.clearBoom;}
            }
            else if hit[0]==0 {this.clearBoom=4.2;}
        }
    }
    this.boom+=(this.clearBoom-this.boom)*blendGain(dt,0.16);
    if this.boomRay==0 {
        this.boomOrigin=pivot;this.boomView=view;this.boomAt=now;
        this.boomRay=worldRay(ped,pivot,diff(pivot,scale(view,4.45)));
    }
    native("0x611B6219061182BE",[this.orbit,diff(pivot,scale(view,this.boom)),false]);
    native("0xF52878E69C20597E",[this.orbit,angles,2,false]);
}

// ---- eyes.rhai ----
// P33. A presentation-only rig. No joint, task or entity orientation inputs.
fn initEyes() {
    this.initHands();
    this.firstPerson=true;this.fpId=0;this.fpHidden=();this.fpRetry=0.0;
    this.fpPrev=();this.fpRay=0;this.fpResets=0;this.fpRows=[];this.fpSample=0.0;
    this.fpFlush=0.0;this.fpLocalAt=0.0;this.fpProbe=0.0;this.fpPlane=();
    this.fpMouse=native_exists("0xD81D48E75A8E2B98");
    this.fpCanRead=native_exists("0xD560FCBB94ED0EE3");
    this.fpSafe=native_exists("0x805BFB3500369134") && native_exists("0x37B27ED0E86B4B03");
}
fn flushEyes() {
    if this.fpRows.len()>0 {log("HL33 camera "+this.fpRows);this.fpRows=[];}
}
fn closeEyes() {
    let id=this.fpId;
    if id!=0 {
        if native_bool("0x89B028FBEAC52BA8",[id]) {
            if native_bool("0x3AC92C60BBEA0759",[id]) {native("0x1B6BD1B0CCD7EE98",[false,false,0,true,false,0]);}
            native("0x2802AEBAB1981F49",[id,false]);
        }
        this.fpId=0;this.fpPrev=();this.fpRay=0;this.fpPlane=();
    }
    if this.fpHidden!=() {
        let who=this.fpHidden;
        if native_bool("0xD1F0E9882BD42914",[who]) {native("0x37B27ED0E86B4B03",[who,true]);}
        this.fpHidden=();
    }
    this.flushEyes();
}
fn openEyes(ped,pos,now) {
    if now<this.fpRetry || !this.orbitOK || !this.fpSafe {return;}
    this.fpRetry=now+0.25;
    if !localSession(ped) || !native_bool("0xB7CB1BED799F158E",[]) {return;}
    let rot=native_vec3("0x7A22D9359FD97A42",[2]);
    let base=native_float("0xE1AF7095FB508868",[]);
    if !finite(rot) || !(base>0.01 && base<179.0) {return;}
    this.fpOriginal=rot;this.fpBase=base;this.fpFov=base;this.fpVertical=false;this.fpChecks=0;
    this.flipGrace=0.0;this.levelEye=false;
    this.fpYaw=rot.z;this.fpPitch=limit(rot.x,-1.5533,1.5533);
    this.fpAngles=vec3(this.fpPitch,0.0,this.fpYaw);
    this.fpEye=plus(pos,vec3(0.0,0.0,this.cfg.eyeHeight));
    let previous=native_vec3("0x13D4BE90ACAD1FDA",[]);
    this.zoomOffset=zero();
    if finite(previous) && mag(diff(previous,this.fpEye))<7.0 {
        this.zoomOffset=diff(previous,this.fpEye);
        this.fpEye=previous;
    }
    let id=native_int("0xD81D29F467466460",[joaat("DEFAULT_SCRIPTED_CAMERA"),this.fpEye,this.fpAngles,base,true,2]);
    if id<=0 || !native_bool("0x89B028FBEAC52BA8",[id]) {return;}
    this.fpId=id;this.wipeQueries();this.fpStart=now;this.fpLast=now;this.fpLocalAt=now+0.35;this.fpProbe=now;
    if native_bool("0x805BFB3500369134",[ped]) {
        this.fpHidden=ped;native("0x37B27ED0E86B4B03",[ped,false]);
    }
    native("0x1B6BD1B0CCD7EE98",[true,false,0,true,false,0]);
    this.fpFlush=now+4.0;this.fpRetry=0.0;
}
fn eyeLook(h,x,y,mouse) {
    let yaw=if mouse {x*this.cfg.mouseGain} else {x*3.8*h};
    // Permit both poles during flight. A short grace spans RT handoff and
    // single-frame contact reports. Keep the eye independent of pelvis roll.
    if this.actualAir || this.actualFall || (this.live.linked && !this.stride) {
        this.flipGrace=0.12;
    } else {this.flipGrace=max(0.0,this.flipGrace-h);}
    let flying=this.flipGrace>0.0;
    let rate=if flying {2.8+1.388790205*ease((abs(y)-0.7)/0.3)} else {2.8};
    let pitch=if mouse {y*this.cfg.mouseGain} else {y*rate*h};
    this.fpYaw-=yaw;
    if flying {
        this.levelEye=false;
        this.fpPitch-=pitch;
        if this.fpPitch>3.141592654 {this.fpPitch-=6.283185307;}
        if this.fpPitch< -3.141592654 {this.fpPitch+=6.283185307;}
    } else {
        if abs(this.fpPitch)>1.5533 {this.levelEye=true;}
        if this.levelEye && (abs(this.fpPitch)>1.5533 || abs(y)<0.01) {
            this.fpPitch-=limit(this.fpPitch,-6.0*h,6.0*h);
            if abs(this.fpPitch)<0.001 {this.levelEye=false;}
        } else {
            this.levelEye=false;
            this.fpPitch=limit(this.fpPitch-pitch,-1.5533,1.5533);
        }
    }
    // Signed cosine carries aim through inversion without a yaw snap.
    this.fpAngles=vec3(this.fpPitch,0.0,this.fpYaw);
    this.fpRight=vec3(cos(this.fpYaw),sin(this.fpYaw),0.0);
    this.fpForward=scale(facing(this.fpAngles),cos(this.fpPitch));this.fpForward.z=sin(this.fpPitch);
    this.fpUp=cross(this.fpRight,this.fpForward);
}
// Exact critically damped residual about a moving target. Bound corrections
// in meters, so a slow frame cannot park the eye behind the character.
fn eyeTrack(p,h) {
    let target=plus(p,vec3(0.0,0.0,this.cfg.eyeHeight));
    if this.fpPrev==() || h<=0.0 || h>0.16 || mag(diff(p,this.fpPrev))>max(4.0,160.0*h) {
        this.fpRoot=target;this.fpVelocity=zero();this.fpTrackV=zero();this.fpResets+=1;
    } else {
        let measured=cap(scale(diff(p,this.fpPrev),1.0/h),150.0);
        this.fpVelocity=plus(this.fpVelocity,scale(diff(measured,this.fpVelocity),blendGain(h,0.033)));
        let v=this.fpVelocity;
        let w=this.cfg.eyeFrequency;let decay=exp(-w*h);
        let e=diff(plus(this.fpRoot,scale(v,h)),target);
        let rel=diff(this.fpTrackV,v);
        let c=plus(rel,scale(e,w));
        this.fpRoot=plus(target,cap(scale(plus(e,scale(c,h)),decay),0.19));
        this.fpTrackV=plus(v,cap(scale(diff(rel,scale(c,w*h)),decay),18.0));
    }
    this.fpPrev=p;this.fpTarget=target;
    plus(this.fpRoot,cap(scale(this.fpVelocity,this.cfg.eyePrediction),0.09))
}
fn eyeClear(ped,p,eye,now) {
    // At most one asynchronous root-to-eye probe in flight. Reuse only a
    // nearby contact plane, never a stale hit from the previous building.
    if this.fpRay!=0 {
        let hit=readShape(this.fpRay);
        if hit[0]!=1 || now-this.fpRayAt>0.09 {
            this.fpRay=0;
            if hit[0]==2 && finite(hit[1]) && finite(hit[2]) && mag(hit[2])>0.8 {
                this.fpPlane=hit[1];this.fpNormal=unit(hit[2]);this.fpUntil=now+0.08;
            } else if hit[0]==0 {this.fpPlane=();}
        }
    }
    if this.fpRay==0 && now>=this.fpProbe {
        let arm=diff(eye,p);
        let tip=plus(eye,plus(scale(unit(arm),0.14),scale(this.fpForward,0.13)));
        this.fpRay=if this.sphereSweep {
            native_int("0xF608CDCF55A4837C",[p,tip,0.115,17,ped,0])
        } else {worldRay(ped,p,tip)};
        this.fpRayAt=now;
        this.fpProbe=now+if mag(this.fpVelocity)<0.35 {0.055} else {0.0};
    }
    if this.fpPlane!=() && now<=this.fpUntil && mag(diff(eye,this.fpPlane))<1.25 {
        let n=this.fpNormal;let dist=dot(diff(eye,this.fpPlane),n);
        if dist<0.13 && dot(diff(p,this.fpPlane),n)>=0.0 {eye=plus(eye,scale(n,limit(0.13-dist,0.0,this.cfg.eyeHeight)));}
    }
    eye
}
fn eyeFov(h,now) {
    if !this.haveFov || !this.project {return;}
    // Confirm degree units AND vertical projection against an actual
    // normalized screen offset before changing the scripted lens.
    if !this.fpVertical && this.fpChecks<8 && now-this.fpStart>0.12 && this.fpBase>15.0 && this.fpBase<130.0 {
        this.fpChecks+=1;
        let rot=native_vec3("0x7A22D9359FD97A42",[2]);
        let dir=scale(facing(rot),cos(rot.x));dir.z=sin(rot.x);
        let up=cross(vec3(cos(rot.z),sin(rot.z),0.0),dir);
        let mid=plus(native_vec3("0x13D4BE90ACAD1FDA",[]),scale(dir,5.0));
        let uv=screen(plus(mid,scale(up,0.8)));
        let a=this.fpBase*0.00872664626;
        this.fpVertical=uv!=() && abs(0.5-uv[1]-0.08*cos(a)/sin(a))<0.022;
    }
    if !this.fpVertical {return;}
    let target=this.cfg.eyeFov+if this.cfg.dynamicFov && this.cfg.eyeSpeedFov {lensRise(mag(this.fpVelocity))}else{0.0};
    let next=this.fpFov+(target-this.fpFov)*blendGain(h,0.26);
    if abs(next-this.fpFov)>0.002 {
        this.fpFov=next;native("0x77262BD6D89991A6",[this.fpId,next]);
    }
}
fn eyeAxis(axis,mouse) {
    if !mouse {return this.orbitAxis(axis);}
    let x=if this.analog {native_float("0xACD84A9C13C36472",[0,axis])} else {0.0};
    if x==0.0 && this.unboundMove {x=native_float("0x13ADF63AA47B2F63",[0,axis]);}
    limit(x,-1.0,1.0)
}
fn eyeFrame(ped,p,dt,now) {
    let begin=seconds();
    if this.fpId==0 {this.openEyes(ped,p,now);if this.fpId==0 {return;}}
    if now-this.fpLast>0.25 {this.fpPrev=();this.fpRay=0;this.fpPlane=();}
    this.fpLast=now;
    if now>=this.fpLocalAt {
        this.fpLocalAt=now+0.35;
        if !localSession(ped) || !native_bool("0x89B028FBEAC52BA8",[this.fpId]) || !native_bool("0x3AC92C60BBEA0759",[this.fpId]) {
            this.closeEyes();this.fpRetry=now+0.5;return;
        }
        if native_bool("0x805BFB3500369134",[ped]) {this.fpHidden=ped;native("0x37B27ED0E86B4B03",[ped,false]);}
    }
    let h=limit(dt,0.001,0.065);
    let mouse=this.fpMouse && native_int("0xD81D48E75A8E2B98",[0])!=0;
    this.eyeLook(h,this.eyeAxis(this.lookX,mouse),this.eyeAxis(this.lookY,mouse),mouse);
    let desired=this.eyeTrack(p,dt);
    this.fpEye=this.eyeClear(ped,p,desired,now);
    // Ease the initial gameplay camera offset to zero once, in world space.
    // Aiming and effects use this same eye throughout the transition.
    if now-this.fpStart<0.38 {
        this.fpEye=plus(this.fpEye,scale(this.zoomOffset,1.0-ease((now-this.fpStart)/0.38)));
    }
    this.eyeFov(h,now);
    native("0x611B6219061182BE",[this.fpId,this.fpEye,false]);
    native("0xF52878E69C20597E",[this.fpId,this.fpAngles,2,false]);
    if this.sample {this.cost[9]+=((seconds()-begin)*1000000.0).round().to_int();}
    if now>=this.fpSample {
        this.fpSample=now+0.15;
        let actual=if this.fpCanRead {native_vec3("0xD560FCBB94ED0EE3",[this.fpId])} else {native_vec3("0x13D4BE90ACAD1FDA",[])};
        this.fpRows.push([now,actual,this.fpTarget,mag(diff(actual,this.fpTarget)),this.fpYaw,this.fpPitch,0.0,this.fpVelocity,this.actualRag,this.fpResets,dt,((seconds()-begin)*1000000.0).round().to_int(),this.fpFov,this.fpVertical]);
        if now>=this.fpFlush || this.fpRows.len()>=32 {this.flushEyes();this.fpFlush=now+4.0;}
    }
}
fn eyePalm(side,depth) {
    plus(this.fpEye,scale(plus(this.fpForward,plus(scale(this.fpRight,side*0.53),scale(this.fpUp,-0.46))),depth))
}

// Camera-relative wrist. A visible endpoint always uses engine projection.
// Offscreen anchors exit at the border, never extrapolate through the eye.
fn eyeWeb(palm,anchor,age,tension,seed) {
    let d=diff(anchor,this.fpEye);
    let depth=dot(d,this.fpForward);
    let tip=if depth>0.06 {screen(anchor)} else {()};
    let arm=this.cfg.firstPersonArms && this.vmOK;
    let x=if arm {this.vmX}else{0.74};let y=if arm {this.vmY}else{0.83};
    let endX=0.0;let endY=0.0;let visible=0.0;
    if tip!=() {
        endX=tip[0];endY=tip[1];visible=1.0;
    } else {
        let dx=dot(d,this.fpRight)*0.5625;let dy= -dot(d,this.fpUp);
        if depth<0.0 {
            // An anchor behind the shoulder leaves on the hand side.
            dx+= -depth*0.83*if arm {this.vmSide}else{1.0};dy+= -depth*0.55;
        }
        if abs(dx)+abs(dy)<0.0001 {return;}
        let tx=if dx>0.0 {1.0-x} else {x};
        let ty=if dy>0.0 {1.0-y} else {y};
        let t=min(tx/max(abs(dx),0.00001),ty/max(abs(dy),0.00001));
        endX=x+dx*t;endY=y+dy*t;
    }
    this.vmEndX=endX;this.vmEndY=endY;this.vmLine=true;
    if this.vmOK && this.cfg.enhancedWebRendering {tension=2.0+this.vmLoad;}
    draw_silk([x,y,endX,endY,age,mag(diff(anchor,palm)),tension,visible,seed]);
}

// ---- immersion.rhai ----
// Presentation only. Use the same measured velocity as the stabilized eye.
fn lensRise(v) {
    if v<=15.0 {0.0} else if v<25.0 {(v-15.0)*0.2}
    else if v<40.0 {2.0+(v-25.0)/7.5} else if v<60.0 {4.0+(v-40.0)*0.15}
    else {min(9.0,7.0+(v-60.0)*0.1)}
}
fn initHands() {
    this.vmOK=true;this.vmAt= -10.0;this.vmCast= -10.0;this.vmDrop= -10.0;this.vmLand= -10.0;
    this.vmNext=1.0;this.vmSide=1.0;this.vmHeld=false;this.vmLinked=false;this.vmAir=false;
    this.vmEffort=0.0;this.vmLoad=0.0;this.vmSpeed=0.0;this.vmInertia=0.0;
    this.sprayHeld=false;this.vmLine=false;
    this.vmX=0.74;this.vmY=1.14;this.vmEndX=0.5;this.vmEndY=0.5;this.vmTilt=0.4;
    this.vmDepth=1.0;this.vmRange=0.0;this.vmPan=0.0;this.vmUp=0.0;
}
fn sprayEvent(held) {
    let start=held && !this.sprayHeld;
    this.sprayHeld=held;
    if start {1} else {0}
}
fn handFrame(now) {
    if !this.enabled || this.fpId==0 || this.fpLast!=now {return;}
    let c=this.cfg;let link=this.live.linked;let v=this.fpVelocity;let speed=mag(v);
    let dt=limit(now-this.vmAt,0.001,0.08);
    if now-this.vmAt>0.25 {this.vmSpeed=speed;this.vmAir=this.actualAir;this.vmHeld=false;this.vmLinked=false;this.vmDrop= -10.0;this.vmCast= -10.0;}
    this.vmAt=now;
    // Keep the sound latch through camera gaps and delayed anchor acquisition.
    if this.sprayEvent(this.webInput)==1 && c.webAudio {log("HL347 thwip");}
    let shot=this.webInput && !this.vmHeld;
    if shot || (link && !this.vmLinked && now-this.vmCast>0.32) {
        this.vmSide=this.vmNext;
        if this.cast!="IDLE" && c.firstPersonHellfire {this.vmSide=if this.castArm==4 {-1.0}else{1.0};}
        this.vmLine=false;this.vmCast=now;this.vmX=0.5+this.vmSide*0.31;this.vmY=1.12;
        this.vmPan=0.0;this.vmDepth=1.0;this.vmUp=0.0;
    }
    if link && !this.vmLinked {this.vmNext= -this.vmSide;}
    if !link && this.vmLinked {this.vmDrop=now;}
    if this.actualAir!=true && this.vmAir==true {this.vmLand=now;}
    this.vmAir=this.actualAir==true;this.vmHeld=this.webInput;this.vmLinked=link;
    let side=this.vmSide;
    if link {
        let d=diff(this.live.anchor,this.fpEye);this.vmRange=mag(d);
        let dir=unit(d);this.vmDepth=dot(dir,this.fpForward);this.vmPan=dot(dir,this.fpRight);this.vmUp=dot(dir,this.fpUp);
    }
    let load=if link && this.live.taut {0.25+0.75*ease(this.live.tension/3500.0)} else {0.0};
    let motor=if link && this.live.motor {ease(this.live.reelSpeed/8.0)*(0.55+0.45*this.pressure)} else {0.0};
    this.vmLoad+=(load-this.vmLoad)*blendGain(dt,0.075);
    this.vmEffort+=(motor-this.vmEffort)*blendGain(dt,0.105);
    if c.windAudio {
        air_sound([speed,0.0,0.0,
            limit(c.windVolume,0.0,1.0),0,this.vmPan,this.vmRange,0.0]);
    }
    let inertia=if c.accelerationEffects {limit((speed-this.vmSpeed)/(dt*80.0),-1.0,1.0)}else{0.0};
    this.vmInertia+=(inertia-this.vmInertia)*blendGain(dt,0.13);this.vmSpeed=speed;
    let age=now-this.vmCast;let drop=now-this.vmDrop;
    let miss=!link && this.vmDrop<this.vmCast;
    let reach=if c.webCastAnimation {ease(age/0.08)}else{1.0};
    let extend=if c.webCastAnimation {ease((age-0.08)/0.07)}else{1.0};
    let kick=if c.webCastAnimation {extend*(1.0-ease((age-0.15)/0.10))}else{0.0};
    let follow=if link {0.0}else if miss {ease((age-0.16)/0.18)}else{ease(drop/0.22)};
    let grip=if link {ease((age-0.12)/0.13)}else if miss {0.0}else{1.0-ease(drop/0.09)};
    let off=ease((-this.vmDepth-0.02)/0.45);
    let effort=this.vmEffort;
    let wx=0.5+side*(0.24-0.067*extend+0.06*effort+0.5*off)+0.095*this.vmPan;
    let wy=0.735-0.29*this.vmUp+0.145*effort+0.035*kick+0.032*this.vmInertia-0.022*this.vmLoad;
    let gain=if age<0.08 || !c.webCastAnimation {1.0}else{blendGain(dt,0.048)};
    this.vmX+=(wx-this.vmX)*gain;
    this.vmY+=(wy+(1.16-wy)*max(1.0-reach,follow)-this.vmY)*gain;
    this.vmTilt+=(limit(0.46-side*this.vmPan*0.55-this.vmUp*0.31, -0.18,0.88)-this.vmTilt)*gain;
    let fire=c.firstPersonArms && c.firstPersonHellfire && this.cast!="IDLE";
    let fs=if this.castArm==4 {1.0}else{-1.0};
    let active=link || (miss && age<0.41 && c.webCastAnimation) || (!miss && drop<0.29);
    if c.firstPersonArms {
        if active && off<0.99 && (!fire || fs!=side || link) {
            draw_glove([this.vmX,this.vmY,side,grip,0.42*(1.0-grip),effort,0.0,this.vmTilt,
                0.91+effort*0.18-0.04*extend+0.04*this.vmLoad,if c.webCastAnimation {reach*(1.0-extend)}else{0.0}]);
        }
        let brace=1.0-ease((now-this.vmLand)/0.24);
        if (!link && this.vmAir) || brace>0.0 {
            let rise=limit(v.z/36.0,-1.0,1.0);let travel=limit(dot(v,this.fpRight)/45.0,-1.0,1.0);
            for hand in [-1.0,1.0] {
                if (active && hand==side) || (fire && hand==fs) {continue;}
                let y=1.075-0.105*rise-0.18*brace+0.026*this.vmInertia+0.085*sin(now*1.65+hand);
                draw_glove([0.5+hand*(0.414-0.06*brace)-travel*0.033,y,hand,0.1,0.93,0.0,0.0,0.37,0.88,0.0]);
            }
        }
        if fire && (!link || fs!=side) {
            let thrust=ease(this.throwTime/0.15);
            let back=if this.cast=="RECOVERY" {ease(this.follow/0.25)}else{0.0};
            let a=this.fpFov*0.00872664626;let focal=0.5*cos(a)/max(0.05,sin(a));
            let x=0.5+fs*0.53*focal*0.5625;
            let y=0.5+0.46*focal+0.115+0.28*(1.0-ease(this.castAge/0.15)+back)-0.075*thrust;
            draw_glove([x,y,fs,0.08,0.78,0.0,(1.0-back)*ease(this.castAge/0.34),0.22,1.04-0.17*thrust,0.0]);
        }
    }
    if link && this.project && (off<0.99 || !c.firstPersonArms) {
        this.eyeWeb(this.fpEye,this.live.anchor,now-this.struck,if this.live.taut {1.0}else{0.06},this.seed);
    } else if !link && !miss && drop<0.12 && c.enhancedWebRendering && this.vmLine {
        let t=ease(drop/0.12);let x=if c.firstPersonArms {this.vmX}else{0.74};let y=if c.firstPersonArms {this.vmY}else{0.83};
        draw_silk([x,y,this.vmEndX+(x-this.vmEndX)*t,this.vmEndY+(y-this.vmEndY)*t,0.5,this.vmRange,0.1,0.0,this.seed]);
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
fn sampleGrip(ped,pos,now,tumbling) {
    let forward=if tumbling && this.lead!=0 {this.dir} else {this.armBasis(ped)};
    if !tumbling {this.armForward=forward;}
    let side=vec3(forward.y,-forward.x,0.0);
    if this.lead==0 {
        let chest=plus(pos,vec3(0.0,0.0,0.44));
        this.lead=if dot(diff(this.hook,chest),side)< -0.02 {3} else {4};
        this.handBone=if this.lead==3 {34606} else {7966};
    }
    if !this.bones || this.lead==0 {return ();}
    let wrist=native_vec3("0xBF1794B1E83F8039",[ped,this.handBone,zero()]);
    let offset=diff(wrist,pos);
    let valid=finite(wrist) && mag(offset)>0.035 && mag(offset)<1.48;
    // Never filter valid samples or extrapolate them using body velocity.
    if valid {
        this.palmLocal=offset;this.wristAt=now;
        return offset;
    }
    if now>=this.wristAt && now-this.wristAt<=0.050 {return this.palmLocal;}
    this.palmLocal=();()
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

// Pure presentation. Hand slots 3/4 are the same pair used by aimGrip.
// The torso offset moves the arm sockets only. No writes to the root,
// gravity, ragdoll flags, tasks or controller state.
fn swingArms(line,distance,velocity,accel,up,sign,load,reel) {
    let swing=plane(velocity,line);
    let speed=limit(mag(swing)/14.0,0.0,1.0);
    let trail=cap(scale(swing,1.0/14.0),1.0);
    let lateral=cap(scale(plane(accel,line),1.0/16.0),1.0);
    let climb=limit(dot(velocity,up)/9.0,0.0,1.0);
    let bottom=limit(dot(line,up),0.0,1.0)*speed;
    let lean=diff(scale(line,0.055*load),plus(scale(trail,0.058),scale(lateral,0.023)));
    let chest=plus(vec3(0.0,0.0,0.44),lean);
    let shoulder=plus(chest,vec3(sign*0.184,0.0,0.0));
    // Target slightly inside full extension so the arm solver can bend.
    let reach=0.50+0.065*load+0.015*reel;
    let cable=diff(scale(line,distance),shoulder);
    let hand=plus(shoulder,scale(unit(cable),limit(mag(cable)-0.055,0.0,reach)));
    let other=plus(chest,vec3(-sign*0.184,0.0,0.0));
    let rest=scale(up,-0.46);
    let spread=vec3(-sign*(0.10+0.28*speed+0.09*climb),0.05,0.0);
    let balance=plus(scale(rest,1.0-0.68*speed),spread);
    balance=diff(balance,scale(trail,0.16+0.14*bottom));
    balance=diff(balance,scale(lateral,0.09));
    [hand,plus(other,cap(balance,0.55))]
}
fn poseBlend(old,next,dt,tau,speed) {
    if old==() {return next;}
    let k=blendGain(dt,tau);
    plus(old,cap(scale(diff(next,old),k),dt*speed))
}
fn poseVector(ped,pos,v,origin,forward) {
    if origin!=() {
        return diff(native_vec3("0xD3651963B68394E5",[ped,plus(pos,v)]),origin);
    }
    let side=vec3(forward.y,-forward.x,0.0);
    vec3(dot(v,side),dot(v,forward),v.z)
}
fn airGrip(ped,pos,live,now,tumble) {
    if this.lead==0 {return false;}
    if this.poseAt!=() && now-this.poseAt<0.024 {return true;}
    // Transform into the rotating actor frame, including pitch and roll.
    // A heading-only fallback is valid only for upright animation.
    let origin=();
    if this.poseLocal {
        origin=native_vec3("0xD3651963B68394E5",[ped,pos]);
        if !finite(origin) || mag(origin)>0.35 {origin=();}
    }
    if origin==() && tumble {return false;}
    let f=if this.armForward==() {this.dir} else {this.armForward};
    let n=unit(diff(this.hook,pos));
    let line=this.poseVector(ped,pos,n,origin,f);
    let up=this.poseVector(ped,pos,vec3(0.0,0.0,1.0),origin,f);
    if !finite(line) || !finite(up) || abs(mag(line)-1.0)>0.08 || abs(mag(up)-1.0)>0.08 {return false;}
    // The pose reads motion but cannot drive it. Keep the spare arm
    // near the body instead of mirroring ragdoll acceleration spikes.
    let v=this.poseVector(ped,pos,cap(live.v,18.0),origin,f);
    if !finite(v) {return false;}
    let sign=if this.lead==3 {-1.0} else {1.0};
    let load=limit(live.tension/(live.mass*9.81),0.0,1.0);
    let fresh=this.poseAt==() || now-this.poseAt>0.18;
    let dt=if fresh {0.016} else {limit(now-this.poseAt,0.001,0.05)};
    if fresh {this.poseLead=();this.poseFree=();this.poseLoad=load;}
    if this.poseLoad==() {this.poseLoad=load;}
    this.poseLoad+=(load-this.poseLoad)*blendGain(dt,0.14);
    let arms=if this.stances {
        if this.poseLead!=() && this.palmLocal!=() && this.wristAt==now {
            let measured=this.poseVector(ped,pos,this.palmLocal,origin,f);
            if finite(measured) {this.wristError=mag(diff(measured,this.poseLead));}
        }
        this.stanceArms(unit(line),mag(diff(this.hook,pos)),v,unit(up),sign,this.poseLoad)
    } else {swingArms(unit(line),mag(diff(this.hook,pos)),scale(v,0.35),zero(),unit(up),sign,this.poseLoad,limit(live.reelSpeed/this.cfg.maximumReelSpeed,0.0,1.0))};
    // Slightly forward, relaxed elbow, held in body space during rolls.
    let rest=vec3(-sign*0.28,0.13,0.055);
    let balance=plus(rest,cap(scale(diff(arms[1],rest),0.24),0.11));
    if this.stances {balance=arms[1];}
    if this.experimental {
        balance=balance28(this.controlPose,-sign);
        if this.controlPose=="hang" {
            balance=plus(vec3(-sign*0.16,0.0,0.42),scale(unit(line),0.48));
        }
    }
    this.poseAt=now;this.ikAt=now;
    // Reduce tracking lag when the actor rolls under the fixed world anchor.
    let moving=tumble || this.poseMode=="fall";
    this.poseLead=poseBlend(this.poseLead,arms[0],dt,if moving {0.033} else {0.065},if moving {6.0} else {3.2});
    this.poseFree=if this.stances {poseBlend(this.poseFree,balance,dt,0.105,2.9)}
        else {poseBlend(this.poseFree,balance,dt,0.16,0.85)};
    let other=if this.lead==3 {4} else {3};
    native("0x903113263CD8863E",[ped,other,ped,-1,this.poseFree,0,110,160]);
    native("0x903113263CD8863E",[ped,this.lead,ped,-1,this.poseLead,0,75,125]);
    let mode=if tumble {"ragdoll"} else {"flight"};
    if this.poseMode!=mode {
        this.poseMode=mode;this.counts[6]+=1;if this.cfg.diagnosticMode {log("HL45 pose "+mode+" hand "+this.lead);}
    }
    true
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
fn localSession(ped) {
    native_exists("0xBD224F14ACBC17C1") && native_exists("0xB8623387387D86A6") && native_exists("0x9616ACA1D6EF9966") &&
    !native_bool("0xBD224F14ACBC17C1",[]) && native_int("0xB8623387387D86A6",[ped])==0 && native_int("0x9616ACA1D6EF9966",[])==0
}
// The loader's tick count survives a script reload. Only arm on fresh startup.
fn prepareStreet(){
    this.outside=frame()>3;
    this.streetDeadline=0.0;this.streetIndex=0;this.floorTest=0;this.leave=false;
    this.awake=seconds();this.streetRetry=0.0;
    for id in ["0x53E25C7ADC65CCAE","0xE9500D321E10C3ED","0x9D5FCC36F5C8DF0E","0x7F07AEBCA854B5CF","0xAD4630A3414E9FF6"] {
        if !native_exists(id) {this.outside=true;}
    }
}
fn outdoor(ped) {
    let now=seconds();
    if this.streetDeadline>0.0 && now>this.streetDeadline {
        this.outside=true;log("Street spawn skipped: no verified floor");return;
    }
    if !ped.valid || !native_bool("0x0430B50DC8065BD9",[]) || !native_bool("0xAD4630A3414E9FF6",[ped]) {return;}
    if in_vehicle() || !localSession(ped) || native_bool("0x18AFB44582A4E077",[ped]) {this.outside=true;return;}
    let p=native_vec3("GET_ENTITY_COORDS",[ped,false]);
    if !finite(p) || mag(diff(p,vec3(-22.12,-926.37,184.36)))>3.0 {this.outside=true;return;}
    if this.streetDeadline==0.0 {this.streetDeadline=now+15.0;this.awake=now;}
    if native_bool("0x7F07AEBCA854B5CF",[ped,false]) {
        if !this.leave {native("0xE9500D321E10C3ED",[ped,true,false]);this.leave=true;}
        this.awake=now;return;
    }
    if now-this.awake<0.65 || now<this.streetRetry {return;}
    let site=if this.streetIndex==0 {vec3(-114.54,-861.24,8.58)} else {vec3(-124.63,-865.56,8.70)};
    if this.floorTest==0 {
        native("0x9D5FCC36F5C8DF0E",[site]);
        // First hit from above head height must be the expected walkable floor.
        this.floorTest=worldRay(ped,plus(site,vec3(0.0,0.0,3.0)),diff(site,vec3(0.0,0.0,1.0)));
        this.sentAt=now;return;
    }
    let result=readShape(this.floorTest);
    if result[0]==1 && now-this.sentAt<0.25 {return;}
    this.floorTest=0;
    if result[0]!=2 || result[2].z<0.94 || mag(diff(result[1],site))>0.50 {
        this.streetIndex=1-this.streetIndex;this.streetRetry=now+0.18;return;
    }
    let dest=plus(result[1],vec3(0.0,0.0,1.03));
    this.outside=true;this.actor=();this.lastPos=();this.foot=();this.footJob=0;this.wipeQueries();
    native("0x53E25C7ADC65CCAE",[ped,dest,false,false,false,0.0]);
    let yaw=if this.streetIndex==0 {-2.879} else {-2.601};
    if native_exists("0xBA3B9AE430D463F9") {native("0xBA3B9AE430D463F9",[ped,yaw]);}
    log("Street spawn "+dest);notify("Highline | Street start");
}

// ---- protection.rhai ----
// Offline test protection. Restore the original damage flag on exit.
fn releaseGuard(){
    if this.guard_who==() {return;}
    if native_bool("0xD1F0E9882BD42914",[this.guard_who]) {
        if this.guard_extra {native("0x3BD903475A3C78C9",[this.guard_who,false]);}
        native("0x46F179E0F2F92ADD",[this.guard_who,this.guard_previous]);
    }
    this.guard_who=();this.guard_extra=false;
}
fn startGuard(){
    this.guard_who=();this.guard_extra=false;this.guard_on=false;
    this.wallPed=();this.wallUntil= -1.0;this.wallJob=0;this.wallAt= -1.0;this.wallDir=zero();this.wallClear= -1.0;
    this.hitPed=();this.hitAt= -1.0;this.hitV=zero();this.hitPos=zero();
    this.hitUntil= -1.0;this.hitNext=0.0;this.hitFlash= -1.0;this.hitHP=0;this.hitContact=false;
    this.hitReady=native_exists("0x158C3F087DC97878") && native_exists("0x742054EA53D89812") && native_exists("0x92E8F3C3EA28A89F") && native_exists("0x38B06F0020E78AE1");
    this.guard_next=0.0;
    this.guard_down=key_down("F9");
    for name in ["0xD1F0E9882BD42914","0x0D0FFA028A20618C","0x46F179E0F2F92ADD","0x3BD903475A3C78C9","0x18AFB44582A4E077"] {
        if !native_exists(name) {this.guard_on=false;log("Missing "+name);return;}
    }
}
// A damage gate only. No movement or collision response changes.
fn clearWall() {
    if this.wallPed!=() && native_bool("0xD1F0E9882BD42914",[this.wallPed]) {
        native("0x46F179E0F2F92ADD",[this.wallPed,true]);
    }
    this.wallPed=();this.wallUntil= -1.0;
}
fn wallCover(ped,now) {
    if this.guard_on {return;}
    if this.wallPed==() {
        if !native_bool("0x0D0FFA028A20618C",[ped]) {return;}
        this.wallPed=ped;
    }
    this.wallUntil=now+0.28;
    if native_bool("0x0D0FFA028A20618C",[ped]) {
        native("0x46F179E0F2F92ADD",[ped,false]);
    }
}
fn checkWall(ped,pos,v,now) {
    if this.guard_on || this.riding || !finite(v) || mag(v)<5.0 {return;}
    // Look ahead in world geometry. Protect the first frame, stale/pending
    // sweeps and sharp changes of course while the new probe resolves.
    let fresh=now-this.wallAt>0.08 || this.wallJob==0;
    let r=readShape(this.wallJob);
    if r[0]==0 {this.wallClear=now;}
    if fresh || r[0]==2 || r[0]<0 || (r[0]==1 && now-this.wallClear>0.06) || dot(unit(v),this.wallDir)<0.85 {this.wallCover(ped,now);}
    if r[0]==1 && !fresh {return;}
    this.wallDir=unit(v);this.wallAt=now;
    let end=plus(pos,plus(scale(v,0.16),scale(this.wallDir,0.85)));
    this.wallJob=native_int("0x7075537FD7A862E4",[pos,end,0.95,17,ped,0]);
    if this.wallJob==0 {this.wallCover(ped,now);}
}
fn tickGuard(){
    if this.wallPed!=() && (seconds()>=this.wallUntil || !this.enabled || this.wallPed!=player() || in_vehicle()) {this.clearWall();}
    let down=key_down("F9");
    if down && !this.guard_down {
        this.clearWall();this.guard_on=!this.guard_on;this.guard_next=0.0;
        if !this.guard_on {this.releaseGuard();notify("Test protection OFF");}
    }
    this.guard_down=down;
    if !this.guard_on {return;}
    let ped=player();
    if !ped.valid || !localSession(ped) || native_bool("0x18AFB44582A4E077",[ped]) {
        this.releaseGuard();return;
    }
    let fresh=this.guard_who!=ped;
    if fresh {
        this.releaseGuard();this.guard_who=ped;
        this.guard_previous=native_bool("0x0D0FFA028A20618C",[ped]);
    }
    let allowed=native_bool("0x0D0FFA028A20618C",[ped]);
    if allowed {
        native("0x46F179E0F2F92ADD",[ped,false]);
        if native_bool("0x0D0FFA028A20618C",[ped]) {
            native("0x3BD903475A3C78C9",[ped,true]);this.guard_extra=true;
        }
    }
    if fresh || (allowed && seconds()>this.guard_next) {
        let canDamage=native_bool("0x0D0FFA028A20618C",[ped]);
        log("Offline player can take damage: "+canDamage);
        if fresh {notify(if canDamage {"Check test protection"} else {"Test protection ON | F9 toggles"});}
        this.guard_next=seconds()+5.0;
    }
}


// Scope protection to the synchronous Highline explosion call only.
fn ownBlast(ped,p,power,shake) {
    let restoreDamage=native_bool("0x0D0FFA028A20618C",[ped]);
    if restoreDamage {native("0x46F179E0F2F92ADD",[ped,false]);}
    try {native("0x6256DACF8290A709",[p,0,power,true,false,shake]);}
    catch (err) {
        if restoreDamage {native("0x46F179E0F2F92ADD",[ped,true]);}
        throw err;
    }
    if restoreDamage {native("0x46F179E0F2F92ADD",[ped,true]);}
}

// Incoming measured speed, not a winch command. A brush must shed at least
// 35 percent of the incoming component before it counts as a hard stop.
fn chipAllowed(hp,top,prior) {top>0 && hp>101 && hp*3>top*2 && hp>=prior}
fn hardHit(v,w,fresh) {
    let speed=mag(v);
    fresh && speed>=89.408 && speed<200.0 && mag(w)<200.0 && dot(v,w)<=0.65*speed*speed
}
fn impactTick(ped,pos,now) {
    let dt=this.bodyDt;
    if this.guard_on || !this.hitReady || !this.bodyValid || this.riding || dt<0.003 || dt>0.08 {
        this.hitPed=();this.hitUntil= -1.0;return;
    }
    if this.hitPed!=ped || now<=this.hitAt || now-this.hitAt>0.10 {
        this.hitPed=ped;this.hitPos=pos;this.hitV=zero();this.hitUntil= -1.0;this.hitContact=false;
    }
    this.hitAt=now;
    if this.live.linked || (now<=this.hitUntil && (this.actualAir || this.actualFall)) {this.hitUntil=now+0.75;}
    if now<=this.hitUntil {
        let w=scale(diff(pos,this.hitPos),1.0/dt);
        let contact=native_bool("0x38B06F0020E78AE1",[ped]);
        if !this.live.linked {this.checkWall(ped,pos,w,now);}
        if contact && mag(this.hitV)>5.0 {this.wallCover(ped,now);}
        if now>=this.hitNext && hardHit(this.hitV,w,contact && !this.hitContact)
            && (this.wallPed==ped || native_bool("0x0D0FFA028A20618C",[ped])) {
            let hp=native_int("0x158C3F087DC97878",[ped]);
            this.hitNext=now+1.5;
            if hp>0 {
                // Only subtract one point with a healthy reserve. Never heal or
                // invoke a damage event that could trigger a fatal reaction.
                let top=native_int("0x92E8F3C3EA28A89F",[ped,false]);
                if chipAllowed(hp,top,this.hitHP) {native("0x742054EA53D89812",[ped,hp-1,0,false,false]);}
                this.hitFlash=now+0.16;
                log("Highline impact mph "+mag(this.hitV)*2.236936+" hp "+hp+" after "+native_int("0x158C3F087DC97878",[ped]));
            }
        }
        if mag(w)>=89.408 {this.hitHP=native_int("0x158C3F087DC97878",[ped]);}
        this.hitContact=contact;this.hitV=w;
        if !this.actualAir && !this.actualFall {this.hitUntil= -1.0;this.hitV=zero();}
    } else {this.hitV=zero();this.hitContact=false;}
    this.hitPos=pos;
    // Brief red overlay independent of native death and damage tasks.
    if now<this.hitFlash {
        let fade=this.hitFlash-now;
        draw_rect(0.0,0.0,1.0,1.0,if fade>0.10 {"#B6101035"} else if fade>0.05 {"#B610101D"} else {"#B610100C"});
    }
}

// ---- carrier.rhai ----
// P32. Only the owned async result may be hidden, frozen or positioned.
fn initRide() {
    this.rideReason="";this.rideNote="";this.rideSpeed=0.0;this.rideSample=();this.rideSampleAt=0.0;
    this.rideHud=false;this.rideVerified=false;
    this.rideReport="";this.rideReportAt=0.0;this.rideAnimError="";
    this.rideBlocked=false;this.platform=();this.ridePed=();this.rideMode=false;this.riding=false;
    this.rideModel=6930548170662888139;this.rideStage="off";this.rideAnim=false;
    this.rideState="";this.rideBlend=0.0;this.rideUntil=0.0;this.rideRecover=0;this.rideFail=0;
    this.landingRow=22;this.rideLanding=0.0;this.rideProbe=0.0;this.rideTravel=0.0;
}
fn dropRide(reason) {
    if this.rideMode || this.platform!=() {
        try {carrier_remove();} catch {log("P32 remove failed");}
        try {native("0xD742B065B5269106",[this.rideModel]);} catch {}
        log("P32 "+reason);
    }
    this.platform=();this.rideMode=false;this.rideStage="off";
}
fn stopRideClip() {
    if this.rideState!="" {
        this.unplay();this.rideState="";this.rideLanding=0.0;
    }
}
fn dismount(reason) {
    if !this.riding {return;}
    let who=this.ridePed;let v=this.live.v;
    this.riding=false;this.ridePed=();this.brace=false;
    this.stopRideClip();
    if native_bool("0xD1F0E9882BD42914",[who]) {
        let attached=native_bool("0x40A63F48119529C5",[who]);
        let ours=attached && this.platform!=() && native_bool("0xD1F0E9882BD42914",[this.platform])
            && native_bool("0x6B68FAC1EAB5C3AD",[who,this.platform]);
        if ours {native("0x4071352C9B321629",[who,true,true]);}
        native("0xA95AB1D54ED7C88F",[who,true]);
        if ours || !attached {
            native("0xF6BAC47309907DF6",[who,this.rideCollision,true,false]);
            if this.rideVisible && !native_bool("0x805BFB3500369134",[who]) {native("0x37B27ED0E86B4B03",[who,true]);}
            if finite(v) {native("0x91692E90E3664484",[who,v]);}
        }
    }
    this.endOrbit();this.incoming=v;this.lastPos=();
    log("P32 handoff "+reason+" travel "+this.rideTravel+" v "+v);
}
fn retireRide(reason) {
    if this.riding {
        this.dismount(reason);
        if this.live.linked {this.stride=true;this.restore(false);}
    }
    this.stopRideClip();this.dropRide(reason);
}
fn failRide(why) {
    this.retireRide(why);this.rideReason=why;this.rideStage="failed";this.rideHud=true;
    notify("P32 FAILED | "+why+" | F2 retry / F4 original");
    log("P32 FAILED "+why);
}
fn startRideMode(ped,now) {
    this.rideHud=true;
    this.rideReason="";this.rideNote="";this.rideAnimError="";this.rideSample=();this.rideVerified=false;
    if !localSession(ped) {this.failRide("offline on foot only");return;}
    if !this.canBrace {this.failRide("ragdoll control missing");return;}
    if this.previewOpen {this.closePreview();}
    if this.live.linked {this.restore(true);this.rideBlocked=true;}
    this.resetControl();this.resetStance();this.stances=false;this.experimental=false;this.modeEdge=false;
    for id in ["0xF7D1A79123E63D77","0xB5D931480F975EE7","0x42E65B68B32C7387","0xF848F103C6D37271","0x9DB903CF05D701C5",
        "0x622A2E49ED7C4747","0xD742B065B5269106","0x294E68AB82610485","0x53E25C7ADC65CCAE",
        "0x0121BBE16337CEB2","0x54F86920946442C7","0x4071352C9B321629","0xF6BAC47309907DF6",
        "0x37B27ED0E86B4B03","0xF0BA562555D0522C","0x805BFB3500369134","0x40A63F48119529C5",
        "0x6B68FAC1EAB5C3AD","0x5C8A0210F5D85AB9","0x5CE1AA79C886F927"] {
        if !native_exists(id) {this.failRide("missing "+id);return;}
    }
    if !native_bool("0xF848F103C6D37271",[this.rideModel]) {this.failRide("model unavailable");return;}
    this.rideAnim=true;this.rideMode=true;this.rideStage="loading";this.rideUntil=now+20.0;
    this.rideRequest=now;this.rideRetry=0;
    notify("P32 | Loading carrier and animation");
}
fn rideTick(ped,now) {
    if this.modeKeys!=0 || key_pressed("F11") {
        if this.rideMode {this.retireRide("mode changed");}
        this.rideStage="off";this.rideReason="";this.rideAnimError="";
        if this.rideHud {this.rideHud=false;}
        return;
    }
    if !this.rideMode && key_pressed("F2") {this.startRideMode(ped,now);}
    if !this.rideMode {return;}
    if !localSession(ped) {this.failRide("offline session ended");return;}
    if this.rideStage!="ready" && now>this.rideUntil {
        this.failRide(this.rideStage+" timeout "+this.rideNote);return;
    }
    if this.rideStage=="loading" && now>=this.rideRequest {
        this.rideRequest=now+0.25;
        native("0x9DB903CF05D701C5",[this.rideModel,false]);
        if !native_bool("0x622A2E49ED7C4747",[this.rideModel]) {this.rideNote="model streaming";return;}
        let below=diff(native_vec3("GET_ENTITY_COORDS",[ped,false]),vec3(0.0,0.0,7.0));
        if !finite(below) {this.failRide("nonfinite spawn point");return;}
        let reason=carrier_start(below);
        if reason!="" {
            if ["no active game TLS context","script program unavailable","previous task still draining","previous object still owned"].contains(reason) && this.rideRetry<6 {
                this.rideRetry+=1;this.rideNote=reason;return;
            }
            this.failRide(reason);return;
        }
        this.rideStage="creating";this.rideNote="awaiting object task";this.rideUntil=now+12.0;
        log("P32 requested at "+below);
    }
    if this.rideStage=="creating" {
        let status=carrier_status();
        if status=="waiting for original collector" {this.rideNote=status;return;}
        if status!="" {this.failRide(status);return;}
        let obj=carrier_result();
        if obj.valid {
            if !native_bool("0xD1F0E9882BD42914",[obj]) {this.rideNote="entity not registered";return;}
            if !native_bool("0x5C8A0210F5D85AB9",[obj]) {this.failRide("task returned non-object");return;}
            this.platform=obj;
            native("0xF7D1A79123E63D77",[obj,true,true]);
            native("0x37B27ED0E86B4B03",[obj,false]);
            native("0xF6BAC47309907DF6",[obj,false,false,false]);
            native("0x294E68AB82610485",[this.platform,true]);
            this.rideStage="ready";this.rideNote="";
        }
    }
    if this.rideStage=="ready" {
        if !native_bool("0xD1F0E9882BD42914",[this.platform]) {this.failRide("carrier destroyed");return;}
        if native_bool("0x805BFB3500369134",[this.platform]) {this.failRide("carrier still visible");return;}
        if !native_bool("0xF0BA562555D0522C",[this.platform]) {this.failRide("carrier collision active");return;}
        if !this.rideVerified {
            this.rideVerified=true;notify("P32 READY | RT web + A reel");
        }
    }
    if this.riding {
        if ped!=this.ridePed || !native_bool("0x6B68FAC1EAB5C3AD",[ped,this.platform]) {
            this.failRide("attachment lost");return;
        }
        let measured=native_vec3("GET_ENTITY_COORDS",[ped,false]);
        let actual=native_vec3("GET_ENTITY_COORDS",[this.platform,false]);
        let error=mag(diff(measured,this.ridePos));
        let rag=native_bool("0xA7E3A4AAB81B1688",[ped]);
        if rag || !finite(actual) || !finite(measured) || error>1.5 || mag(diff(actual,this.ridePos))>0.75 {
            this.rideFail+=1;
            if this.rideFail>=3 {this.failRide(if rag {"native ragdoll"} else if !finite(actual) || !finite(measured) {"invalid position"} else if error>1.5 {"player tracking error"} else {"carrier position rejected"});return;}
        } else {this.rideFail=0;}
        this.rideTravel=mag(diff(measured,this.rideOrigin));
    }
}
fn rideDisplay(now) {
    if !this.rideHud || !this.enabled || this.actor==() {return;}
    let p=native_vec3("GET_ENTITY_COORDS",[this.actor,false]);
    if this.rideSample==() || now-this.rideSampleAt>=0.12 {
        let dt=now-this.rideSampleAt;
        this.rideSpeed=if this.rideSample!=() && dt>0.0 && dt<0.5 {mag(diff(p,this.rideSample))/dt} else {0.0};
        this.rideSample=p;this.rideSampleAt=now;
    }
    let stage=if this.riding {"ATTACHED"} else if this.rideStage=="creating" {"LOADING"} else {this.rideStage.to_upper()};
    let anim=if this.rideAnimError!="" {"FAILED"} else if this.rideState!="" && this.clipSent && this.clipStatus=="Phase advancing" {"ACTIVE"} else {"INACTIVE"};
    let pose=if this.rideState=="" {"-"} else {this.rideState};
    let rag=if native_bool("0xA7E3A4AAB81B1688",[this.actor]) {"YES"} else {"NO"};
    let why=if this.rideReason!="" {this.rideReason} else if this.rideAnimError!="" {this.rideAnimError} else {"-"};
    let speed=(this.rideSpeed*10.0).round()/10.0;
    let line="CARRIER: "+stage+"  ANIMATION: "+anim+"  RAGDOLL: "+rag;
    draw_text(line,0.032,0.74,#{size:15});
    draw_text("POSE: "+pose+"  ACTUAL: "+speed+" m/s  "+this.rideNote,0.032,0.765,#{size:15});
    draw_text("FAILURE: "+why,0.032,0.79,#{size:15});
    let tag=line+" "+pose+" "+why+" "+this.rideNote;
    if tag!=this.rideReport || (this.riding && now>=this.rideReportAt) {
        log("P32 "+tag+" m/s "+speed+" at "+p+" solver "+this.live.v);
        this.rideReport=tag;this.rideReportAt=now+0.75;
    }
}
fn ridePlace(p,v,h) {
    let yaw=this.rideYaw;
    if mag(horizontal(v))>1.0 {
        let delta=carrier_heading(v)-yaw;
        let change=limit(carrier_heading(vec3(-sin(delta),cos(delta),0.0)),-3.8*h,3.8*h);
        yaw+=change;
    }
    this.rideYaw=yaw;
    let pitch=limit(v.z/60.0,-0.34,0.34);
    this.rideTilt+=(pitch-this.rideTilt)*blendGain(h,0.20);
    native("0x53E25C7ADC65CCAE",[this.platform,p,false,false,true,-1.0]);
    native("0x0121BBE16337CEB2",[this.platform,vec3(this.rideTilt,0.0,yaw),2,false]);
    this.ridePos=p;
}
fn rideTake(ped) {
    if this.riding {return true;}
    if !this.rideMode || this.rideStage!="ready" {return false;}
    if this.actualRag {this.failRide("already ragdolling; retry standing");return false;}
    if native_bool("0x40A63F48119529C5",[ped]) {this.failRide("player already attached");return false;}
    this.stopRideClip();
    let p=this.live.p;
    this.rideYaw=carrier_heading(this.dir);this.rideTilt=0.0;
    this.ridePlace(p,this.live.v,0.0);
    this.rideVisible=native_bool("0x805BFB3500369134",[ped]);
    this.rideCollision=!native_bool("0xF0BA562555D0522C",[ped]);
    if !this.rideVisible || !this.rideCollision {this.failRide("player hidden or noncolliding");return false;}
    this.ridePed=ped;this.riding=true;this.rideOrigin=p;this.rideProbe=0.0;this.rideFail=0;
    this.rideTravel=0.0;this.rideRelease= -1.0;
    native("0xA95AB1D54ED7C88F",[ped,false]);
    native("0x54F86920946442C7",[ped,this.platform,-1,zero(),zero(),false,false,false,false,2]);
    if !native_bool("0x6B68FAC1EAB5C3AD",[ped,this.platform]) {
        this.dismount("attach failed");this.failRide("attachment rejected");return false;
    }
    log("P32 attached "+p);true
}

// ---- flight.rhai ----
// Check the swept root, head and feet before moving the collisionless carrier.
// Handoff lets GTA handle impacts; no repositioning or clearing nearby entities.
fn rideMove(ped,b,h,now) {
    let from=this.ridePos;let d=diff(b.p,from);let travel=mag(d);
    if !finite(b.p) || !finite(b.v) || travel>14.0 || b.p.z< -60.0 {
        this.failRide("invalid step");return false;
    }
    if travel>0.0001 {
        let axis=unit(d);
        for z in [-0.72,0.0,0.64] {
            let a=plus(from,vec3(0.0,0.0,z));
            let end=plus(plus(a,d),scale(axis,0.17));
            let hit=readShape(native_int("0x5CE1AA79C886F927",[a,end,19,ped,0]));
            if hit[0]!=0 {
                let landed=hit[0]==2 && hit[2].z>0.56 && b.v.z<=0.0;
                this.rideBlocked=this.live.linked;
                this.dismount(if landed {"landing"} else {"impact"});
                if this.live.linked {this.stride=true;this.restore(false);}
                if landed && this.rideAnim {this.rideLanding=now+0.45;}
                return false;
            }
        }
    }
    this.ridePlace(b.p,b.v,h);
    this.live=b;this.incoming=b.v;this.presentation=b.v;this.bodyPoint=b.p;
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
fn rideClips(now) {
    if !this.rideAnim || !this.rideMode {return;}
    if !this.riding && now>=this.rideLanding {this.stopRideClip();return;}
    let actor=this.actor;
    let state="freefall";let index=0;
    if !this.riding {state="landing";index=this.landingRow;}
    else if this.live.linked {
        if this.live.motor {state="powered";index=1;}
        else if mag(this.live.v)<(if this.rideState=="hang" {3.5} else {2.3}) {state="hang";index=2;}
        else if this.live.v.z>0.9 || (this.rideState=="ascending" && this.live.v.z> -0.9) {state="ascending";index=3;}
        else {state="descending";index=2;}
    } else if now<this.rideRelease {state="release";index=3;}
    if state!=this.rideState && this.rideState!="" && now<this.rideBlend && state!="landing" && state!="release" {state=this.rideState;}
    if state!=this.rideState {
        this.rideBlend=now+0.22;this.rideAnimError="";
        if this.previewRows==() {this.previewRows=airIndex();}
        this.clipPed=actor;this.clipLoop=state!="landing";this.clipRate=1.0;
        this.clipAvailable=true;
        for id in ["0xF280EAF2AC80BB34","0xCDE06B4B579D5D52","0xFF64BF35D8009017","0xAC5CC2B9B89CEBAF",
                   "0xB818030E885E113A","0x2BF15FF56800C95E","0x61D7758C9D8ADFC7","0x593B6EB7211B62A3"] {
            if !native_exists(id) {this.rideAnim=false;this.stopRideClip();this.rideAnimError="missing animation "+id;return;}
        }
        this.rideState=state;this.rideRecover=0;this.rideCheck=now+0.6;
        if !this.clipRequested || this.pick!=index {this.chooseClip(index,now);}
    }
    this.pollClip(actor,now);
    if this.dictStatus=="Load timeout" {this.rideAnimError="dictionary timeout "+this.pick;return;}
    if this.clipStatus=="Phase advancing" {this.rideAnimError="";}
    if this.clipSent && this.clipLoop && now>=this.rideCheck {
        this.rideCheck=now+0.6;
        let playing=native_bool("0x593B6EB7211B62A3",[actor,this.dictKey,this.clipKey,3]);
        if now-this.clipAdvance>0.55 && (!playing || this.clipStatus=="No phase change" || this.clipStatus=="Ended / interrupted") {
            if this.rideRecover>=2 {this.rideAnimError="playback stalled "+this.pick;return;}
            this.clipChanges=0;this.clipPrev=();this.clipStatus="Retrying";
            this.rideRecover+=1;this.clipSent=false;this.clipDeadline=now+1.0;
        }
    }
}

// ---- swingfire.rhai ----
// Offline Highline. A firing task can take control of the airborne ped.
// Use the equipped firearm's projectile without starting a locomotion task.
fn captureGun(ped) {
    if !this.gunReady || !localSession(ped) {return 0;}
    // Live launcher reports bit 2, ordinary firearms bit 4. Exclude melee.
    if !native_bool("0xF5C1568E3496F097",[ped,6]) {return 0;}
    let selected=out();
    if !native_bool("0x465FE2ABC5781BB4",[ped,selected,0,true]) {return 0;}
    let gun=selected.int();
    if gun!=0 && native_bool("0xA30CCB4C6C838EE9",[gun]) {gun} else {0}
}
fn initFire() {
    this.initSolar();
    this.rounds=[];this.gun=0;this.fireAt= -1.0;this.nextShot= -1.0;this.gunReady=true;
    this.fireLighting=native_exists("0xF206D80B2D261FB3");
    this.hitCheck=native_exists("0xD1F0E9882BD42914") && native_exists("0xD225B15A307E896E") &&
        native_exists("0x73934974EDACB3CB") && native_exists("0x566D8862467FF9E2");
    this.headFX=native_exists("0x5C72F0C5D2FA312C") && native_exists("0xA30CCB4C6C838EE9");
    this.poolFX=native_exists("0x0C1416C020317316");
    this.coverKey=joaat("INPUT_COVER");
    for id in ["0xF5C1568E3496F097","0x465FE2ABC5781BB4","0xA30CCB4C6C838EE9","0x389F90D37989AB34","0x739BA6AEDB4EFF39"] {
        if !native_exists(id) {this.gunReady=false;log("RB missing "+id);break;}
    }
}
// Resolve the reticle at the actual surface depth, independent of web targets.
fn shotTarget(ped,pos) {
    let eye=if this.fpId!=0 {this.fpEye} else {native_vec3("0x13D4BE90ACAD1FDA",[])};
    let rot=if this.fpId!=0 {this.fpAngles} else {native_vec3("0x7A22D9359FD97A42",[2])};
    if !finite(eye) || !finite(rot) || mag(diff(eye,pos))>42.0 {return ();}
    let view=scale(facing(rot),cos(rot.x));view.z=sin(rot.x);
    let far=plus(eye,scale(view,250.0));
    if native_exists("0x5CE1AA79C886F927") {
        let id=native_int("0x5CE1AA79C886F927",[eye,far,511,ped,0]);
        let hit=readShape(id);
        if hit[0]==2 {return hit[1];}
    }
    far
}
// Scripted shell. Use the free wrist, or a shoulder-relative fallback when
// animation streaming has not provided a usable bone sample yet.
fn handShell(ped,pos,now) {
    if !native_exists("0x5CE1AA79C886F927") || !native_exists("0x6256DACF8290A709") {
        notify("Hand cannon unavailable");this.fireAt= -1.0;return;
    }
    let aim=this.pressTarget;this.pressTarget=();
    if aim==() {aim=this.shotTarget(ped,pos);}
    if aim==() {return;}
    let right=!this.live.linked || this.lead!=4;
    let bone=if right {7966} else {34606};
    let forward=unit(horizontal(diff(aim,pos)));
    let side=vec3(forward.y,-forward.x,0.0);
    let start=plus(plus(pos,vec3(0.0,0.0,0.38)),scale(side,if right {0.32} else {-0.32}));
    if this.bones {
        let wrist=native_vec3("0xBF1794B1E83F8039",[ped,bone,zero()]);
        let reach=mag(diff(wrist,pos));
        if finite(wrist) && reach>0.035 && reach<1.5 {start=wrist;}
    }
    let ray=diff(aim,start);
    if mag(ray)<0.01 {return;}
    this.nextShot=now+0.55;
    this.fireOrb(start,ray,0.0);
    this.rounds.push(#{p:start,v:scale(unit(ray),190.0),age:0.0,owner:ped,cannon:true});
    log("RB hand cannon "+bone+" from "+start+" target "+aim+" linked "+this.live.linked);
}
fn swingFire(ped,pos,now,rb,edge,shortcut) {
    if shortcut {this.fireAt= -1.0;return;}
    if rb {native("0xF863094301664992",[0,this.coverKey,true]);}
    // Reserve a short chord window. A quick tap fires on release.
    if edge {
        this.fireAt=now+0.085;this.pressTarget=this.shotTarget(ped,pos);
    }
    if this.fireAt<0.0 {return;}
    if rb && now<this.fireAt {return;}
    if !rb {this.fireAt= -1.0;}
    if now<this.nextShot || !localSession(ped) {return;}
    if this.cfg.handCannon {this.handShell(ped,pos,now);return;}
    this.nextShot=now+0.125;
    if !this.gunReady {notify("Swing fire unavailable");this.fireAt= -1.0;return;}
    if native_bool("0x739BA6AEDB4EFF39",[ped]) {return;}
    let current=this.captureGun(ped);
    if current!=0 {this.gun=current;}
    else if !this.live.linked && !native_bool("0xB68DFF497791C813",[ped]) &&
            !native_bool("0xA7E3A4AAB81B1688",[ped]) {this.gun=0;}
    if this.gun==0 {
        notify("Equip a gun to fire with RB");
        log("RB no firearm");this.fireAt= -1.0;return;
    }
    let aim=this.pressTarget;this.pressTarget=();
    if aim==() {aim=this.shotTarget(ped,pos);}
    if aim==() {return;}
    let start=plus(pos,vec3(0.0,0.0,0.42));
    if this.live.linked && this.bones && this.lead!=0 {
        let free=if this.lead==3 {7966} else {34606};
        let hand=native_vec3("0xBF1794B1E83F8039",[ped,free,zero()]);
        if finite(hand) && mag(diff(hand,pos))<1.5 {start=hand;}
    }
    let ray=diff(aim,start);
    if mag(ray)<0.01 {return;}
    // The equipped launcher in this build passes weapon flag 2, but
    // SHOOT_SINGLE_BULLET_BETWEEN_COORDS does not spawn its projectile.
    if this.gun==1897255226 {
        if !native_exists("0x5CE1AA79C886F927") || !native_exists("0x6256DACF8290A709") {
            notify("Launcher unavailable");log("RB launcher missing binding");return;
        }
        this.nextShot=now+0.55;
        let travel=limit(mag(ray)/78.0,0.05,3.5);
        let velocity=scale(ray,1.0/travel);
        velocity.z+=0.5*this.cfg.gravity*travel;
        this.rounds.push(#{p:start,v:velocity,age:0.0,owner:ped,cannon:false});
        log("RB launcher fired linked "+this.live.linked+" target "+aim);
        return;
    }
    let end=plus(aim,scale(unit(ray),0.5));
    native("0x389F90D37989AB34",[start,end,30,true,this.gun,ped,true,600.0,false]);
    if now>=this.shotLog {log("RB fire "+this.gun+" linked "+this.live.linked+" target "+aim);this.shotLog=now+1.0;}
}

// Layered screen-space flame. Reserve overlay space for the web and HUD.
fn emberDisc(x,y,r,color,n) {
    let step=2.0/n.to_float();
    let t= -1.0+step*0.5;
    for i in 0..n {
        let w=r*0.5625*sqrt(1.0-t*t);
        draw_rect(x-w,y+r*(t-step*0.5),2.0*w,step*r,color);
        t+=step;
    }
}
fn fireOrb(p,v,age) {
    let phase=age*31.0;
    let pulse=sin(phase)*0.65+sin(phase*1.73)*0.35;
    if this.fireLighting {native("0xF206D80B2D261FB3",[p,255,99,22,7.5,2.7+0.45*pulse]);}
    if !this.project || this.flameBudget<74 {return;}
    let xy=screen(p);
    if xy==() {return;}
    let x=xy[0];let y=xy[1];
    let eye=native_vec3("0x13D4BE90ACAD1FDA",[]);
    let range=mag(diff(p,eye));
    let r=limit(0.84/(6.0+range),0.011,0.046)*(1.0+0.07*pulse);
    let rear=screen(diff(p,scale(unit(v),limit(age*mag(v),0.0,7.0))));
    let dx=0.0;let dy=0.0;
    if rear!=() {
        dx=limit(rear[0]-x,-3.0*r,3.0*r);
        dy=limit(rear[1]-y,-5.0*r,5.0*r);
    }
    // 148 items near the camera, 74 at distance.
    let k=if range<55.0 && this.flameBudget>=148 {2} else {1};
    this.flameBudget-=74*k;
    emberDisc(x,y,r*2.05,"#ff260519",9*k);
    emberDisc(x,y,r*1.48,"#ff5a0345",9*k);
    for i in 0..5 {
        let t=1.0-0.2*i.to_float();
        let sway=sin(phase-5.0*t);
        let u=x+t*(dx+r*0.34*sway);let b=y+t*(dy-r*(1.65+0.32*pulse));
        emberDisc(u,b,r*(0.93-0.70*t),if i<2 {"#ff39049e"} else {"#ff7309da"},4*k);
    }
    // Stagger the sparks around the moving rim and drift into the wake.
    for j in 0..(5*k) {
        let a=j.to_float()*2.4+phase*0.32;
        let t=0.5+0.5*sin(phase*0.78+j.to_float()*3.7);
        let u=x+0.56*r*cos(a)*(1.0+t)+dx*t*0.67;
        let b=y+r*(sin(a)*(1.0+t)-t)+dy*t*0.67;
        draw_rect(u,b,r*(0.035+0.04*t),r*(0.08+0.16*t),if t>0.6 {"#ff8015bc"} else {"#ffe27be6"});
    }
    emberDisc(x,y,r,"#ff4102ee",12*k);
    emberDisc(x+0.06*r*sin(phase),y+0.05*r*pulse,r*0.82,"#ff8804ff",9*k);
    emberDisc(x-0.07*r*pulse,y+0.06*r,r*0.63,"#ffcb24ff",6*k);
    emberDisc(x,y+0.10*r,r*(0.40+0.05*pulse),"#fffbdcff",4*k);
}
fn npcImpact(ped,actor) {
    if !this.cfg.impactGore || !this.hitCheck || !actor.valid || actor==ped ||
        !native_bool("0xD1F0E9882BD42914",[actor]) || !native_bool("0xD225B15A307E896E",[actor]) ||
        native_bool("0x73934974EDACB3CB",[actor]) || !native_bool("0x566D8862467FF9E2",[actor]) {return;}
    if this.headFX && native_bool("0xA30CCB4C6C838EE9",[1897255226]) {
        native("0x5C72F0C5D2FA312C",[actor,1897255226]);
    }
    if this.poolFX && native_bool("0xD1F0E9882BD42914",[actor]) {native("0x0C1416C020317316",[actor]);}
}

// One swept segment per active round per frame. No blast on a miss or timeout.
fn flyRounds(ped,dt) {
    if this.rounds.len()==0 {return;}
    if !localSession(ped) {this.rounds=[];return;}
    let keep=[];let gravity=vec3(0.0,0.0,-this.cfg.gravity);
    for round in this.rounds {
        if round.owner!=ped {continue;}
        let accel=if round.cannon {zero()} else {gravity};
        let dest=ballistic(round.p,round.v,accel,dt);
        let id=native_int("0x5CE1AA79C886F927",[round.p,dest,511,ped,0]);
        let hit=readShape(id);
        if hit[0]==2 {
            let point=plus(hit[1],scale(hit[2],0.06));
            let power=if round.cannon {3.0} else {1.0};
            this.ownBlast(ped,point,power,0.25);
            if round.cannon {this.npcImpact(ped,hit[3]);}
            log("RB impact cannon "+round.cannon+" at "+point);continue;
        }
        if hit[0]!=0 {log("RB launcher sweep unavailable");continue;}
        round.age+=dt;
        if (round.cannon && round.age>=1.4) || round.age>=3.6 {log("RB launcher miss");continue;}
        round.p=dest;round.v=plus(round.v,scale(accel,dt));
        if round.cannon {this.fireOrb(dest,round.v,round.age);}
        else if this.project {
            let xy=screen(dest);
            if xy!=() {
                draw_rect(xy[0]-0.003,xy[1]-0.005,0.006,0.010,"#ff8329");
                draw_rect(xy[0]-0.0015,xy[1]-0.0025,0.003,0.005,"#fff1ac");
            }
        }
        keep.push(round);
    }
    this.rounds=keep;
}

// ---- solar.rhai ----
// Offline Solar Shot. No movement writes or task changes. Times in game seconds.
fn clearSolar() {
    this.flash=();
    this.cast="IDLE";this.suns=[];this.bursts=[];this.charge=0.0;
}
fn initSolar() {
    this.initHellfire();
    this.clearSolar();
    this.sphereSweep=native_exists("0xF608CDCF55A4837C");
    this.sunReady=native_exists("0x5CE1AA79C886F927") && native_exists("0x6256DACF8290A709");
}
fn sunMix(a,b,t) {plus(a,scale(diff(b,a),ease(t)))}
fn sunSize(c,q) {c.solarRadius+(c.solarMaxRadius-c.solarRadius)*q}
fn castPalm(ped,pos,arm) {
    if !this.bones {return ();}
    let bone=if arm==4 {7966} else {34606};
    let p=native_vec3("0xBF1794B1E83F8039",[ped,bone,zero()]);
    let span=mag(diff(p,pos));
    if finite(p) && span>0.035 && span<1.5 {p} else {()}
}
// Shoulder-relative cock, high arc, extension and cross-body follow-through.
fn overhand(ped,pos,arm,age,throwTime,follow) {
    if !this.ik {return;}
    let sign=if arm==4 {1.0} else {-1.0};
    let rot=native_vec3("0x7A22D9359FD97A42",[2]);
    if !finite(rot) {return;}
    let view=scale(facing(rot),cos(rot.x));view.z=sin(rot.x);
    let front=this.armBasis(ped);
    if front==() {front=facing(rot);}
    let side=vec3(front.y,-front.x,0.0);
    let reach=vec3(dot(view,side),dot(view,front),view.z);
    let socket=vec3(0.18*sign,0.0,0.43);
    let high=vec3(sign*0.39,-0.17,0.72);
    let cock=vec3(sign*0.43,-0.09,0.61+0.018*sin(age*6.0));
    let target=sunMix(vec3(sign*0.31,0.16,0.02),high,age/0.20);
    target=sunMix(target,cock,(age-0.20)/0.25);
    let end=plus(socket,scale(reach,0.64));
    if throwTime>=0.0 {
        let t=limit(throwTime/0.15,0.0,1.0);
        target=sunMix(cock,end,t);
        target.z+=0.22*sin(t*3.14159);
    }
    if follow>=0.0 {
        let across=plus(plus(socket,scale(reach,0.42)),vec3(-sign*0.22,0.0,-0.19));
        target=sunMix(end,across,follow/0.12);
        target=sunMix(target,vec3(sign*0.30,0.16,0.04),(follow-0.12)/0.13);
    }
    native("0x903113263CD8863E",[ped,arm,ped,-1,target,0,35,115]);
}
fn solarCast(ped,pos,dt) {
    if this.sunBlocked || !this.cfg.solarShot {this.cast="IDLE";return;}
    if this.sunHeld {native("0xF863094301664992",[0,this.coverKey,true]);}
    if this.cast=="IDLE" {
        if !this.sunEdge {return;}
        if !this.sunReady || !this.bones {notify("Solar Shot unavailable");return;}
        this.cast="WINDUP";this.castAge=0.0;this.heldAge=0.0;this.charge=0.0;
        this.throwTime= -1.0;this.follow= -1.0;this.letGo=false;this.castArm=4;
    }
    if this.live.linked && this.lead!=0 {this.castArm=7-this.lead;}
    if this.fpId!=0 && this.live.linked && this.vmOK && this.cfg.firstPersonArms && this.cfg.firstPersonHellfire {
        this.castArm=if this.vmSide>0.0 {3}else{4};
    }
    let arm=this.castArm;
    this.castAge+=dt;
    if this.cast=="RELEASE" {this.cast="RECOVERY";this.follow=0.0;}
    if this.cast=="RECOVERY" {
        this.follow+=dt;
        if this.follow>=0.25 {this.cast="IDLE";return;}
    } else if this.cast=="THROWING" {
        this.throwTime+=dt;
        if this.throwTime>=0.15 {this.cast="RELEASE";}
    } else {
        if !this.sunHeld {this.letGo=true;}
        if !this.letGo {this.heldAge+=dt;}
        this.charge=ease((this.heldAge-0.20)/limit(this.cfg.solarCharge-0.20,0.01,10.0));
        if this.castAge>=0.20 {this.cast="FORMING";}
        if this.castAge>=0.45 {
            if this.letGo {this.cast="THROWING";this.throwTime=0.0;}
            else {this.cast="CHARGING";}
        }
    }
    if this.castAge<0.085 {return;}
    if this.fpId==0 {this.overhand(ped,pos,arm,this.castAge,this.throwTime,this.follow);}
    let hand=if this.fpId!=0 {
        let depth=0.78+0.22*this.charge+0.13*ease(this.throwTime/0.15);
        this.eyePalm(if arm==4 {1.0} else {-1.0},depth)
    } else {this.castPalm(ped,pos,arm)};
    if hand==() {
        if this.cast=="RELEASE" {this.cast="IDLE";notify("Solar Shot | hand unavailable");}
        return;
    }
    let q=this.charge;let r=sunSize(this.cfg,q);
    if this.cast=="RECOVERY" {this.sunSparks(hand,this.follow,1.0-this.follow/0.25,true);return;}
    if this.cast=="RELEASE" {
        // Re-sample the moving wrist and the camera on the same tick, never the press pose.
        let aim=this.shotTarget(ped,pos);
        if aim==() || mag(diff(aim,hand))<0.01 {this.cast="IDLE";return;}
        let speed=this.cfg.solarSpeed+(this.cfg.solarMaxSpeed-this.cfg.solarSpeed)*q;
        let v=scale(unit(diff(aim,hand)),speed);
        this.suns.push(#{p:hand,v:v,r:r,q:q,age:0.0,spin:this.castAge,id:0,wait:0.0,debt:0.0,tip:hand});
        if this.hellfireOn() {this.flash=#{p:hand,v:v,r:r,q:q,age:0.0};}
        this.plasma(hand,v,r,q,0.0,true,this.castAge);return;
    }
    let formation=ease((this.castAge-0.20)/0.25);
    let lift=(0.07+r*0.72)*formation*(1.0-ease(this.throwTime/0.15));
    let center=if this.fpId!=0 {plus(hand,scale(this.fpUp,lift*0.25))} else {plus(hand,vec3(0.0,0.0,lift))};
    if formation<1.0 {this.sunSparks(center,this.castAge,1.0-formation,false);}
    if formation>0.0 {this.plasma(center,zero(),r*formation,q,this.castAge,false,0.0);}
}
fn sunHit(ped,hit,q) {
    let p=plus(hit[1],scale(hit[2],0.06));
    let power=this.cfg.solarPower+(this.cfg.solarMaxPower-this.cfg.solarPower)*q;
    this.ownBlast(ped,p,power,0.10+0.14*q);
    this.npcImpact(ped,hit[3]);
    if this.bursts.len()>=4 {this.bursts.remove(0);}
    this.bursts.push(#{p:p,q:q,age:0.0});
}
fn sunFlight(ped,dt) {
    let keep=[];
    for ball in this.suns {
        ball.age+=dt;ball.debt+=dt;
        if ball.age>this.cfg.solarLife {continue;}
        // Never advance past an outstanding sweep. Catch up from the last clear point.
        if ball.id==0 {
            ball.tip=plus(ball.p,scale(ball.v,ball.debt));ball.debt=0.0;ball.wait=0.0;
            if this.sphereSweep {
                ball.id=native_int("0xF608CDCF55A4837C",[ball.p,ball.tip,ball.r,511,ped,0]);
            }
        }
        let hit=if ball.id>0 {readShape(ball.id)} else {[-1]};
        ball.wait+=dt;
        if hit[0]<0 || (hit[0]==1 && ball.wait>0.10) {
            hit=readShape(native_int("0x5CE1AA79C886F927",[ball.p,ball.tip,511,ped,0]));
            if hit[0]!=0 && hit[0]!=2 {continue;}
        }
        if hit[0]==2 {this.sunHit(ped,hit,ball.q);continue;}
        if hit[0]==0 {ball.p=ball.tip;ball.id=0;}
        keep.push(ball);
    }
    this.suns=keep;
}
fn solarTick(ped,pos) {
    if !localSession(ped) || !native_bool("0x0430B50DC8065BD9",[ped]) {this.clearSolar();return;}
    let dt=native_float("0xEB31C3C7A18DFDD6",[]);
    if dt<=0.0 || dt>0.20 {this.cast="IDLE";return;}
    if this.suns.len()>0 {this.sunFlight(ped,dt);}
    let count=this.suns.len();
    this.solarCast(ped,pos,dt);
    this.launchFlare(dt);
    if this.bursts.len()>0 {this.sunBursts(dt);}
    // Newest first. Always prioritize the hand, then impacts, then shots in flight.
    for i in 0..count {
        let b=this.suns[count-1-i];
        this.plasma(b.p,b.v,b.r,b.q,b.age,true,b.spin);
    }
}

// ---- hellfire.rhai ----
// Visual-only adapter. The old plugin can run this bundle via the S1 fallback.
fn initHellfire() {
    this.flash=();this.textured=false;
    try {this.textured=draw_hellfire([-1,0,0,0,0,0,0,0,0,0]);}
    catch {this.textured=false;}
}
fn hellfireOn() {this.cfg.hellfire && this.textured}
fn fireVisible(eye,p,tolerance) {
    if mag(diff(p,eye))<=tolerance {return true;}
    let ray=native_int("0x5CE1AA79C886F927",[eye,p,17,this.actor,0]);
    let hit=readShape(ray);
    hit[0]==0 || (hit[0]==2 && mag(diff(hit[1],p))<=tolerance)
}
// Return true when handled, including geometry-hidden effects. Project the tail
// separately and shorten it at occlusion boundaries instead of bridging a wall.
fn fireImage(mode,p,v,h,q,t,spin) {
    if !this.hellfireOn() {return false;}
    if !this.project {return true;}
    let xy=screen(p);if xy==() {return true;}
    let eye=native_vec3("0x13D4BE90ACAD1FDA",[]);
    if !finite(eye) || !this.fireVisible(eye,p,0.09) {return true;}
    let dx=0.0;let dy=0.0;
    if mode==1 || mode==2 {
        let len=if mode==1 {-limit(t*mag(v),0.0,5.0+3.0*q)} else {1.5};
        let tail=plus(p,scale(unit(v),len));
        let uv=screen(tail);
        if uv!=() && this.fireVisible(eye,tail,0.09) {
            dx=limit(uv[0]-xy[0],-4.8*h,4.8*h);dy=limit(uv[1]-xy[1],-7.0*h,7.0*h);
        }
    }
    let rot=native_vec3("0x7A22D9359FD97A42",[2]);
    try {
        if draw_hellfire([mode,xy[0],xy[1],h,q,t,dx,dy,rot.z+spin*0.87,rot.x]) {return true;}
    } catch {this.textured=false;}
    false
}
fn launchFlare(dt) {
    if this.flash==() {return;}
    let f=this.flash;
    if f.age>=0.34 || !this.hellfireOn() {this.flash=();return;}
    let eye=native_vec3("0x13D4BE90ACAD1FDA",[]);
    let r=limit(f.r/limit(mag(diff(eye,f.p)),1.0,500.0),0.008,0.095);
    this.fireImage(2,f.p,f.v,r,f.q,f.age,0.0);
    this.flash.age+=dt;
}

// ---- plasma.rhai ----
// Transient lights and procedural overlay geometry. No persistent handles or textures.
fn sunLight(p,r,strength) {
    if this.fireLighting {native("0xF206D80B2D261FB3",[p,255,114,32,r,strength]);}
}
fn sunSparks(p,age,amount,outward) {
    this.sunLight(p,2.6,amount*0.9);
    if !this.project || this.flameBudget<16 {return;}
    let xy=screen(p);if xy==() {return;}
    if this.hellfireOn() && !this.fireVisible(native_vec3("0x13D4BE90ACAD1FDA",[]),p,0.09) {return;}
    this.flameBudget-=16;
    for i in 0..16 {
        let f=i.to_float();let a=f*2.4+age*13.0;
        let d=(0.016+0.017*sin(f*3.1+age*4.0))*(if outward {1.0-amount} else {amount});
        let size=amount*(0.001+0.001*abs(sin(a)));
        draw_rect(xy[0]+0.56*d*cos(a),xy[1]+d*sin(a)-age*0.03,size,size*2.5,if i%3==0 {"#fffac0ee"} else {"#ff8125dc"});
    }
}
fn plasma(p,v,r,q,age,flying,spin) {
    let phase=age*13.0;
    let pulse=0.6*sin(phase*3.1)+0.4*sin(phase*4.7);
    let strength=limit(r/0.18,0.0,1.0)*(1.9+3.8*q+0.29*pulse);
    this.sunLight(p,4.2+6.8*q,strength);
    if !this.project || this.flameBudget<12 {return;}
    let xy=screen(p);if xy==() {return;}
    let x=xy[0];let y=xy[1];
    let eye=native_vec3("0x13D4BE90ACAD1FDA",[]);
    let range=mag(diff(p,eye));
    // Project a camera-facing world radius, including zoom. Clamp the HUD footprint.
    let rim=screen(plus(p,scale(unit(cross(diff(p,eye),vec3(0.0,0.0,1.0))),r)));
    let radius=r/limit(range,1.0,500.0);
    if rim!=() && abs(rim[0]-x)>0.00001 {radius=abs(rim[0]-x)*1.778;}
    let h=limit(radius,if flying {0.008+0.005*q} else {0.001},0.065+0.038*q)*(1.0+0.042*pulse);
    if this.fireImage(if flying {1} else {0},p,v,h,q,age,spin) {return;}
    if this.flameBudget<80 {
        this.flameBudget-=12;
        emberDisc(x,y,h,"#ff6305e0",7);emberDisc(x,y,h*0.55,"#fff8abff",5);return;
    }
    let k=if this.flameBudget>=160 && range<55.0 {2} else {1};
    this.flameBudget-=80*k;
    let dx=0.0;let dy=0.0;
    if flying {
        let tail=screen(diff(p,scale(unit(v),limit(age*mag(v),0.0,4.0+3.0*q))));
        if tail!=() {dx=limit(tail[0]-x,-4.0*h,4.0*h);dy=limit(tail[1]-y,-6.0*h,6.0*h);}
    }
    emberDisc(x,y,h*1.94,"#ff37051e",8*k);
    emberDisc(x,y,h*1.37,"#ff690842",8*k);
    // Two interleaving streamers taper toward the previous flight path.
    for j in 0..(6*k) {
        let t=(j.to_float()+1.0)/(6.0*k.to_float());
        let a=phase*2.1-t*8.0+j.to_float()*3.14;
        let u=x+t*dx+0.28*h*sin(a);
        let w=y+t*dy+h*(0.42*cos(a)-t*(if flying {1.65} else {0.78}));
        emberDisc(u,w,h*(0.68-0.59*t),if j%2==0 {"#ff48057d"} else {"#ff960781"},3);
        draw_rect(u+h*t*0.43*sin(a*4.2),w-h*t*0.91,h*0.045,h*0.115,"#ffd477ed");
    }
    // Vary each latitude and rotate filaments over the visible hemisphere.
    let n=12*k;let step=2.0/n.to_float();
    for i in 0..n {
        let t=(i.to_float()+0.5)*step-1.0;
        let arc=sqrt(1.0-t*t);let flow=phase+4.0*t+0.48*sin(t*9.0-phase);
        let width=h*0.5625*arc*(1.0+0.065*sin(flow*3.0)+0.04*cos(t*17.0-phase));
        let mid=x+0.06*h*sin(t*7.0+phase);
        let top=y+h*(t-step*0.5);
        draw_rect(mid-width,top,2.0*width,step*h,if sin(flow*2.0)>0.0 {"#ff8107fd"} else {"#f84302fc"});
        draw_rect(mid+width*(0.81*sin(flow)-0.095),top,width*0.19,step*h,if cos(flow)>0.0 {"#fff692ff"} else {"#ffb619d0"});
    }
    emberDisc(x+h*0.044*sin(phase),y,h*0.67,"#ffbd14ce",9*k);
    emberDisc(x,y+h*0.04*pulse,h*(0.41+0.06*pulse),"#fffac4ff",7*k);
}
fn sunBursts(dt) {
    let alive=[];
    for b in this.bursts {
        let t=b.age;b.age+=dt;
        if t>0.80 {continue;}
        alive.push(b);
        let q=b.q;let fade=1.0-ease(t/0.52);
        if fade>0.0 {this.sunLight(b.p,9.0+7.0*q,fade*(6.0+6.0*q));}
        if !this.project || this.flameBudget<42 {continue;}
        let xy=screen(b.p);if xy==() {continue;}

        let eye=native_vec3("0x13D4BE90ACAD1FDA",[]);
        let r=limit((1.1+1.9*q)/(3.0+mag(diff(b.p,eye))),0.012,0.16);
        if this.fireImage(3,b.p,zero(),r,q,t,0.0) {continue;}
        this.flameBudget-=42;
        let x=xy[0];let y=xy[1];let wave=r*(0.20+0.8*ease(t/0.22));
        if t<0.33 {
            emberDisc(x,y,wave,if t<0.17 {"#ff5a078c"} else {"#ff380431"},12);
            emberDisc(x,y,wave*fade*0.74,if t<0.08 {"#fffdebfa"} else {"#ffb82196"},10);
        } else {
            emberDisc(x+r*0.13*sin(t*6.0),y-r*t*1.45,r*(0.36+t),if t<0.56 {"#43332c4a"} else {"#574b421b"},12);
        }
        for i in 0..20 {
            let a=i.to_float()*2.4;let d=r*(0.48+0.55*abs(sin(a*5.1)))*(0.1+2.1*ease(t/0.72));
            draw_rect(x+0.56*d*cos(a),y+d*sin(a)+r*t*t,r*0.026,r*0.053,if t<0.35 {"#ffdf73fa"} else {"#ff590770"});
        }
    }
    this.bursts=alive;
}

// ---- clipindex.rhai ----
// SixNG 0.53.1 clips, installed anim.rpf 1.0.2.1. Dictionary, clip, key, seconds.
fn airIndex() {
    [
        ["gameplay@locomotion@airborne@skydive@freefall@normal@unarmed@idle", "idle", "71c21326", 5.0],
        ["gameplay@locomotion@airborne@skydive@freefall@normal@unarmed@move_fast", "move", "e61dc582", 5.0],
        ["gameplay@locomotion@airborne@parachuting@normal@unarmed@move", "idle_wind", "2a816907", 5.833],
        ["gameplay@locomotion@airborne@skydive@freefall@normal@unarmed@move", "move", "e61dc582", 5.0],
        ["gameplay@locomotion@airborne@parachuting@normal@unarmed@move", "base", "44e21c90", 0.033],
        ["gameplay@locomotion@airborne@parachuting@normal@unarmed@accelerate", "base", "44e21c90", 0.033],
        ["gameplay@locomotion@airborne@parachuting@normal@unarmed@decelerate", "base", "44e21c90", 0.033],
        ["gameplay@locomotion@airborne@skydive@freefall@normal@unarmed@tricks", "trick_a", "9c9f5d93", 3.667],
        ["gameplay@locomotion@airborne@skydive@freefall@normal@unarmed@idle", "static_-180", "29829e95", 5.0],
        ["gameplay@locomotion@airborne@skydive@freefall@normal@unarmed@idle", "static_-90", "d0e694b2", 5.0],
        ["gameplay@locomotion@airborne@skydive@freefall@normal@unarmed@idle", "static_0", "e355be86", 5.0],
        ["gameplay@locomotion@airborne@skydive@freefall@normal@unarmed@idle", "static_180", "8332b7fb", 5.0],
        ["gameplay@locomotion@airborne@skydive@freefall@normal@unarmed@idle", "static_90", "8835cdba", 5.0],
        ["gameplay@locomotion@airborne@skydive@freefall@normal@unarmed@move_fast", "pitch_d2", "850583ea", 5.0],
        ["gameplay@locomotion@airborne@skydive@freefall@normal@unarmed@move_fast", "pitch_u2", "8629377c", 5.0],
        ["gameplay@locomotion@airborne@skydive@freefall@normal@unarmed@move_fast", "roll_l2", "9294094a", 5.0],
        ["gameplay@locomotion@airborne@skydive@freefall@normal@unarmed@move_fast", "roll_r2", "a411b2f9", 5.0],
        ["gameplay@locomotion@airborne@skydive@freefall@normal@unarmed@move_fast", "turn_l2", "c4023dfe", 5.0],
        ["gameplay@locomotion@airborne@skydive@freefall@normal@unarmed@move_fast", "turn_r2", "9fea77bb", 5.0],
        ["gameplay@locomotion@airborne@parachuting@normal@unarmed@move", "flare", "b0acde2d", 0.033],
        ["gameplay@locomotion@airborne@parachuting@normal@unarmed@move", "idle_additive", "63e72357", 3.333],
        ["gameplay@locomotion@airborne@parachuting@normal@unarmed@move", "idle_wind_add", "56ca01b7", 5.833],
        ["gameplay@locomotion@airborne@parachuting@normal@unarmed@move", "landing", "0fa9b6c5", 1.233],
        ["gameplay@locomotion@airborne@parachuting@normal@unarmed@move", "lean_lt", "3983404a", 0.033],
        ["gameplay@locomotion@airborne@parachuting@normal@unarmed@move", "lean_rt", "0ebd63eb", 0.033],
        ["gameplay@locomotion@airborne@parachuting@normal@unarmed@move", "open", "9c783318", 2.0],
        ["gameplay@locomotion@airborne@parachuting@normal@unarmed@move", "sweep", "7a0c4863", 5.833],
        ["gameplay@locomotion@airborne@skydive@freefall@normal@unarmed@move", "pitch_d2", "850583ea", 5.0],
        ["gameplay@locomotion@airborne@skydive@freefall@normal@unarmed@move", "pitch_u2", "8629377c", 5.0],
        ["gameplay@locomotion@airborne@skydive@freefall@normal@unarmed@move", "roll_l2", "9294094a", 5.0],
        ["gameplay@locomotion@airborne@skydive@freefall@normal@unarmed@move", "roll_r2", "a411b2f9", 5.0],
        ["gameplay@locomotion@airborne@skydive@freefall@normal@unarmed@move", "turn_l2", "c4023dfe", 5.0],
        ["gameplay@locomotion@airborne@skydive@freefall@normal@unarmed@move", "turn_r2", "9fea77bb", 5.0],
        ["gameplay@locomotion@airborne@parachuting@normal@unarmed@accelerate", "idle_additive", "63e72357", 3.333],
        ["gameplay@locomotion@airborne@parachuting@normal@unarmed@accelerate", "idle_wind_add", "56ca01b7", 5.833],
        ["gameplay@locomotion@airborne@parachuting@normal@unarmed@accelerate", "lean_lt", "3983404a", 0.033],
        ["gameplay@locomotion@airborne@parachuting@normal@unarmed@accelerate", "lean_rt", "0ebd63eb", 0.033],
        ["gameplay@locomotion@airborne@parachuting@normal@unarmed@decelerate", "idle_additive", "63e72357", 3.333],
        ["gameplay@locomotion@airborne@parachuting@normal@unarmed@decelerate", "idle_wind_add", "56ca01b7", 5.833],
        ["gameplay@locomotion@airborne@parachuting@normal@unarmed@decelerate", "lean_lt", "3983404a", 0.033],
        ["gameplay@locomotion@airborne@parachuting@normal@unarmed@decelerate", "lean_rt", "0ebd63eb", 0.033],
        ["gameplay@locomotion@airborne@skydive@freefall@normal@unarmed@tricks", "trick_b", "6263691c", 5.333],
        ["gameplay@locomotion@airborne@skydive@freefall@normal@unarmed@tricks", "trick_c", "3803145c", 3.833]
    ]
}

// ---- preview.rhai ----
// P30: opt-in, offline animation tasks only. Never owns locomotion.
fn initPreview() {
    this.previewOpen=false;this.previewRows=();this.pick=0;
    this.clipRequested=false;this.clipSent=false;this.clipPed=();
    this.clipRate=1.0;this.clipLoop=true;this.clipAuto=false;
    this.clipVerified=[];this.clipGround=false;this.clipAir=false;
    this.clipStatus="Stopped";this.dictStatus="Idle";this.clipClock=0.0;
    this.clipMode="manual";this.clipAvailable=false;
}
fn unplay() {
    // Stop only our exact pair. STOP_ANIM_PLAYBACK would also affect other tasks.
    if this.clipSent {
        this.clipSent=false;
        try {
            if this.clipPed==player() {
                native("0x2BF15FF56800C95E",[this.clipPed,this.dictKey,this.clipKey,-4.0]);
            }
        } catch {log("P30 stop rejected");}
    }
    if this.clipRequested {
        this.clipRequested=false;
        try {native("0xAC5CC2B9B89CEBAF",[this.dictKey]);} catch {log("P30 dictionary release failed");}
    }
    this.dictStatus="Idle";this.clipStatus="Stopped";this.clipClock=0.0;
}
fn closePreview() {
    this.unplay();this.previewOpen=false;this.clipAuto=false;this.clipPed=();
}
fn chooseClip(index,now) {
    this.unplay();this.pick=index;
    let row=this.previewRows[index];
    this.dictKey=joaat(row[0]);this.clipKey=joaat(row[1]);
    if !this.clipAvailable {this.dictStatus="Missing SDK binding";return;}
    if !native_bool("0xF280EAF2AC80BB34",[this.dictKey]) {this.dictStatus="Dictionary absent";return;}
    native("0xCDE06B4B579D5D52",[this.dictKey]);
    this.clipRequested=true;this.dictStatus="Loading";this.clipStatus="Waiting";
    this.clipDeadline=now+4.0;this.clipPoll=now;this.clipChanges=0;
    this.clipPrev=();this.clipPoint=();this.clipMoved=0.0;
}
fn previewPhase() {
    if this.live.linked {
        if this.live.motor {return "pull";}
        if this.controlPose=="hang" {return "hang";}
        return "swing";
    }
    if this.controlPose=="release" || this.releasedNow {return "release";}
    if this.actualAir || this.actualFall {return "freefall";}
    "ground"
}
fn clipFollow(now) {
    let phase=this.previewPhase();
    if phase==this.clipMode {return;}
    this.clipMode=phase;
    // Use only live-confirmed pairs. Never issue the same task per tick.
    let index=switch phase {
        "pull"=>1, "swing"=>2, "release"=>3, "hang"=>4, "freefall"=>0, _=> -1
    };
    if index<0 {this.unplay();return;}
    if !this.clipVerified.contains(index) {
        this.unplay();this.clipStatus="Preview this phase first";return;
    }
    if index!=this.pick || !this.clipRequested {this.chooseClip(index,now);}
}
fn pollClip(ped,now) {
    if !this.clipRequested || now<this.clipPoll {return;}
    this.clipPoll=now+0.05;
    if !this.clipSent {
        if !native_bool("0xFF64BF35D8009017",[this.dictKey]) {
            if now>this.clipDeadline {this.unplay();this.dictStatus="Load timeout";}
            return;
        }
        this.dictStatus="Loaded";
        play_air_clip(ped,this.dictKey,this.clipKey,this.clipRate,this.clipLoop);
        this.clipSent=true;this.clipStatus="Sent / checking phase";this.clipAdvance=now;
        log("P30 submitted "+this.pick+" "+this.previewRows[this.pick][2]);
        return;
    }
    let phase=native_float("0x61D7758C9D8ADFC7",[ped,this.dictKey,this.clipKey]);
    let p=native_vec3("GET_ENTITY_COORDS",[ped,false]);
    let air=native_bool("0xB68DFF497791C813",[ped]) || native_bool("0x0E3B205C046D5EFD",[ped]);
    let rag=native_bool("0xA7E3A4AAB81B1688",[ped]);
    this.clipBody=if rag {"ragdoll"} else if air {"air"} else {"ground"};
    if this.clipPoint!=() {this.clipMoved=mag(diff(p,this.clipPoint));}
    this.clipPoint=p;
    if phase>=0.0 && phase<=1.0 {
        this.clipClock=phase;
        if this.clipPrev!=() && phase>this.clipPrev+0.0001 {
            this.clipAdvance=now;this.clipChanges+=1;
            if this.clipChanges>=2 {
                this.clipStatus="Phase advancing";
                if !this.clipVerified.contains(this.pick) {
                    this.clipVerified.push(this.pick);log("P30 phase advancing "+this.pick+" "+this.clipBody);
                }
                if !air && !rag && this.clipMoved<0.015 {this.clipGround=true;}
                if air && this.clipMoved>0.08 && this.clipMoved<8.0 {this.clipAir=true;}
            }
        }
        this.clipPrev=phase;
    }
    if now-this.clipAdvance>0.75 {
        this.clipStatus=if this.clipChanges>=2 {"Ended / interrupted"} else {"No phase change"};
        this.clipChanges=0;
    }
}
fn previewTick(now) {
    if key_pressed("F11") && this.previewOpen {this.closePreview();return;}
    let ped=player();
    if !this.enabled || !ped.valid || in_vehicle() || !localSession(ped) ||
        native_bool("0x18AFB44582A4E077",[ped]) || (this.previewOpen && ped!=this.clipPed) {
        if !this.previewOpen {notify("P30 | Enable Highline on foot offline");}
        this.closePreview();return;
    }
    if !this.previewOpen {
        this.previewOpen=true;this.clipPed=ped;this.clipBody="ready";this.clipMode="manual";
        if this.previewRows==() {this.previewRows=airIndex();}
        this.clipAvailable=true;
        for id in ["0xF280EAF2AC80BB34","0xCDE06B4B579D5D52","0xFF64BF35D8009017","0xAC5CC2B9B89CEBAF",
                   "0xB818030E885E113A","0x2BF15FF56800C95E","0x61D7758C9D8ADFC7"] {
            if !native_exists(id) {this.clipAvailable=false;this.dictStatus="Missing "+id;break;}
        }
    }
    let n=this.previewRows.len();
    try {
        let step=if key_pressed("PAGEDOWN") {1} else if key_pressed("PAGEUP") {-1} else {0};
        let replay=key_pressed("ENTER");
        if key_pressed("L") {this.clipLoop=!this.clipLoop;replay=this.clipRequested;}
        if key_pressed("R") {
            this.clipRate=if this.clipRate==1.0 {0.5} else if this.clipRate==0.5 {1.5} else {1.0};
            replay=this.clipRequested;
        }
        if key_pressed("END") {this.clipAuto=false;this.unplay();}
        else if step!=0 || replay {
            this.clipAuto=false;this.chooseClip((this.pick+n+step)%n,now);
        } else if key_pressed("HOME") {
            if this.clipAuto {this.clipAuto=false;this.unplay();}
            else if this.clipGround && this.clipAir {this.clipAuto=true;this.clipMode="manual";this.clipLoop=true;}
            else {notify("Preview stationary and moving in air first");}
        }
        if this.clipAuto {this.clipFollow(now);} else {this.clipMode="manual";}
        this.pollClip(ped,now);
    } catch (err) {
        this.clipAuto=false;this.unplay();this.clipStatus="Native rejected / check log";log("P30 "+err);
    }
    let row=this.previewRows[this.pick];
    draw_rect(0.022,0.13,0.66,0.177,"#0a101deb");
    draw_text("P30  "+(this.pick+1)+"/"+n+"   "+this.clipMode+"   "+this.dictStatus+"   "+this.clipStatus,0.033,0.14);
    draw_text(row[0],0.033,0.171,#{size:16});
    draw_text(row[1]+"   0x"+row[2]+"   "+row[3]+" s   "+this.clipRate+"x   loop "+this.clipLoop,0.033,0.197);
    draw_text(this.clipBody+"   phase "+(this.clipClock*100.0).round()+"%   Ground "+this.clipGround+"   Air motion "+this.clipAir,0.033,0.225,#{size:17});
    draw_text("Enter play   PgUp/Dn cycle   R rate   L loop   End stop   Home auto   F11 close",0.033,0.263,#{size:16});
}

// ---- controlled.rhai ----
// F4 keeps P27 ownership. F5 changes only ragdoll permission and IK.
// No animation task has verified independent root motion on this build.
fn initControl() {
    this.stances=false;this.experimental=false;this.modeEdge=false;this.modeKeys=0;
    this.canBrace=native_exists("0xA95AB1D54ED7C88F");
    this.canImpact=native_exists("0x38B06F0020E78AE1");
    this.canRecover=native_exists("0x0D0FF113D58B1E2A");
    this.canChute=native_exists("0xF0E3EDFF82317425");
    this.canSwim=native_exists("0xED6A4B3D621CD89C");
    this.canClimb=native_exists("0xB74019DCAC1734B0");
    this.guardPed28=();this.controlUntil= -1.0;this.releaseUntil= -1.0;
    this.bypass="";this.rearmAt= -1.0;this.missTime=0.0;this.launchTest=();this.launchChecked=false;
    this.controlPose="ground";this.lastPhase28="";this.lastBrace28=false;
    this.priorCmd=();this.priorPoint=();this.priorAt= -1.0;this.priorDrive="none";
    this.priorMode="";this.travelDelta=();this.trackingError=();this.upState=false;
    this.contact28=false;this.special28=false;this.chute28=false;this.ikAt= -1.0;
}
fn unbrace28() {
    if this.guardPed28!=() {
        if native_bool("0xD1F0E9882BD42914",[this.guardPed28]) {
            native("0xA95AB1D54ED7C88F",[this.guardPed28,true]);
        }
        this.guardPed28=();
    }
}
fn resetControl() {
    this.unbrace28();this.controlUntil= -1.0;this.releaseUntil= -1.0;
    this.bypass="";this.missTime=0.0;this.launchTest=();this.launchChecked=false;this.controlPose="ground";
    this.priorCmd=();this.priorPoint=();this.priorDrive="none";this.ikAt= -1.0;
}
fn selectControl() {
    let keys=if key_down("F4") || key_pressed("F4") {1} else if key_down("F5") || key_pressed("F5") {2} else if key_down("F3") || key_pressed("F3") {3} else {0};
    let press=keys!=0 && keys!=this.modeKeys;this.modeKeys=keys;
    if !press {return;}
    if keys==2 && !this.canBrace {notify("P28 unavailable | no ragdoll control");return;}
    let next=keys==2;
    let active=keys==3;
    if this.experimental!=next || this.stances!=active {
        this.flushAir();this.modeEdge=true;
        if next && this.brace==true {
            // Transfer the existing permission without a one-frame gap.
            this.guardPed28=this.owner;this.brace=false;
        }
        if !next {
            let transfer=!active && this.guardPed28!=() && this.guardPed28==this.owner && !this.stride &&
                native_bool("0xB68DFF497791C813",[this.owner]) && !native_bool("0xA7E3A4AAB81B1688",[this.owner]);
            if transfer {this.brace=true;this.guardPed28=();}
            this.unbrace28();
        }
        if active && this.brace==true {
            if this.owner!=() && native_bool("0xD1F0E9882BD42914",[this.owner]) {
                native("0xA95AB1D54ED7C88F",[this.owner,true]);
            }
            this.brace=false;
        }
        this.stances=active;this.resetStance();
        this.experimental=next;this.bypass="";this.missTime=0.0;
        this.launchTest=();this.launchChecked=false;this.controlUntil= -1.0;this.releaseUntil= -1.0;
    }
    let msg=if active {"P29 | Procedural stances"} else if next {"P28 | Controlled trial"} else {"P27 | Original traversal"};
    notify(msg);log(msg);
}
fn hold28(ped) {
    if !this.experimental || this.special28 || this.bypass!="" || this.guardPed28==ped {return;}
    this.unbrace28();
    native("0xA95AB1D54ED7C88F",[ped,false]);
    this.guardPed28=ped;
}
fn yield28(reason,now) {
    this.unbrace28();this.bypass=reason;this.rearmAt=now+0.45;
    this.missTime=0.0;this.modeEdge=true;
    log("HL29 native recovery "+reason);
}
// Match the previous writer to this frame's world displacement. Never
// compare a fresh climbing command to a pre-command ground observation.
fn beforeMovement(now) {
    let ped=this.bodyPed;let pos=this.bodyPoint;let h=this.bodyDt;
    let air=this.actualAir || this.actualFall;
    this.travelDelta=();this.trackingError=();this.contact28=false;
    this.upState=this.canRecover && this.actualRag==false && native_bool("0x0D0FF113D58B1E2A",[ped]);
    this.chute28=this.canChute && air && native_bool("0xF0E3EDFF82317425",[ped]);
    this.special28=(this.canSwim && native_bool("0xED6A4B3D621CD89C",[ped])) ||
        (this.canClimb && native_bool("0xB74019DCAC1734B0",[ped]));
    if this.priorPoint!=() && now-this.priorAt<0.18 && h>0.001 && h<=0.12 {
        this.travelDelta=diff(pos,this.priorPoint);
        if this.priorCmd!=() {
            let measured=scale(this.travelDelta,1.0/h);
            let speed=mag(this.priorCmd);
            this.trackingError=mag(diff(this.priorCmd,measured));
            if speed>12.0 && this.trackingError>11.0 && mag(measured)<speed*0.60 && this.canImpact {
                this.contact28=native_bool("0x38B06F0020E78AE1",[ped]);
            }
            if this.priorDrive=="solver" && speed>1.0 && mag(measured)<speed*0.12 {
                this.missTime+=h;
            } else {this.missTime=0.0;}
        } else {this.missTime=0.0;}
    } else {this.missTime=0.0;}
    if air {this.controlUntil=now+0.16;}
    if this.experimental {
        if this.special28 {this.unbrace28();return;}
        if this.bypass!="" && now>=this.rearmAt && !this.live.linked && !this.buttonRT && !air && !this.actualRag {
            this.bypass="";
        }
        if this.guardPed28!=() && this.contact28 {this.yield28("impact",now);}
        if this.guardPed28!=() && this.missTime>=0.28 {this.yield28("blocked",now);}
        if air || now<this.controlUntil || (this.buttonRT && (this.buttonA || this.actualRag)) {
            this.hold28(ped);
        } else {this.unbrace28();}
    }
}
fn phase28(now,attached,powered,v) {
    if this.special28 {return "native";}
    if this.bypass!="" {return this.bypass;}
    let air=this.actualAir || this.actualFall;
    if this.actualRag && !air && !powered && attached {return "recovery";}
    if !air && now>=this.controlUntil {
        if attached && powered {return "departure";}
        if this.bodyPhase!="ground" {return "landing";}
        return "ground";
    }
    if !air {return "landing";}
    if attached {
        if powered {return "retract";}
        if mag(v)<2.5 {return "hang";}
        if v.z>0.8 {return "ascending";}
        if v.z< -0.8 {return "descending";}
        return "swing";
    }
    if now<this.releaseUntil {return "release";}
    "freefall"
}
// A shared local-space pose is blended between phases by poseBlend.
// Only verified hand slots 3 and 4 are used. The game animates the legs.
fn balance28(phase,side) {
    switch phase {
        "departure"=>vec3(side*0.41,-0.17,0.22),
        "retract"=>vec3(side*0.34,-0.22,0.12),
        "hang"=>vec3(side*0.23,0.08,-0.03),
        "descending"=>vec3(side*0.59,0.08,0.32),
        "ascending"=>vec3(side*0.46,-0.21,0.19),
        "release"=>vec3(side*0.64,-0.12,0.39),
        "freefall"=>vec3(side*0.56,0.24,0.33),
        "landing"=>vec3(side*0.38,0.23,0.16),
        _=>vec3(side*0.46,0.12,0.22)
    }
}
fn recordControl(now) {
    let linked=this.live.linked;
    let moving=linked && !this.stride;
    let mode=if this.stances {"P29"} else if this.experimental {"P28"} else {"P27"};
    let owner=if moving {"solver"} else if this.releasedNow && this.exitReady {"release"} else {"native"};
    let powered=moving && this.live.motor;
    if !powered {this.launchChecked=false;}
    if powered && !this.launchChecked && this.launchTest==() && !this.actualAir && !this.actualFall {
        this.launchTest=#{at:now,p:this.bodyPoint,mode:mode};
    }
    if this.launchTest!=() {
        let rise=this.bodyPoint.z-this.launchTest.p.z;
        let elapsed=now-this.launchTest.at;
        let lifted=(this.actualAir || this.actualFall) && rise>0.20;
        if lifted || elapsed>=0.35 || !powered {
            log("HL29 launch "+this.launchTest.mode+" seconds "+elapsed+" rise "+rise+" lifted "+lifted+" rag "+this.actualRag);
            if this.experimental && powered && !lifted && elapsed>=0.35 && rise<0.15 && this.guardPed28!=() && !this.actualAir && !this.actualFall {
                this.yield28("ground stall",now);
            }
            this.launchTest=();this.launchChecked=true;
        }
    }
    this.priorPoint=this.bodyPoint;this.priorAt=now;this.priorMode=mode;
    this.priorDrive=owner;
    this.priorCmd=if moving {this.driveV} else if owner=="release" {this.releaseV} else {()};
}

// ---- stances.rhai ----
// F3. No gravity, permission, collision, task, root rotation or linear
// velocity writes. A stance is an entity-frame target plus two hand goals.
fn resetStance() {
    this.stance="ground";this.lastStance="";this.wristError=();
    this.pullLean=zero();this.stanceCorrection=();this.swingAxis=();
}
fn chooseStance(v,air) {
    if this.special28 || !air {return "ground";}
    if !this.live.linked {
        if v.z>1.3 || (this.stance=="rise" && v.z>0.2) {return "rise";}
        return "fall";
    }
    if this.live.motor {return "power";}
    let slow=if this.stance=="hang" {3.1} else {1.65};
    if this.live.taut && mag(v)<slow {return "hang";}
    "swing"
}
// A full turn is never needed. Use the shortest unit quaternion mapping
// measured up onto the goal, then twist the corrected forward around it.
// No native quaternion getter or assumed Euler convention.
fn stanceError(u,f,goal,heading) {
    let c=limit(dot(u,goal),-1.0,1.0);
    let w=sqrt((1.0+c)*0.5);
    let q=cross(u,goal);
    if w>0.001 {q=scale(q,0.5/w);}
    else {
        q=if this.swingAxis!=() {unit(plane(this.swingAxis,u))} else {f};
        if mag(q)<0.9 {q=f;}
        w=0.0;
    }
    if w<0.05 && this.swingAxis!=() && dot(q,this.swingAxis)<0.0 {
        q=scale(q,-1.0);w= -w;
    }
    if mag(q)>0.2 {this.swingAxis=unit(q);}
    let rotated=plus(f,scale(cross(q,plus(cross(q,f),scale(f,w))),2.0));
    let forward=unit(plane(heading,goal));
    let yaw=acos(limit(dot(rotated,forward),-1.0,1.0));
    if dot(cross(rotated,forward),goal)<0.0 {yaw= -yaw;}
    // Soft yaw authority leaves room for collision response.
    let half=0.5*yaw*0.38;
    let twist=scale(goal,sin(half));
    let imag=plus(plus(scale(q,cos(half)),scale(twist,w)),cross(twist,q));
    let real=limit(w*cos(half)-dot(twist,q),-1.0,1.0);
    if real< -0.05 {imag=scale(imag,-1.0);real= -real;}
    scale(unit(imag),2.0*acos(real))
}
fn stanceUp(pos,v,heading,turn,dt) {
    let up=vec3(0.0,0.0,1.0);
    let magnitude=limit(mag(horizontal(v))/36.0,0.0,1.0);
    let lean=zero();
    if this.live.linked {
        let line=unit(diff(this.live.anchor,pos));
        let load=limit(this.live.tension/(this.live.mass*19.62),0.0,1.0);
        let accel=cap(horizontal(this.live.a),22.0);
        this.pullLean=plus(this.pullLean,scale(diff(accel,this.pullLean),blendGain(dt,0.16)));
        if this.stance=="power" {
            lean=plus(scale(horizontal(line),0.43),scale(this.pullLean,0.012));
        } else if this.stance=="hang" {
            lean=scale(horizontal(line),0.16);
        } else {
            lean=plus(scale(horizontal(line),0.17+0.29*load),scale(heading,0.11*magnitude));
        }
        lean=plus(lean,scale(turn,0.12*magnitude));
    } else {
        this.pullLean=zero();
        if this.stance=="rise" {
            lean=scale(heading,-0.09*magnitude);
        } else {
            let dive=limit(-v.z/42.0,0.0,1.0);
            lean=plus(scale(heading,0.14+0.59*magnitude+0.25*dive),scale(turn,0.16));
        }
    }
    unit(plus(up,cap(lean,0.95)))
}
// Use the known shoulder and hand offsets. IK receives bounded, blended
// local positions. Do not feed actual wrist tracking error into motion.
fn stanceArms(line,distance,v,up,sign,load) {
    let pull=this.stance=="power";
    let hang=this.stance=="hang";
    let chest=plus(vec3(0.0,0.0,0.44),scale(line,if pull {0.065} else {0.035*load}));
    let shoulder=plus(chest,vec3(sign*0.184,0.0,0.0));
    let ray=diff(scale(line,distance),shoulder);
    let reach=if pull {0.59} else if hang {0.56} else {0.53+0.055*load};
    let hand=plus(shoulder,scale(unit(ray),limit(mag(ray)-0.04,0.0,reach)));
    let other=plus(chest,vec3(-sign*0.184,0.0,0.0));
    let trail=cap(scale(v,1.0/17.0),1.0);
    let offset=if pull {
        diff(vec3(-sign*0.14,-0.11,-0.10),scale(trail,0.39))
    } else if hang {
        plus(scale(up,-0.47),vec3(-sign*0.055,0.06,0.0))
    } else {
        let speed=limit(mag(plane(trail,line)),0.0,1.0);
        diff(plus(vec3(-sign*(0.16+0.25*speed),0.03,0.0),scale(up,-0.31+0.18*speed)),scale(plane(trail,line),0.24))
    };
    [hand,plus(other,cap(offset,0.56))]
}

// ---- airborne.rhai ----
// Presentation and angular feedback only. Never write position, linear
// velocity, gravity, tasks or ragdoll permissions from this controller.
fn initBody() {
    this.rootBasis=native_exists("0x4F1ED7B7E7660CD7");
    this.spinWrite=native_exists("0x6C024422F1CAC1EA");
    this.wasLinked=false;this.lastRag=false;this.lastAir=false;this.lastFall=false;this.airRows=[];this.airFlush=0.0;this.airNext=0.0;this.inputBits= -1;
    this.rawLT=();this.bodyPos=();this.bodyStamp= -1.0;
    this.resetFlight();
}
fn resetFlight() {
    this.resetStance();this.clearPose();this.flightUntil= -1.0;this.bodyPhase="ground";
    this.axisF=();this.axisU=();this.omega=();this.tilt=();this.spinCmd=();
    this.travelFacing=();this.goalUp=();this.bodyPos=();this.bodyStamp= -1.0;
}
// Relative basis logarithm. Reject aliases near a half-turn between samples.
fn measuredSpin(f,u,nextF,nextU,h) {
    if h<0.002 || h>0.085 || f==() {return ();}
    let r=cross(f,u);let nextR=cross(nextF,nextU);
    let cosine=limit(0.5*(dot(f,nextF)+dot(u,nextU)+dot(r,nextR)-1.0),-1.0,1.0);
    if cosine< -0.9 {return ();}
    let axis=scale(plus(plus(cross(f,nextF),cross(u,nextU)),cross(r,nextR)),0.5);
    let sine=mag(axis);
    if sine<0.00001 {return zero();}
    scale(axis,acos(cosine)/(sine*h))
}
fn tiltAxis(up,goal,f) {
    let axis=cross(up,goal);
    let angle=acos(limit(dot(up,goal),-1.0,1.0));
    if mag(axis)<0.001 && angle>3.0 {return scale(f,angle);}
    scale(unit(axis),angle)
}
fn dampSpin(w,error,dt,c) {
    // Critically damped local error. Backward difference for variable dt.
    let k=c.bodyFrequency;
    let accel=diff(scale(error,k*k),scale(w,2.0*k+dt*k*k));
    let delta=cap(scale(accel,dt/((1.0+k*dt)*(1.0+k*dt))),c.angularAccel*dt);
    let desired=cap(plus(w,delta),c.maxTurnRate);
    plus(w,cap(diff(desired,w),c.angularAccel*dt))
}
fn rootControl(ped,pos,v,h,air,rag) {
    this.spinCmd=();this.omega=();this.tilt=();
    if !this.rootBasis {return;}
    // Offset differences recover the entity frame, not a pelvis or spine bone.
    let f=diff(native_vec3("0x4F1ED7B7E7660CD7",[ped,vec3(0.0,1.0,0.0)]),pos);
    let u=diff(native_vec3("0x4F1ED7B7E7660CD7",[ped,vec3(0.0,0.0,1.0)]),pos);
    if !finite(f) || !finite(u) || abs(mag(f)-1.0)>0.04 || abs(mag(u)-1.0)>0.04 || abs(dot(f,u))>0.035 {
        this.axisF=();this.axisU=();return;
    }
    u=unit(u);f=unit(plane(f,u));
    this.omega=measuredSpin(this.axisF,this.axisU,f,u,h);
    this.axisF=f;this.axisU=u;
    let z=vec3(0.0,0.0,1.0);
    let travel=horizontal(v);
    let dt=limit(h,0.001,0.06);
    if this.travelFacing==() {
        this.travelFacing=if mag(travel)>2.0 {unit(travel)} else if mag(horizontal(f))>0.1 {unit(horizontal(f))} else {vec3(0.0,1.0,0.0)};
        this.goalUp=z;
    }
    let heading=this.travelFacing;
    let turn=zero();
    if mag(travel)>2.0 {
        let dest=unit(travel);
        turn=plane(dest,heading);
        let yaw=acos(limit(dot(dest,heading),-1.0,1.0))*blendGain(dt,0.16);
        if cross(heading,dest).z<0.0 {yaw= -yaw;}
        heading=plus(scale(heading,cos(yaw)),scale(cross(z,heading),sin(yaw)));
        this.travelFacing=unit(heading);
    }
    let lean=limit(mag(travel)*0.009,0.0,if this.live.linked {0.22} else {0.36});
    let target=unit(plus(z,plus(scale(heading,lean),scale(turn,0.22))));
    if this.stances {target=this.stanceUp(pos,v,heading,turn,dt);}
    this.goalUp=unit(plus(this.goalUp,scale(diff(target,this.goalUp),blendGain(dt,0.14))));
    let error=tiltAxis(u,this.goalUp,f);this.tilt=mag(error);
    if this.experimental || !air || !this.cfg.bodyStabilization || !this.spinWrite || this.omega==() {return;}
    // Only act on an airborne physical body or clear runaway spin.
    // A discontinuity at a task/actor transition is not a spin sample.
    if mag(this.omega)>24.0 || (!rag && mag(this.omega)<2.5) {return;}
    if this.stances {
        if this.special28 || this.contact28 {return;}
        error=this.stanceError(u,f,this.goalUp,heading);
    } else {
        let yaw=dot(cross(f,heading),u);
        error=plus(error,scale(u,0.45*yaw));
    }
    if mag(error)<0.035 && mag(this.omega)<0.12 {return;}
    this.spinCmd=dampSpin(this.omega,error,h,this.cfg);
    if this.stances {
        // Keep the rate request close to measured spin, never amplify an
        // already fast roll, and yield near an impact.
        let change=cap(diff(this.spinCmd,this.omega),this.cfg.angularAccel*dt);
        this.spinCmd=cap(plus(this.omega,change),limit(mag(this.omega),this.cfg.maxTurnRate,24.0));
        this.stanceCorrection=mag(diff(this.spinCmd,this.omega));
    }
    if finite(this.spinCmd) {native("0x6C024422F1CAC1EA",[ped,this.spinCmd]);}
}
fn fallArms(ped,now,v) {
    if !this.cfg.airbornePosing || !this.cfg.controlledSwingPose || !this.ik {return;}
    if this.poseAt!=() && now-this.poseAt<0.024 {return;}
    if this.lead==0 {this.lead=4;this.handBone=7966;}
    let dt=if this.poseAt==() {0.025} else {limit(now-this.poseAt,0.001,0.065)};
    let sign=if this.lead==3 {-1.0} else {1.0};
    let spread=0.47+limit(-v.z/140.0,0.0,0.16);
    let lift=0.29+limit(v.z*0.004,-0.07,0.11);
    let other=if this.lead==3 {4} else {3};
    let right=vec3(sign*spread,0.17,lift);let left=vec3(-sign*spread,0.17,lift);
    if this.experimental {
        right=balance28(this.controlPose,sign);left=balance28(this.controlPose,-sign);
    }
    if this.stances {
        let dive=limit(-v.z/40.0,0.0,1.0);
        let wind=limit(mag(horizontal(v))/38.0,0.0,1.0);
        let rise=this.stance=="rise";
        let span=if rise {0.67} else {0.49+0.11*dive};
        let y=if rise {-0.11} else {-0.18*wind};
        let z=if rise {0.51} else {0.27+0.15*dive};
        right=vec3(sign*span,y,z);left=vec3(-sign*span,y,z);
    }
    this.poseLead=poseBlend(this.poseLead,right,dt,0.15,2.8);
    this.poseFree=poseBlend(this.poseFree,left,dt,0.15,2.8);
    this.ikAt=now;
    this.poseAt=now;this.poseMode="fall";
    native("0x903113263CD8863E",[ped,this.lead,ped,-1,this.poseLead,0,90,140]);
    native("0x903113263CD8863E",[ped,other,ped,-1,this.poseFree,0,90,140]);
}
// Vector tuples have a stable representation across engine builds.
// Null fields are unavailable observations, not zero measurements.
fn traceVector(v) {
    if v==() {return ();}
    [v.x,v.y,v.z]
}
fn flushAir() {
    if this.airRows.len()>0 {log("HL29 "+this.airRows);this.airRows=[];}
}
fn bodyFrame(now) {
    if !this.bodyValid {return;}
    let t=seconds();let ped=this.bodyPed;let pos=this.bodyPoint;
    let h=this.bodyDt;
    let v=();
    if this.bodyPos!=() && h>0.001 && h<=0.12 && now-this.bodyStamp<0.20 {
        v=scale(diff(pos,this.bodyPos),1.0/h);
        if !finite(v) || mag(v)>240.0 {v=();}
    }
    let motion=if v!=() {v} else {this.incoming};
    let air=this.actualAir || this.actualFall;let rag=this.actualRag;
    let linked=this.live.linked;
    let previous=this.bodyPhase;
    if this.releasedNow && mag(this.releaseV)>15.0 {this.releaseUntil=now+0.26;}
    this.controlPose=this.phase28(now,linked,this.live.motor,motion);
    if this.stances {
        this.stanceCorrection=();
        if !linked {this.stance=this.chooseStance(motion,air);}
    }
    let trial=this.experimental && this.bypass=="" && !this.special28;
    if air {this.flightUntil=now+0.12;}
    if air || now<this.flightUntil {
        this.bodyPhase=if linked {if this.live.motor {"pull"} else {"swing"}} else if motion.z>1.0 {"ascent"} else {"fall"};
        if v==() {this.axisF=();this.axisU=();}
        if !this.riding {this.rootControl(ped,pos,motion,h,air,rag);}
        if this.fpId==0 && !this.riding && !linked && !(this.stances && this.special28) && (air || (trial && this.controlPose=="landing")) && (!this.experimental || trial) {
            this.fallArms(ped,now,motion);
        }
    } else if previous!="ground" {
        this.resetFlight();
    }
    this.bodyPos=pos;this.bodyStamp=now;
    if !this.cfg.bodyTelemetry {this.recordControl(now);return;}
    let bits=(if this.buttonRT {1} else {0})+(if this.buttonA {2} else {0})+(if this.buttonLT {4} else {0});
    let edge=bits!=this.inputBits || previous!=this.bodyPhase || this.wasLinked!=linked;
    edge=edge || this.lastRag!=rag || this.lastAir!=this.actualAir || this.lastFall!=this.actualFall;
    this.lastRag=rag;this.lastAir=this.actualAir;this.lastFall=this.actualFall;
    this.inputBits=bits;this.wasLinked=linked;
    let braced=this.brace==true || this.guardPed28!=();
    edge=edge || this.stance!=this.lastStance;this.lastStance=this.stance;
    edge=edge || this.modeEdge || this.controlPose!=this.lastPhase28 || this.lastBrace28!=braced;
    this.modeEdge=false;this.lastPhase28=this.controlPose;this.lastBrace28=braced;
    if edge || (now>=this.airNext && (linked || air || rag)) {
        let cmd=if linked && !this.stride {this.driveV} else if this.releasedNow {this.releaseV} else {()};
        let cost=this.armUs+((seconds()-t)*1000000.0).round().to_int();
        let observed=if rag {"ragdoll"} else if this.upState {"getting up"} else if this.chute28 {"parachute fall"}
            else if this.actualFall {"falling"} else if this.actualAir {"air"} else {"ground flags"};
        let selected=if this.stances {"P29"} else if this.experimental {"P28"} else {"P27"};
        let ikAge=if this.ikAt>=0.0 {now-this.ikAt} else {()};
        this.airRows.push([now,bits,this.rawLT,this.pressure,this.actualAir,this.actualFall,rag,this.bodyPhase,
            linked,traceVector(this.axisF),traceVector(this.axisU),traceVector(this.omega),traceVector(this.spinCmd),this.tilt,this.alignment,traceVector(v),traceVector(cmd),h,cost,
            this.motorJ,this.residualJ,this.reconcileJ,this.controlJ,this.frameMs,braced,this.lossJ,this.setupJ,this.live.length,this.live.reelSpeed,this.live.tension,this.pin!=(),this.poseMode,this.cfg.bodyStabilization && !this.experimental,this.cfg.airbornePosing && this.cfg.controlledSwingPose,this.cfg.winchTuning,
            selected,this.controlPose,observed,this.priorDrive,this.priorMode,traceVector(this.priorCmd),
            traceVector(this.travelDelta),this.trackingError,this.contact28,this.bypass,ikAge,
            if this.stances {this.stance} else {()},traceVector(this.goalUp),this.wristError,this.stanceCorrection]);
        this.motorJ=0.0;this.residualJ=0.0;this.reconcileJ=0.0;this.controlJ=0.0;this.lossJ=0.0;this.setupJ=0.0;
        this.airNext=now+0.12;
    }
    this.recordControl(now);
    if this.airRows.len()>=8 || now>=this.airFlush {this.flushAir();this.airFlush=now+1.4;}
}

// ---- ambience.rhai ----
// P34.1. The launcher owns audio. Send only transitions and a slow heartbeat.
fn musicState(state,now) {
    if state!=this.musicLast || now>=this.musicBeat {
        this.musicLast=state;this.musicBeat=now+4.0;
        log("HLmusic "+state);
    }
}
fn musicTick(now) {
    if now<this.musicNext {return;}
    this.musicNext=now+0.16;
    let ped=player();
    // A valid ped can exist during the intro. Gate only the first track.
    if !this.musicStarted {
        if !ped.valid || !this.outside ||
           (this.musicLoadingCheck && native_bool("0x6F9A64F38E2B40A7",[])) ||
           !native_bool("0x0430B50DC8065BD9",[]) ||
           !native_bool("0xAD4630A3414E9FF6",[ped]) ||
           (this.fpId==0 && !native_bool("0xB7CB1BED799F158E",[])) {
            this.musicReadyAt=0.0;return;
        }
        if this.musicReadyAt==0.0 {this.musicReadyAt=now+2.5;}
        if now<this.musicReadyAt {return;}
        this.musicStarted=true;
    }
    if !ped.valid {
        if this.musicLast!="" {this.musicState(this.musicLast,now);}
        return;
    }
    let wanted=native_int("0xF6740262543ACD06",[ped]);
    let police=wanted>0 || native_bool("0x9C3A7C8B37E7C516",[ped,false]);
    if police {this.musicCalm=now+8.0;}
    this.musicState(if now<this.musicCalm {"police"} else {"calm"},now);
}

// ---- perf.rhai ----
// Times cover synchronous script work only, in microseconds.
// Counts: steer edges, zeros while active, stick channel changes, LT gaps,
// digital LT starts, LT source edges, pose edges, tumble frames, linked frames, linked reversals below 50 ms.
fn initStats() {
    this.profileId=();this.sample=false;this.rows=[];this.countdown=0;
    this.flushAt=seconds()+4.0;this.lastLogUs=0;this.detailUntil=seconds()+60.0;
}
fn flushStats() {
    if this.rows.len()==0 {return;}
    let report="HLPerf1 "+this.lastLogUs+" "+(this.lostTime*1000000.0).round().to_int()+" "+this.counts+" "+this.rows;
    let t=seconds();log(report);this.lastLogUs=((seconds()-t)*1000000.0).round().to_int();
    this.rows=[];this.lostTime=0.0;this.counts=[0,0,0,0,0,0,0,0,0,0];
}
fn tick() {
    let startTime=seconds();
    if this.cfg.diagnosticMode && startTime>=this.detailUntil {this.cfg.diagnosticMode=false;}
    this.sample=this.cfg.performanceLogging && this.countdown<=0;
    if this.sample {
        this.cost=[0,0,0,0,0,0,0,0,0,0,0];
        this.countdown=if this.cfg.diagnosticMode {2} else {7};
    }
    this.countdown-=1;
    this.bodyValid=false;this.alignment=();this.wristError=();this.armUs=0;this.releasedNow=false;
    this.sunFrame=false;
    this.travelTick(startTime);
    if this.vmOK && this.fpId!=0 {
        try {this.handFrame(startTime);} catch (err) {this.vmOK=false;log("P34 presentation fallback "+err);}
    }
    if this.rideMode {
        if !this.enabled || this.actor==() {this.retireRide("inactive");}
        else if this.rideAnim {
            try {this.rideClips(startTime);} catch (err) {this.stopRideClip();this.rideAnim=false;this.rideAnimError="clip error "+err;log("P32 "+this.rideAnimError);}
        }
    }
    if this.rideHud {this.rideDisplay(startTime);}
    if this.enabled && this.bodyValid {this.bodyFrame(startTime);}
    // Sample the free hand after this frame's web grip has been selected.
    if this.previewOpen || key_pressed("F11") {this.previewTick(startTime);}
    if this.sunFrame {this.solarTick(this.actor,this.sunRoot);}
    else if this.cast!="IDLE" || this.suns.len()>0 || this.bursts.len()>0 {this.clearSolar();}
    if this.musicOK {
        try {this.musicTick(startTime);} catch (err) {this.musicNext=startTime+4.0;log("Music signal retry "+err);}
    }
    if this.sample {
        let total=((seconds()-startTime)*1000000.0).round().to_int();
        this.cost[0]=if !this.enabled {0} else if !this.live.linked {1} else if this.live.motor {3} else {4};
        this.cost[1]=(if this.cfg.customCamera {0} else {1})+(if this.cfg.controlledSwingPose {0} else {2})+
            (if this.cfg.cameraSmoothing {0} else {4})+(if this.cfg.inputSmoothing {0} else {8})+(if this.cfg.diagnosticMode {16} else {0});
        this.cost[2]=total;this.rows.push(this.cost);
        if startTime>=this.flushAt || this.rows.len()>=32 {
            this.flushStats();this.flushAt=startTime+4.0;
        }
    }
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
// Host adapter for the Swing profile. One velocity output owns movement.
// Read measured travel to reconcile engine impacts and free flight.
fn wipeQueries() {
    this.options=[];this.fan=[];this.ranked=[];this.fanAt= -10.0;this.look=zero();
    this.near=[];this.probes=[];this.forecast=[];this.forecastAt= -1.0;
}
fn clearPose() {
    this.poseUntil= -1.0;this.wristAt= -1.0;this.poseSampleAt=0.0;this.poseAt=();this.poseLead=();this.poseFree=();this.poseMode="";
    this.lead=0;this.armForward=();this.palmLocal=();this.poseLoad=();
}
fn pullObservation(pos,obs,air) {
    if this.attempt==() {return;}
    let d=this.attempt;
    d.obs=obs;d.radial=dot(obs,unit(diff(d.hit,pos)));
    if d.radial>d.fast {d.fast=d.radial;}
    if pos.z-d.p.z>d.rise {d.rise=pos.z-d.p.z;}
    if air && !d.wasAir {
        d.transitions+=1;
        if d.before==() {d.before=this.demand;d.awaiting=true;}
    }
    d.wasAir=air;this.attempt=d;
}
fn finishPull(pos,reason) {
    if this.attempt==() {return;}
    let d=this.attempt;
    let row="HL45 pull / "+reason+" start "+d.initial+" final "+this.paid+" min "+this.paid;
    row+=" retracted "+(d.initial-this.paid)+" peakTarget "+d.peak+" peakIn "+d.fast;
    row+=" takeoffBefore "+d.before+" after "+d.after+" airborneTransitions "+d.transitions;
    row+=" horizontal "+mag(horizontal(diff(pos,d.p)))+" rise "+d.rise+" outgoing "+d.obs;
    row+=" shortfalls "+d.blocked+" stalls "+d.stalls+" groundTicks "+d.assisted;
    log(row+" resets 1 reason "+reason);
    this.attempt=();this.demand=0.0;
}
fn start() {
    this.musicNext=0.0;this.musicLast="";this.musicBeat=0.0;this.musicCalm=0.0;
    this.musicOK=true;this.musicStarted=false;this.musicReadyAt=0.0;
    this.musicLoadingCheck=native_exists("0x6F9A64F38E2B40A7");
    for id in ["0xF6740262543ACD06","0x9C3A7C8B37E7C516"] {
        if !native_exists(id) {this.musicOK=false;log("Music unsupported "+id);}
    }
    this.initRide();this.initPreview();
    this.startGuard();
    this.attempt=();
    this.initFire();this.shotLog= -1.0;this.initOrbit();this.prepareStreet();this.owner=();this.enabled=false;this.ready=false;
    this.cfg=swingSettings();this.initStats();this.initBody();this.initControl();this.motorJ=0.0;this.residualJ=0.0;this.reconcileJ=0.0;this.controlJ=0.0;this.lossJ=0.0;this.setupJ=0.0;
    this.sinceEdge=1.0;this.rawStick=zero();this.moveSource=0;this.ltSource=0;this.quiet=0.0;this.ltGap=0.0;
    this.activeStick=false;this.counts=[0,0,0,0,0,0,0,0,0,0];this.lostTime=0.0;
    this.canRun=native_exists("0xE890D75D3AD79003");this.canSprint=native_exists("0xD3F03E97A81BA832");
    this.canFall=native_exists("0x0E3B205C046D5EFD");this.canSpeed=native_exists("0x5ACC207E04945AEF");
    this.canWake=native_exists("0x0F1DF8CF8EFCEE52");this.canSleep=native_exists("0x4D5F4AE35AED4C0E");
    this.hud=this.cfg.showHud;
    this.gameClock=native_exists("0x030EFF3E882056A7") && native_exists("0x582C0998B0981713");
    this.tickNo= -1;this.stamp=0;this.prevStick=zero();this.missed=0.0;this.interval=0.0;
    this.last=seconds();this.nextToggle= -1.0;this.rbAt= -1.0;this.leftAt= -1.0;this.wasRB=false;this.wasLeft=false;this.toggleUntil= -1.0;this.keyToggle=false;this.chordSince= -1.0;this.chordDone=false;
    this.dir=();this.lastDive=false;
    this.actor=();this.lastPos=();this.incoming=zero();this.freeAge=10.0;
    this.footJob=0;this.foot=();this.stride=false;this.rt=false;this.error=0.0;this.trace= -1.0;
    this.clearPose();this.wipeQueries();
    if !checkSettings(this.cfg) {notify("Highline settings invalid");return;}
    this.live=bodyState(zero(),zero(),this.cfg);
    this.lookY=joaat("INPUT_LOOK_UD");this.throttleKey=joaat("INPUT_AIM");this.boostTime=0.0;this.pressure=0.0;this.ltGap=0.0;this.ltSource=0;this.activeStick=false;this.quiet=0.0;
    this.moveX=joaat("INPUT_MOVE_LR");this.moveY=joaat("INPUT_MOVE_UD");
    this.nativePress=native_exists("0x6A8DA5B50C5DE432");
    this.attack=joaat("INPUT_ATTACK");this.altAttack=joaat("INPUT_ATTACK2");
    this.jump=joaat("INPUT_JUMP");this.sprint=joaat("INPUT_SPRINT");
    this.unboundMove=native_exists("0x13ADF63AA47B2F63");
    this.analog=native_exists("0xACD84A9C13C36472");
    this.project=native_exists("0x3374F13934AF2850");
    this.bones=native_exists("0xBF1794B1E83F8039");
    this.ik=native_exists("0x903113263CD8863E");
    this.poseLocal=native_exists("0xD3651963B68394E5");
    this.poseHeld=false;this.poseNext= -1.0;
    this.yaw=native_exists("0x91D0AAF83DCF226A");
    // All hashes are checked against the local SDK when bundling.
    for id in ["GET_ENTITY_COORDS","0x91692E90E3664484","0x5EF7C058F31248D7","0xEB31C3C7A18DFDD6",
        "0xC22B06F181160A27","0x7075537FD7A862E4","0xAEF704E212175383",
        "0xD1F0E9882BD42914","0xF863094301664992","0x7A22D9359FD97A42","0x13D4BE90ACAD1FDA",
        "0x18AFB44582A4E077","0xA7E3A4AAB81B1688","0x0430B50DC8065BD9","0xB68DFF497791C813"] {
        if !native_exists(id) {log("Missing required binding "+id);notify("Highline unavailable. See RhaiHook.log");return;}
    }
    for k in ["PAD_LT","PAD_RB","PAD_LEFT","PAD_RIGHT","F1","F2","F3","F4","F5","F8","MOUSELEFT","PAD_RT","PAD_A","PAD_LB","PAD_DOWN","SPACE","SHIFT","F6","F7"] {key_down(k);}
    this.aimShown=false;this.webInput=false;this.commandId="";this.commandAt= -1.0;
    this.ready=true;
    log("HL29 fields seconds buttonsRT1A2LT4 rawLT appliedLT air falling rag phase linked rootForward rootUp omegaEstimated omegaRequest rootTiltRad wristDot measuredV requestedV dt poseUs winchJ residualJ reconcileJ controlsJ frameMs brace catchJ setupJ length reel tension vehicle ikMode stabilize pose tuning selectedMode controlPose observedTask priorOwner priorMode priorCmd displacement trackingError contact fallback ikAge stance targetUp wristErrorM angularCorrection");
    // A persisted launcher command is not a fresh toggle.
    let initial=load_data();
    if initial.contains("switchId") {this.commandId=initial.switchId;}
    this.readSwitch();
    notify("P34.8 | Highline OFF | RB + D-pad Left to enter first person");
    log("Highline 4.4-L5-P34.8 Locking Winch ready / continuous / Hz "+this.cfg.hz+" / reel limit "+this.cfg.boostSpeed);
}
// Native gravity takes over after RT up. Ease only excessive upward speed.
fn trimRise(v,c) {
    let extra=v.z-c.releaseRiseKnee;
    if extra<=0.0 {return v;}
    vec3(v.x,v.y,c.releaseRiseKnee+extra/(1.0+extra/c.releaseRiseRange))
}
fn restore(release) {
    if this.riding && !release {this.dismount("reset");this.stride=true;}
    if !release && this.rideMode && (!this.enabled || this.actor!=player() || in_vehicle()) {this.dropRide("reset");}
    if !release {this.resetControl();}
    this.pin=();this.pinVelocity=zero();
    this.fireAt= -1.0;this.gun=0;
    this.boostTime=0.0;this.pressure=0.0;this.ltGap=0.0;this.ltSource=0;this.activeStick=false;this.quiet=0.0;
    if this.owner==() {if !release {this.resetFlight();}return;}
    this.finishPull(this.seatedAt,"stop");
    let who=this.owner;
    let b=this.live;
    let v=b.unhook();
    b.g=vec3(0.0,0.0,-this.cfg.gravity);b.a=b.g;
    if this.riding {this.rideRelease=seconds()+0.32;this.ridePos=b.p;}
    // Restore per-actor gravity on RT up, shutdown, script reload, and
    // invalid gameplay transitions. No global physics changes.
    if !this.riding && !this.stride && native_bool("0xD1F0E9882BD42914",[who]) {
        native("0x5EF7C058F31248D7",[who,true]);
        // Reassert the measured exit velocity after returning gravity ownership.
        if release && this.exitReady && finite(v) {native("0x91692E90E3664484",[who,v]);}
        if this.brace {native("0xA95AB1D54ED7C88F",[who,true]);}
    }
    this.stride=false;this.owner=();this.live=b;
    this.freeAge=if release {0.0} else {10.0};this.releaseV=v;
    this.incoming=v;this.error=0.0;this.wipeQueries();
    this.wristAt= -1.0;this.palmLocal=();this.brace=false;
    if !release || this.bodyPhase=="ground" {this.resetFlight();}
    log("Detach / handoff "+release+" / velocity "+v);
}
fn stop() {this.endOrbit();this.retireRide("shutdown");this.closePreview();this.clearSolar();this.rounds=[];this.flushAir();this.flushStats();this.restore(true);this.resetControl();this.clearWall();this.releaseGuard();hide();}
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
            this.foot=#{p:r[1],normal:unit(r[2]),origin:this.footOrigin,at:this.footSince};
        }
    }
    // Do not re-cast against the same stationary footprint every frame.
    if this.stride && this.foot!=() && now-this.foot.at<0.09 && mag(diff(pos,this.foot.origin))<0.01 {return;}
    this.footOrigin=pos;this.footSince=now;
    this.footJob=worldRay(ped,pos,diff(pos,vec3(0.0,0.0,1.28)));
}
fn latch(ped,pos,hit,now) {
    let b=bodyState(pos,this.incoming,this.cfg);
    let attachPoint=hit.p;
    let speed=zero();
    if hit.pin!=() {
        let current=this.pinPosition(hit.pin);
        if current==() || mag(diff(current,hit.p))>8.0 || mag(diff(current,pos))<this.cfg.minLength {return;}
        let elapsed=now-hit.pinTime;
        if elapsed>0.001 {speed=cap(scale(diff(current,hit.p),1.0/elapsed),110.0);}
        attachPoint=current;b.v=diff(b.v,speed);
    }
    b.g=vec3(0.0,0.0,-this.cfg.swingGravity);
    if !b.bindLine(attachPoint) {return;}
    this.pin=hit.pin;this.pinVelocity=speed;
    this.towStart= -1.0;this.towTrace= -1.0;this.towActive=false;
    if this.pin!=() {
        b.v=plus(b.v,speed);b.sampleMotion();
        log("Vehicle web attached model "+this.pin.model+" offset "+this.pin.offset);
    }
    this.live=b;this.hook=b.anchor;this.face=hit.n;
    this.struck=now;this.trace=now;this.error=0.0;
    this.seed=sin(0.41*b.anchor.x+0.17*b.anchor.y+0.15*b.anchor.z)*3.14;
    if this.bodyPhase=="ground" {this.clearPose();}
    this.wipeQueries();
    this.liftLeft=0.0;this.launchPending=false;this.launchUntil= -1.0;this.lastLaunch= -10.0;this.seatedAt=pos;this.paid=b.length;this.plan=b.length;this.driveV=b.v;
    this.supported=false;this.demand=0.0;this.groundedDrive=false;this.stall=0.0;this.expected=pos;
    this.sinceEdge=1.0;this.steerInput=zero();this.phase=0.0;
    this.owner=ped;this.brace=false;this.exitReady=false;this.achieved=0.0;
    // An inward run or a supported standing start can leave the line unloaded.
    // Keep the game's gait, gravity and controls until the line engages.
    let resting=mag(this.incoming)<0.36;
    this.stride=!this.riding && this.pin==() && this.floorBelow(pos,now) && !native_bool("0xB68DFF497791C813",[ped])
        && !native_bool("0xA7E3A4AAB81B1688",[ped])
        && (resting || (radialSpeed(b)< -0.05 && ((this.canRun && native_bool("0xE890D75D3AD79003",[ped]))
          || (this.canSprint && native_bool("0xD3F03E97A81BA832",[ped])))));
    if this.experimental && (this.buttonA || this.actualAir || this.actualFall || this.actualRag) {this.hold28(ped);}
    this.strideFirst=true;
    if !this.stride {this.takePhysics(ped);}
    log("Attach / anchor "+b.anchor+" / length "+b.length+" / incoming "+this.incoming+" / v "+b.v);
}
fn takePhysics(ped) {
    if this.rideMode && this.rideTake(ped) {return;}
    if this.experimental && (this.buttonA || this.actualAir || this.actualFall || this.actualRag) {this.hold28(ped);}
    native("0x5EF7C058F31248D7",[ped,false]);
    // Keep normal ground departure available. The controller needs the
    // falling state to hand movement to physics during takeoff.
    this.brace=!this.stances && !this.experimental && this.canBrace && native_bool("0xB68DFF497791C813",[ped]) && !native_bool("0xA7E3A4AAB81B1688",[ped]);
    if this.brace {native("0xA95AB1D54ED7C88F",[ped,false]);}
}
fn observeFree(ped,pos,dt) {
    if this.lastPos==() {this.lastPos=pos;return;}
    if this.interval>0.0 && abs(this.interval-dt)>0.0011 {dt=this.interval;}
    let measured=scale(diff(pos,this.lastPos),1.0/dt);
    this.incoming=measured;
    // Centered free-flight chord to endpoint velocity. Ignore flat or
    // disturbed samples instead of adding gravity a second time on chains.
    if this.freeAge>=0.22 && native_bool("0xB68DFF497791C813",[ped]) && measured.z< -0.5 {
        this.incoming=plus(measured,scale(this.live.g,0.5*dt));
    }
    if this.canFall && this.canSpeed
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
// Commit only actual winch travel. The next solver prediction is provisional.
fn settleCable(b,pos,period,now) {
    let d=mag(diff(pos,b.anchor));
    this.presentation=scale(diff(pos,this.seatedAt),1.0/period);
    let relative=if this.pin==() {this.presentation} else {diff(this.presentation,this.pinVelocity)};
    this.achieved=-dot(relative,unit(diff(pos,b.anchor)));
    let expected=if b.count>0 {plus(this.seatedAt,scale(this.driveV,period))} else {this.expected};
    let gap=mag(diff(pos,expected));
    this.error=gap;
    if b.motor {
        this.paid=limit(d,this.plan,this.paid);
        if d>this.plan+0.002 && this.plan<this.paid {
            this.stall+=period;
            if this.attempt!=() {this.attempt.blocked+=1;}
        } else {this.stall=0.0;}
    }
    let rejected=gap>0.003+period*0.3 || this.stall>0.04;
    // A fully rejected displacement cannot supply initial velocity
    // to the next step. Friction, gait changes and air flags never
    // reset the commanded rate. Limit drive work only on a hard stop.
    if b.motor && now>=this.launchUntil && this.plan<this.paid && mag(this.presentation)<0.001 && gap>0.00001 {
        b.reelSpeed=0.0;rejected=true;
    }
    if this.attempt!=() && this.stall>=0.04 && this.stall-period<0.04 {this.attempt.stalls+=1;}
    if rejected && period>0.0 && b.count>0 {
        let observed=this.presentation;
        if finite(observed) {
            // Measure error against the previous chord, not the next frame.
            // Preserve the solver's endpoint through small timing and pose noise.
            let residual=diff(observed,this.driveV);
            let withinTolerance=this.pin==() && !this.supported && mag(observed)>1.0 &&
                mag(residual)<limit(0.06*mag(this.driveV),0.65,2.5) && dot(observed,this.driveV)>0.0;
            if !withinTolerance {b.v=observed;}
        }
        // No accumulated error or delayed payout. Reconcile the body,
        // never derive commanded speed from the observed radial velocity.
    }
    b.length=this.paid;b.p=pos;b.clock=0.0;b.sampleMotion();
    this.seatedAt=pos;
    b
}
fn taskState(ped) {
    for pair in [["0xA7E3A4AAB81B1688","ragdoll"],["0xFF5F4068312543A6","jump"],
        ["0x0E3B205C046D5EFD","fall"],["0xB68DFF497791C813","air"],
        ["0xD3F03E97A81BA832","sprint"],["0xE890D75D3AD79003","run"],
        ["0xD464F8E521B3E7B4","walk"],["0x1070FE7F53D6DAC1","still"],
        ["0x4C80A64DFE011982","onFoot"]] {
        if native_exists(pair[0]) && native_bool(pair[0],[ped]) {return pair[1];}
    }
    "unknown"
}
fn engineSpeed(ped) {
    if this.canSpeed {return native_float("0x5ACC207E04945AEF",[ped]);}
    ()
}
// Only classify an existing contact after sustained failure to move.
// No predictive sweeps. Ground contact alone is not evidence of a wall.
fn confirmedWall(ped,pos,u,now) {
    if this.stall<0.18 || !native_exists("0x38B06F0020E78AE1") ||
       !native_bool("0x38B06F0020E78AE1",[ped]) {this.attempt.probe=0;return false;}
    if this.attempt.probe!=0 {
        let r=readShape(this.attempt.probe);
        if r[0]==1 && now-this.attempt.probed<0.10 {return false;}
        this.attempt.probe=0;
        if r[0]==2 && now-this.attempt.probed<0.10 && dot(r[2],u)< -0.25 &&
           r[2].z<0.65 && mag(diff(r[1],pos))<=this.cfg.bodyRadius+0.06 {return true;}
    }
    this.attempt.probe=worldRay(ped,pos,plus(pos,scale(u,this.cfg.bodyRadius+0.06)));
    this.attempt.probed=now;false
}
// Leave headroom below the observed engine limit. The cable may go slack
// when the body coasts faster than the motor. Never clip free velocity.
fn smoothDrum(b,c,requested,dt) {
    // Reserve enough cable for angular momentum and drum braking.
    // Stop adding power before a short radius amplifies sideways speed.
    let radius=mag(diff(b.p,b.anchor));
    let angular=mag(plane(b.v,radiusDir(b)))*radius;
    let ceiling=c.swingBudget;
    let reserve=max(c.minLength,angular/ceiling);
    let room=max(0.0,b.length-reserve);
    let remaining=max(c.minLength,b.length-requested*dt);
    let predicted=angular/remaining;
    let budget=sqrt(max(0.0,ceiling*ceiling-predicted*predicted));
    let brake=85.0;
    let next=sqrt(2.0*brake*room+brake*brake*dt*dt)-brake*dt;
    limit(requested,0.0,limit(next,0.0,budget))
}
// Active winch brake. Use actual distance, even when the line is slack.
// Ease into the final meters and leave sideways and outward motion alone.
fn brakeApproach(c,h) {
    let room=max(0.0,mag(diff(this.p,this.anchor))-c.minLength);
    let step=c.approachBrake*h;
    let speed=min(c.approachGain*room,sqrt(2.0*c.approachBrake*room+step*step)-step);
    let n=radiusDir(this);
    let excess= -dot(this.v,n)-speed;
    if excess>0.0 {
        this.v=plus(this.v,scale(n,min(excess,2.0*step)));
        this.sampleMotion();
    }
    this.reelSpeed=min(this.reelSpeed,speed);
    this.motorTarget=min(this.motorTarget,speed);
    speed
}
fn drive(ped,pos,dt,now,stick,dive,want) {
    let c=this.cfg;
    let air=this.actualAir;
    if want && this.attempt==() {
        this.attempt=#{hit:this.live.anchor,p:pos,initial:this.paid,blocked:0,assisted:0,peak:0.0,
            obs:zero(),radial:0.0,fast:0.0,rise:0.0,stalls:0,next:now,activated:false,probe:0,
            wasAir:air,transitions:0,before:(),after:(),awaiting:false};
        if this.cfg.diagnosticMode {log("HL45 A+ "+pos+" length "+this.paid);}
    }
    if this.stride {
        let g=this.live;
        let period=if this.interval>0.0 && abs(this.interval-dt)>0.0011 {this.interval} else {dt};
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
            this.live=g;this.error=0.0;
            this.displayLine(ped,pos,now,g,stick,dive,false,[],g.v);
            return;
        }
        // This sample already includes every elapsed ground interval.
        // Do not integrate them again on transition to the pendulum.
        this.stride=false;this.interval=0.0;
        if !inside {g.solveLimits(this.live.p,[]);g.sampleMotion();}
        this.live=g;this.takePhysics(ped);
    }
    let period=if this.interval>0.0 && abs(this.interval-dt)>0.0011 {this.interval} else {dt};
    let b=this.live;
    if this.riding {
        this.presentation=b.v;this.seatedAt=b.p;this.paid=b.length;
        this.achieved= -radialSpeed(b);this.error=0.0;
    } else {b=this.settleCable(b,pos,period,now);}
    if c.bodyTelemetry {this.reconcileJ+=0.5*b.mass*(dot(b.v,b.v)-dot(this.live.v,this.live.v));}
    this.pullObservation(pos,this.presentation,air);
    // Solve in the moving contact frame; the host and release use world velocity.
    if this.pin!=() {b.v=diff(b.v,this.pinVelocity);b.sampleMotion();}
    let beforeSetup=dot(b.v,b.v);
    let edge=b.motor!=want;
    if edge {
        this.groundedDrive=false;this.stall=0.0;this.forecastAt= -1.0;
        this.launchPending=want && !air;this.pullAge=0.0;this.liftLeft=0.0;
        // Limit only powered reeling. Sample the remaining reach on each press.
        let reach=limit((mag(diff(b.anchor,pos))-c.minLength)/35.0,0.0,1.0);
        this.pullLimit=c.boostSpeed*(0.25+0.75*sqrt(reach));
        if this.pin!=() && want {
            // On a receding or approaching car A takes up slack, never pays out.
            b.length=limit(mag(diff(pos,b.anchor)),c.minLength,b.length);
        }
        b.setMotor(want,c);
        this.paid=b.length;
        if !want {
            this.launchUntil= -1.0;
            this.attempt.obs=b.v;
            this.finishPull(pos,"A-");
        }
        if this.cfg.diagnosticMode {log("Motor "+want+" / length "+b.length+" / v "+b.v);}
    }
    if want {
        // Change drum speed only. An already faster body can coast inward.
        let ramp=limit(this.pullAge/0.20,0.0,1.0);
        this.pullAge+=dt;
        let cruise=c.startReelSpeed+(c.baseReelSpeed-c.startReelSpeed)*ramp;
        let base=limit(cruise/c.boostSpeed,0.0,1.0);
        let boost=this.pressure*(0.70+0.30*this.boostTime/c.boostSeconds);
        c.reelAcceleration=c.poweredAcceleration+(c.boostAcceleration-c.poweredAcceleration)*this.pressure;
        let requested=this.pullLimit*(base+(1.0-base)*boost);
        if (air || this.actualRag || this.actualFall || mag(b.v)>30.0) && this.pin==() {
            requested=smoothDrum(b,c,requested,dt);
            if c.winchTuning {
                // Limit positive motor demand, never existing world speed.
                c.reelAcceleration=limit(c.reelAcceleration,0.0,c.winchAccel);
                let radialLoad=dot(b.tangent,b.tangent)/limit(b.length,c.minLength,1.0e6)+dot(b.g,radiusDir(b));
                let force=b.mass*limit(radialLoad+c.reelAcceleration,1.0,1.0e6);
                requested=limit(requested,0.0,c.winchPower/force);
            }
        }
        c.maximumReelSpeed=limit(b.reelSpeed-c.reelAcceleration*dt,requested,this.pullLimit);
    }
    let n=radiusDir(b);
    this.supported=!air && this.floorBelow(pos,now) &&
        !native_bool("0x0E3B205C046D5EFD",[ped]) && !native_bool("0xA7E3A4AAB81B1688",[ped]);
    this.groundedDrive=want && this.supported && n.z<0.0 && this.paid>c.minLength;
    let stopped=false;
    if want {
        // Contact can disengage the drum for a single sample. No latched
        // wall state, no use of historical takeoff flags for physics.
        stopped=!this.riding && this.confirmedWall(ped,pos,scale(n,-1.0),now);
        if this.groundedDrive && this.pin==() {
            // Maintain a bounded takeoff target while the ground controller
            // rejects the first command. No accumulated impulse or travel debt.
            let dist=mag(diff(b.anchor,pos));
            let first=this.launchPending && now-this.lastLaunch>0.35;
            if (first || now<this.launchUntil) && !stopped && b.anchor.z-pos.z>0.5 && dist>c.minLength+0.25 {
                if first {
                    this.launchPending=false;this.lastLaunch=now;this.launchUntil=now+0.60;this.liftLeft=2.0;
                    this.liftOrigin=pos;this.liftNormal=this.foot.normal;
                    this.liftRate=0.0;this.liftChecked=false;
                    if this.canWake {
                        native("0x0F1DF8CF8EFCEE52",[ped]);this.attempt.activated=true;
                    }
                }
                let up=this.liftNormal;
                let rise=dot(diff(pos,this.liftOrigin),up);
                if rise>=0.23 {this.launchUntil= -1.0;}
                else {
                    let room=dist-c.minLength;
                    let limitSpeed=limit(sqrt(2.0*c.reelAcceleration*room),0.0,this.pullLimit*c.launchSpeed/c.boostSpeed);
                    let inward=scale(n,-1.0);
                    let along=plane(inward,up);
                    let axis=if dot(inward,up)<0.97 && mag(along)>0.001 {
                        plus(scale(unit(along),sqrt(1.0-0.97*0.97)),scale(up,0.97))
                    } else {inward};
                    let speed=limit(c.launchSpeed*(0.25+0.75*sqrt(limit(room/90.0,0.0,1.0))),0.0,limitSpeed);
                    let closing=-radialSpeed(b);
                    if first {
                        this.liftRate=limit(closing+speed*dot(axis,inward),0.0,limitSpeed);
                        b.length=limit(dist,c.minLength,this.paid);this.paid=b.length;
                        if this.cfg.diagnosticMode {log("HL45 launch distance "+dist+" axis "+axis+" speed "+speed);}
                    }
                    // Limit forward drive until liftoff. Replace only the missing
                    // component in the upward tangent, preserving sideways motion.
                    c.maximumReelSpeed=limit(this.liftRate,0.0,c.maximumReelSpeed);
                    let rate=c.maximumReelSpeed;
                    let tangent=plane(up,n);
                    if mag(tangent)>0.001 {
                        let lift=unit(tangent);
                        let missing=dot(axis,lift)*speed-dot(b.v,lift);
                        if missing>0.0 {b.v=plus(b.v,scale(lift,missing));}
                    }
                    if rate>closing {b.v=plus(b.v,scale(inward,rate-closing));}
                    b.motorTarget=rate;b.reelSpeed=rate;b.sampleMotion();
                    if !this.liftChecked && now-this.lastLaunch>=0.10 {
                        this.liftChecked=true;if this.cfg.diagnosticMode {log("HL45 support after 100ms rise "+rise+" measured "+this.presentation);}
                    }
                }
            }
            this.attempt.assisted+=1;
            if !this.attempt.activated && this.stall>=0.08 && this.canSleep
               && !native_bool("0x4D5F4AE35AED4C0E",[ped]) && this.canWake {
                native("0x0F1DF8CF8EFCEE52",[ped]);this.attempt.activated=true;
            }
        }
    }
    if air || stopped {this.launchPending=false;this.launchUntil= -1.0;}
    if want && !this.supported && !stopped && this.pin==() && b.anchor.z>pos.z {
        let approach=b.brakeApproach(c,dt);
        c.maximumReelSpeed=min(c.maximumReelSpeed,approach);
    }
    let planes=if c.customCollisionPrevention {this.contactsAt(ped,pos,b.v,now)} else {[]};
    // Outside the constraint after a native impact, solve at the boundary.
    // Recover the gap by bounded radial velocity only. No position writes.
    let excess=limit(mag(diff(pos,b.anchor))-b.length,0.0,1.0e6);
    if excess>0.0 {b.p=plus(b.anchor,scale(n,b.length));}
    let origin=b.p;
    if stopped {
        b.motorTarget=limit(b.motorTarget+c.reelAcceleration*dt,0.0,c.maximumReelSpeed);
        b.motor=false;b.reelSpeed=0.0;
    }
    if air || native_bool("0xA7E3A4AAB81B1688",[ped]) || !this.supported {
        let gain=if c.inputSmoothing {blendGain(dt,c.steerTime)} else {1.0};
        this.steerInput=plus(this.steerInput,scale(diff(stick,this.steerInput),gain));
        if mag(this.steerInput)<0.0001 {this.steerInput=zero();}
        stick=this.steerInput;
    } else {this.steerInput=zero();stick=zero();}
    // A ground launch gets a fading upward force, never a height floor.
    // Integrate it through the rope solver so falling momentum survives.
    let gravity=b.g;
    if stopped || !want {this.liftLeft=0.0;}
    if this.liftLeft>0.0 {
        let k=limit((this.liftLeft-0.5*dt)/2.0,0.0,1.0);
        let gain=k*k*(3.0-2.0*k);
        let room=limit((b.anchor.z-pos.z)/4.0,0.0,1.0);
        b.g=plus(gravity,scale(this.liftNormal,7.5*gain*room));
        this.liftLeft=limit(this.liftLeft-dt,0.0,2.0);
    }
    // Carry the phase of the 120 Hz clock, not pending displacement.
    // Split at host observations so the outgoing velocity is current even
    // above 120 fps. Each fraction is consumed once. Bound work to 8 calls.
    let physicsAt=if this.sample {seconds()} else {0.0};
    let used=limit(dt,0.0,8.0*b.h-this.phase);
    this.lostTime+=dt-used;
    b.audit=c.bodyTelemetry;
    if b.audit {
        this.setupJ+=0.5*b.mass*(dot(b.v,b.v)-beforeSetup);
        b.windJ=0.0;b.catchJ=0.0;b.otherJ=0.0;b.driftJ=0.0;
    }
    let remain=used;
    for j in 0..8 {
        if remain<=1.0e-10 {break;}
        let h=limit(remain,0.0,b.h-this.phase);
        b.advance(c,stick,dive,planes,h);
        remain-=h;this.phase+=h;
        if this.phase>=b.h-1.0e-10 {this.phase=0.0;}
    }
    if b.audit {
        this.motorJ+=b.windJ;this.lossJ+=b.catchJ;this.residualJ+=b.driftJ;
        this.controlJ+=b.otherJ+b.mass*dot(diff(b.g,gravity),diff(b.p,origin));
        b.audit=false;
    }
    b.g=gravity;
    if this.sample {this.cost[3]+=((seconds()-physicsAt)*1000000.0).round().to_int();}
    if stopped {b.motor=true;}
    b.clock=0.0;
    let cmd=scale(diff(b.p,origin),1.0/used);
    if excess>0.0 {
        let room=limit(c.maximumReelSpeed+dot(cmd,n),0.0,c.maximumReelSpeed);
        cmd=diff(cmd,scale(n,limit(excess/(0.12+dt),0.0,room)));
    }
    if this.pin!=() {
        cmd=plus(cmd,this.pinVelocity);
        b.v=plus(b.v,this.pinVelocity);
        let assist=this.towDrive(ped,pos,b,cmd,want,stopped,now);
        cmd=plus(cmd,assist);b.v=plus(b.v,assist);b.sampleMotion();
    }
    if !finite(cmd) || !finite(b.v) {this.endOrbit();this.restore(false);this.enabled=false;return;}
    this.plan=b.length;this.expected=plus(pos,scale(cmd,dt));
    this.demand=b.motorTarget;
    if want {
        this.attempt.peak=this.demand;
        if this.attempt.awaiting {this.attempt.after=this.demand;this.attempt.awaiting=false;}
    }
    if this.riding {
        if this.pin!=() {b.p=plus(origin,scale(cmd,used));}
        this.driveV=cmd;this.exitReady=true;this.paid=b.length;
        if this.rideMove(ped,b,used,now) {
            this.displayLine(ped,pos,now,b,stick,dive,want,planes,cmd);
        }
        return;
    }
    // Preserve the predicted endpoint separately. Only observed motion
    // commits a shorter cable or supplies momentum to a release.
    b.length=this.paid;this.live=b;this.driveV=cmd;
    let writeAt=if this.sample {seconds()} else {0.0};
    for ctl in [this.moveX,this.moveY,this.jump,this.sprint] {
        native("0xF863094301664992",[0,ctl,true]);
    }
    this.checkWall(ped,pos,cmd,now);
    native("0x91692E90E3664484",[ped,cmd]);
    if this.sample {this.cost[4]+=((seconds()-writeAt)*1000000.0).round().to_int();}
    if this.cfg.diagnosticMode && want && now>=this.attempt.next {
        this.attempt.next=now+0.40;
        let row="HL45 target "+this.demand+" radialIn "+this.achieved+" req "+cmd+" obs "+this.presentation;
        row+=" stick "+stick+" channel "+this.moveSource+" LT "+this.pressure+" source "+this.ltSource;
        row+=" paid "+this.paid+" plan "+this.plan+" tension "+b.tension+" motorN "+b.motorForce;
        log(row+" support "+this.supported+" task "+this.taskState(ped)+" speedAfter "+this.engineSpeed(ped));
    }
    this.displayLine(ped,pos,now,b,stick,dive,want,planes,cmd);
}
fn displayLine(ped,pos,now,live,stick,dive,want,planes,cmd) {
    let poseBegin=seconds();
    let tumble=this.actualRag;
    let wrist=if this.fpId!=0 {()} else {this.sampleGrip(ped,pos,now,tumble)};
    if wrist!=() {this.alignment=dot(unit(wrist),unit(diff(this.hook,pos)));}
    let airborne=tumble || this.actualAir || this.actualFall;
    if airborne {this.poseUntil=now+0.11;}
    let trial=this.experimental && this.bypass=="" && !this.special28;
    if this.stances {this.stance=this.chooseStance(live.v,airborne);}
    if trial {this.controlPose=this.phase28(now,true,want,live.v);}
    let flight=(now<this.poseUntil || (trial && (want || now<this.controlUntil))) && !this.stride;
    this.counts[8]+=1;
    if tumble {this.counts[7]+=1;}
    let posed=false;
    if this.fpId==0 && !this.riding && this.cfg.airbornePosing && this.cfg.controlledSwingPose && flight && this.ik && !(this.stances && this.special28) && (!this.experimental || trial) {
        posed=this.airGrip(ped,pos,live,now,tumble);
        if !posed && this.poseAt!=() && now-this.poseAt<0.10 {posed=true;}
    }
    if !posed {this.poseAt=();this.poseMode="";}
    if this.cfg.diagnosticMode && posed && wrist!=() && now>=this.poseSampleAt {
        this.poseSampleAt=now+0.75;
        let desired=mag(this.poseLead);
        log("HL45 grip "+this.poseMode+" reach "+mag(wrist)+" targetReach "+desired+
            " alignment "+dot(unit(wrist),unit(diff(this.hook,pos))));
    }
    let palm=if this.fpId!=0 {
        if this.lead==0 {this.lead=4;this.handBone=7966;}
        this.eyePalm(1.0,0.52)
    } else if !this.riding && (posed || flight || (this.experimental && !trial)) {
        if wrist==() {()} else {plus(pos,wrist)}
    } else {this.aimGrip(ped,pos,wrist,now-this.struck,tumble)};
    this.armUs=((seconds()-poseBegin)*1000000.0).round().to_int();
    if this.sample {this.cost[8]+=this.armUs;}
    if this.project && palm!=() {
        // Draw at the measured hand even while the IK target is blending.
        let webAt=if this.sample {seconds()} else {0.0};
        if this.fpId!=0 {
            if !this.vmOK {this.eyeWeb(palm,live.anchor,now-this.struck,if live.taut {1.0} else {0.06},this.seed);}
        } else {silk(palm,live.anchor,now-this.struck,if live.taut {1.0} else {0.06},this.seed);}
        if this.sample {this.cost[7]+=((seconds()-webAt)*1000000.0).round().to_int();}
    }
    let hudAt=if this.sample {seconds()} else {0.0};
    if this.hud {this.showPhysics(live,pos,this.dir,stick,dive,want,now,planes);}
    let status=if want && (this.hud || this.cfg.diagnosticMode) {"PULL "+(live.reelSpeed*10.0).round()/10.0+" m/s  LT "+(this.pressure*100.0).round().to_int()+"%"} else if want {"PULL"} else if live.taut {"TAUT"} else {"SLACK"};
    if this.pin!=() {status=if want {"CAR GRAPPLE"} else if this.towActive {"TOW"} else {"CAR LINK"};}
    draw_text(status+"    |    A reel    LT boost    RB cannon    RT hold",0.327,0.89);
    if this.sample {this.cost[10]+=((seconds()-hudAt)*1000000.0).round().to_int();}
    if this.cfg.diagnosticMode && this.hud && now>=this.trace {
        log("Body / "+status+" / pos "+pos+" / velocity "+live.v+" / command "+cmd+" / length "+live.length+" / distance "+mag(diff(live.p,live.anchor))+" / tension "+live.tension+" / drift "+this.error);
        this.trace=now+0.65;
    }
}
// A new Highline session always starts on the normal F4 movement path.
// A manual mode or view choice lasts until the next deactivation.
fn defaultView() {
    if this.previewOpen {this.closePreview();}
    if this.rideMode {this.retireRide("Highline off");}
    this.rideHud=false;this.stances=false;this.experimental=false;
    this.firstPerson=true;this.fpRetry=0.0;
}
fn readSwitch() {
    let data=load_data();
    if data.contains("profileId") && data.profileId!=this.profileId {
        this.profileId=data.profileId;
        for name in ["bodyStabilization","airbornePosing","winchTuning","bodyTelemetry","customCamera","cameraSmoothing","controlledSwingPose","inputSmoothing","performanceLogging","diagnosticMode"] {
            if data.contains(name) && type_of(data[name])=="bool" {this.cfg[name]=data[name];}
        }
        if !this.cfg.customCamera && this.orbit!=0 {this.endOrbit();}
        if !this.cfg.airbornePosing {this.poseAt=();this.poseMode="";}
        if this.cfg.diagnosticMode {this.detailUntil=seconds()+60.0;}
    }
    if !data.contains("switchId") || data.switchId==this.commandId {return;}
    if data.mode!="on" && data.mode!="off" {return;}
    this.commandId=data.switchId;
    let on=data.mode=="on";
    if !on {this.endOrbit();this.defaultView();this.restore(true);this.resetControl();this.resetFlight();this.flushAir();}
    if this.enabled!=on {
        this.enabled=on;this.rt=false;this.lastPos=();this.actor=();this.wipeQueries();
    }
    let msg=if on {"Highline 4.4-L5-P34.8 ON"} else {"Highline OFF | Normal controls"};
    notify(msg);log(msg+" / launcher switch");
}
// The hook exposes a digital LT; the game action carries analog pressure.
fn readThrottle(want,dt) {
    let down=this.buttonLT;
    let p=0.0;
    let source=this.rawSource;
    if down && want {
        if source!=0 {p=this.rawLT;}
        if source==0 {
            this.counts[3]+=1;this.ltGap+=dt;
            p=this.pressure;source=this.ltSource;
            if p<=0.0 && this.ltGap>=0.04 {p=1.0;source=3;this.counts[4]+=1;}
        } else {this.ltGap=0.0;}
        p=limit(p,0.0,1.0);
    } else {this.ltGap=0.0;}
    if source!=this.ltSource {this.counts[5]+=1;this.ltSource=source;}
    if down {native("0xF863094301664992",[0,this.throttleKey,true]);}
    this.pressure=p;
    this.boostTime=if p>0.0 {limit(this.boostTime+dt,0.0,this.cfg.boostSeconds)} else {0.0};
}
fn travelTick(now) {
    this.tickGuard();
    if !this.ready {return;}
    if !this.outside {
        if this.owner!=() || key_down("PAD_RT") || key_down("SPACE") {this.outside=true;}
        else {this.outdoor(player());}
    }
    let elapsed=now-this.last;this.frameMs=elapsed*1000.0;this.last=now;
    if now>=this.commandAt {this.commandAt=now+0.75;this.readSwitch();}
    let rb=key_down("PAD_RB");let left=key_down("PAD_LEFT");
    // Don't pair a pre-pause button with a new press on resume.
    if elapsed>0.50 || elapsed<0.0 {
        this.rbAt= -1.0;this.leftAt= -1.0;this.nextToggle= -1.0;
        this.chordSince= -1.0;this.chordDone=false;
    }
    // A level-sensitive recovery works even when a press edge was missed.
    let forceOn=false;
    if rb && left {
        if this.chordSince<0.0 {this.chordSince=now;}
        if !this.chordDone && now-this.chordSince>=1.0 {
            this.chordDone=true;forceOn=true;
        }
    } else {this.chordSince= -1.0;this.chordDone=false;}
    let rbEdge=(rb && !this.wasRB) || key_pressed("PAD_RB");
    let leftEdge=(left && !this.wasLeft) || key_pressed("PAD_LEFT");
    if rbEdge {this.rbAt=now;if this.cfg.diagnosticMode {log("HL44 RB down");}}
    if leftEdge {this.leftAt=now;if this.cfg.diagnosticMode {log("HL44 Left down");}}
    let combo=(leftEdge && (rb || now-this.rbAt<=0.22)) ||
              (rbEdge && (left || now-this.leftAt<=0.22));
    this.wasRB=rb;this.wasLeft=left;
    let f6=key_down("F6");
    let toggle=combo || (f6 && !this.keyToggle) || key_pressed("F6");
    this.keyToggle=f6;
    if now<this.toggleUntil {draw_text(if this.enabled {"HIGHLINE ON"} else {"HIGHLINE OFF"},0.43,0.78);}
    if forceOn {
        this.toggleUntil=now+2.0;this.nextToggle=now+0.24;
        if !this.enabled {
            this.enabled=true;this.outside=true;this.rt=false;
            this.lastPos=();this.actor=();this.wipeQueries();
        }
        notify("Highline ON | RT web");log("HL45 hold recovery ON");
    } else if toggle && now>=this.nextToggle {
        if combo {this.chordDone=true;}
        this.rbAt= -1.0;this.leftAt= -1.0;this.toggleUntil=now+2.0;this.nextToggle=now+0.24;this.endOrbit();this.defaultView();this.restore(true);this.resetControl();this.resetFlight();this.flushAir();this.enabled=!this.enabled;this.outside=true;
        this.rt=false;this.lastPos=();this.actor=();this.wipeQueries();
        notify(if this.enabled {"Highline ON | RT web | A reel | RB + Left to exit"} else {"Highline OFF"});
        log("Toggle / enabled "+this.enabled);return;
    }
    if key_pressed("F2") && !this.enabled {this.enabled=true;this.outside=true;this.rt=false;}
    if !this.enabled {this.clearSolar();this.rounds=[];this.webInput=false;return;}
    let poseKey=key_down("F8") || (rb && !left && key_down("PAD_RIGHT"));
    if poseKey && !this.poseHeld && now>=this.poseNext {
        this.poseNext=now+0.25;
        this.cfg.controlledSwingPose=!this.cfg.controlledSwingPose;
        this.poseAt=();this.poseMode="";this.poseLead=();this.poseFree=();
        let label=if this.cfg.controlledSwingPose {"Swing pose ON"} else {"Swing pose OFF | Original grip"};
        log(label);notify(label);
    }
    this.poseHeld=poseKey;
    if key_pressed("F7") || (rb && !left && key_pressed("PAD_DOWN")) {
        this.hud=!this.hud;this.forecastAt= -1.0;
        notify(if this.hud {"Physics debug ON"} else {"Physics debug OFF"});
    }
    let ped=player();
    if !ped.valid || in_vehicle() || native_bool("0x18AFB44582A4E077",[ped]) {
        this.clearSolar();this.rounds=[];this.endOrbit();this.restore(false);this.actor=();this.lastPos=();this.rt=false;this.wipeQueries();return;
    }
    if this.actor!=ped {
        this.clearSolar();this.rounds=[];this.endOrbit();this.restore(false);this.actor=ped;this.lastPos=();this.freeAge=10.0;
        this.wipeQueries();this.rt=false;
    }
    if key_pressed("F1") {
        this.firstPerson=!this.firstPerson;this.endOrbit();this.fpRetry=0.0;this.wipeQueries();
        notify(if this.firstPerson {"First person | F4 physics"} else {"Third person"});
    }
    if key_pressed("F2") || key_pressed("F3") || key_pressed("F5") || key_pressed("F11") {
        if this.fpId!=0 {this.closeEyes();this.wipeQueries();}
    }
    if this.previewOpen && (key_pressed("F4") || key_down("F4")) {this.closePreview();}
    if key_pressed("F4") && (this.rideMode || this.stances || this.experimental) {this.fpRetry=0.0;}
    this.selectControl();
    if this.rideMode || key_pressed("F2") || (this.rideHud && this.modeKeys!=0) {
        try {this.rideTick(ped,now);} catch (err) {this.failRide("native error "+err);}
    }
    // Sample before disabling gunfire. The game can see a controller
    // even when the hook's separate XInput poll misses it.
    let trigger=key_down("PAD_RT");
    let source="RT";
    if !trigger && this.fpId!=0 {
        if key_down("MOUSELEFT") {trigger=true;source="mouse";}
        else if this.unboundMove && native_float("0x13ADF63AA47B2F63",[0,this.attack])>0.12 {
            trigger=true;source="game RT unbound";
        } else if this.analog && native_float("0xACD84A9C13C36472",[0,this.attack])>0.12 {
            trigger=true;source="game RT";
        } else if this.nativePress && native_bool("0x6A8DA5B50C5DE432",[0,this.attack]) {
            trigger=true;source="game attack";
        }
    }
    let held=trigger || key_down("SPACE");
    if !this.live.linked {
        marker(held,now);
        if !this.aimShown {log("P6c center reticle submitted");this.aimShown=true;}
    }
    if !this.cfg.handCannon && held && !this.webInput {
        let current=this.captureGun(ped);
        if current!=0 || (!native_bool("0xB68DFF497791C813",[ped]) && !native_bool("0xA7E3A4AAB81B1688",[ped])) {this.gun=current;}
    }
    if held!=this.webInput {
        this.webInput=held;
        if held {log(if trigger {"HL45 RT pressed via "+source} else {"HL45 Space pressed"});}
        else if !this.live.linked {log("HL45 released without anchor");}
    }
    // Only consume the shared trigger when an actual web command is read.
    if trigger {
        native("0xF863094301664992",[0,this.attack,true]);
        native("0xF863094301664992",[0,this.altAttack,true]);
    }
    // Suppress native jump before A-down, including anchor acquisition.
    if held {
        native("0xF863094301664992",[0,this.jump,true]);
        native("0xF863094301664992",[0,this.sprint,true]);
    }
    let want=key_down("PAD_A") || key_down("SHIFT");
    let readAt=if this.sample {seconds()} else {0.0};
    let pos=native_vec3("GET_ENTITY_COORDS",[ped,false]);
    if this.sample {this.cost[4]+=((seconds()-readAt)*1000000.0).round().to_int();}
    if !finite(pos) {this.endOrbit();this.restore(false);this.lastPos=();return;}
    this.interval=0.0;this.missed=0.0;
    if this.gameClock {
        let frame=native_int("0x030EFF3E882056A7",[]);
        let stamp=native_int("0x582C0998B0981713",[]);
        let gap=(stamp-this.stamp).to_float()*0.001;
        if this.tickNo>=0 && frame>this.tickNo && gap>=0.004 && gap<=0.12 && elapsed<0.2 {
            this.interval=gap;
        }
        this.tickNo=frame;this.stamp=stamp;
    }
    this.flameBudget=310;
    if this.rounds.len()>0 {
        let step=native_float("0xEB31C3C7A18DFDD6",[]);
        if step>0.0 && step<=0.12 && elapsed<0.25 {this.flyRounds(ped,step);}
    }
    // Fire is independent of RT, including the frame the cable is released.
    if key_pressed("F10") {
        this.cfg.solarShot=!this.cfg.solarShot;this.cast="IDLE";this.fireAt= -1.0;
        notify(if this.cfg.solarShot {"Solar Shot | RB"} else {"Hand cannon | RB"});
    }
    if this.suns.len()>0 || this.bursts.len()>0 || (this.cfg.solarShot && (rb || rbEdge || this.cast!="IDLE")) {
        this.sunFrame=true;this.sunRoot=pos;this.sunHeld=rb;this.sunEdge=rbEdge;
        this.sunBlocked=combo || left || key_down("PAD_DOWN") || key_down("PAD_RIGHT") ||
            key_pressed("PAD_DOWN") || key_pressed("PAD_RIGHT") || elapsed>=0.25 || elapsed<0.0;
    }
    if !this.cfg.solarShot && (rb || rbEdge || this.fireAt>=0.0) {
        let shortcut=combo || left || key_down("PAD_DOWN") || key_down("PAD_RIGHT") || key_pressed("PAD_DOWN");
        if elapsed<=0.25 && native_bool("0x0430B50DC8065BD9",[]) {
            this.swingFire(ped,pos,now,rb,rbEdge,shortcut);
        } else {this.fireAt= -1.0;}
    }
    if this.riding {pos=this.ridePos;}
    this.bodyPed=ped;this.bodyPoint=pos;
    let frameTime=native_float("0xEB31C3C7A18DFDD6",[]);
    this.bodyDt=if this.interval>0.0 {this.interval} else {frameTime};
    this.bodyValid=elapsed<0.25 && frameTime>0.0 && frameTime<=0.12 && native_bool("0x0430B50DC8065BD9",[]);
    this.actualAir=this.riding || native_bool("0xB68DFF497791C813",[ped]);
    this.actualFall=this.canFall && native_bool("0x0E3B205C046D5EFD",[ped]);
    this.actualRag=native_bool("0xA7E3A4AAB81B1688",[ped]);
    this.impactTick(ped,pos,now);
    this.buttonRT=held;this.buttonA=want;this.buttonLT=key_down("PAD_LT");
    if this.bodyValid && !this.riding {this.beforeMovement(now);}
    else {this.priorCmd=();this.priorPoint=();this.priorDrive="none";this.missTime=0.0;}
    this.rawLT=();this.rawSource=0;
    if this.buttonLT || this.inputBits>=4 {
        if this.unboundMove {
            this.rawLT=native_float("0x13ADF63AA47B2F63",[0,this.throttleKey]);
            if this.rawLT>0.01 && this.rawLT<=1.01 {this.rawSource=1;}
        }
        if this.rawSource==0 && this.analog {
            this.rawLT=native_float("0xACD84A9C13C36472",[0,this.throttleKey]);
            if this.rawLT>0.01 && this.rawLT<=1.01 {this.rawSource=2;}
        }
    }
    let useEyes=this.firstPerson && !this.rideMode && !this.stances && !this.experimental && !this.previewOpen && !key_pressed("F11");
    if !useEyes && this.fpId!=0 {this.closeEyes();}
    if useEyes && this.bodyValid {
        if this.orbit!=0 {this.endOrbit();}
        try {this.eyeFrame(ped,pos,this.bodyDt,now);}
        catch (err) {
            this.closeEyes();this.firstPerson=false;notify("P33 camera unavailable | F1 retry");log("P33 camera error "+err);
        }
    }
    if !held && this.live.linked {
        this.releasedNow=true;
        if this.bodyValid && this.orbit!=0 {
            let viewRot=native_vec3("0x7A22D9359FD97A42",[2]);
            if finite(viewRot) {this.airOrbit(ped,pos,viewRot,this.bodyDt,now);}
        }
        let h=frameTime;
        if this.interval>0.0 && abs(this.interval-h)>0.0011 {h=this.interval;}
        if !this.riding && h>0.0 && h<=0.12 && elapsed<0.25 && this.live.count>0 {
            let observed=scale(diff(pos,this.seatedAt),1.0/h);
            if finite(observed) {
                this.pullObservation(pos,observed,native_bool("0xB68DFF497791C813",[ped]));
                if this.live.motor {this.paid=limit(mag(diff(pos,this.live.anchor)),this.plan,this.paid);}
                // Use instantaneous solver momentum if the engine followed
                // its chord, otherwise preserve actual post-contact motion.
                if mag(diff(observed,this.driveV))>0.25 {
                    this.reconcileJ+=0.5*this.live.mass*(dot(observed,observed)-dot(this.live.v,this.live.v));
                    this.live.v=observed;
                }
                this.exitReady=true;
                if this.attempt!=() {this.attempt.obs=this.live.v;}
            }
        }
        this.finishPull(pos,if want {"RT-"} else {"A-/RT-"});
        if !this.riding && !this.stride && this.exitReady && this.live.v.z>this.cfg.releaseRiseKnee {
            let pre=this.live.v;
            this.live.v=trimRise(pre,this.cfg);
            log("RT rise m/s "+pre.z+" -> "+this.live.v.z);
        }
        log("HL45 RT- "+pos);
        let pending=this.fireAt;let equipped=this.gun;
        this.restore(true);
        this.fireAt=pending;this.gun=equipped;
        this.rt=false;this.lastPos=pos;return;
    }
    let dt=frameTime;
    let visible=native_bool("0x0430B50DC8065BD9",[]);
    if this.orbit!=0 && !visible {this.endOrbit();}
    if elapsed>0.25 || !(dt>0.0 && dt<=0.12) || !visible {
        if this.live.linked && dt>0.0 && dt<10.0 {this.lostTime+=dt;}
        this.fireAt= -1.0;this.lastPos=pos;return;
    }
    let rot=if this.fpId!=0 {this.fpAngles} else {native_vec3("0x7A22D9359FD97A42",[2])};
    let camera=finite(rot);
    if this.fpId!=0 {
        this.dir=facing(rot);
        if this.live.linked {marker(false,now);}
    } else if camera {
        let cameraAt=if this.sample {seconds()} else {0.0};
        this.airOrbit(ped,pos,rot,if this.interval>0.0 && abs(this.interval-dt)>0.0011 {this.interval} else {dt},now);
        if this.sample {this.cost[9]+=((seconds()-cameraAt)*1000000.0).round().to_int();}
        if this.orbit!=0 {
            if !this.live.linked {rot=native_vec3("0x7A22D9359FD97A42",[2]);}
            if this.live.linked {marker(false,now);}
        }
        this.dir=facing(rot);
    }
    else if this.dir==() {this.dir=vec3(0.0,1.0,0.0);}
    let gaitCheck=!this.live.linked && !want && !native_bool("0xB68DFF497791C813",[ped])
        && ((this.canRun && native_bool("0xE890D75D3AD79003",[ped]))
         || (this.canSprint && native_bool("0xD3F03E97A81BA832",[ped])));
    if gaitCheck || (held && (want || this.stride || !this.live.linked || !native_bool("0xB68DFF497791C813",[ped]))) {
        let floorAt=if this.sample {seconds()} else {0.0};
        this.watchFloor(ped,pos,now);
        if this.sample {this.cost[5]+=((seconds()-floorAt)*1000000.0).round().to_int();}
    } else {this.foot=();this.footJob=0;}
    let inputAt=if this.sample {seconds()} else {0.0};
    let axes=this.readMove(dt);let stick=moveDir(this.dir,axes);
    let dive=key_down("PAD_LB") || key_down("C");
    if this.sample {this.cost[6]+=((seconds()-inputAt)*1000000.0).round().to_int();}

    if this.live.linked && this.pin!=() && !this.updatePin(if this.interval>0.0 && abs(this.interval-dt)>0.0011 {this.interval} else {dt}) {
        log("Vehicle web lost target");this.restore(true);this.lastPos=pos;return;
    }
    if !held {this.rideBlocked=false;}
    if !this.live.linked {
        let sampled=this.lastPos!=();
        if this.riding {this.incoming=this.live.v;} else {this.observeFree(ped,pos,dt);}
        if held && !this.rt {this.wipeQueries();}
        let view=this.dir;
        if camera {
            view=scale(this.dir,cos(rot.x));view.z=sin(rot.x);
            let eye=if this.fpId!=0 {this.fpEye} else {native_vec3("0x13D4BE90ACAD1FDA",[])};
            if finite(eye) && mag(diff(pos,eye))<42.0 {
                let scanAt=if this.sample {seconds()} else {0.0};
                let hit=this.scanAnchors(ped,pos,eye,view,this.dir,stick,this.incoming,now,held);
                if this.sample {this.cost[5]+=((seconds()-scanAt)*1000000.0).round().to_int();}
                if hit!=() {
                    if this.project {
                        let xy=screen(hit.p);if xy!=() {bracket(xy[0],xy[1]);}
                    }
                    if held && sampled && (!this.rideMode || this.rideVerified) && !this.rideBlocked {this.latch(ped,pos,hit,now);}
                }
            }
        }
        if !this.live.linked {
            let promptAt=if this.sample {seconds()} else {0.0};
            if this.hud {this.showPhysics(bodyState(pos,this.incoming,this.cfg),pos,view,stick,dive,want,now,[]);}
                    draw_text(if held {"WEB INPUT ON  |  Seeking anchor"} else {"HIGHLINE ON  |  Hold RT to attach"},0.38,0.89);
            if this.sample {this.cost[10]+=((seconds()-promptAt)*1000000.0).round().to_int();}
        }
    }
    this.lastPos=pos;this.rt=held;
    if this.live.linked {
        if camera && this.orbit==0 && this.fpId==0 {marker(false,now);}
        let ltAt=if this.sample {seconds()} else {0.0};
        this.readThrottle(want,dt);
        if this.sample {this.cost[6]+=((seconds()-ltAt)*1000000.0).round().to_int();}
        this.drive(ped,pos,dt,now,stick,dive,want);
    } else if this.riding {
        this.rideCoast(ped,dt,now);
    }
}
