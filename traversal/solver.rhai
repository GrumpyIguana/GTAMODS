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
