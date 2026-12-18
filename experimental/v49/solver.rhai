// Pure Rhai dynamics. One body, no input API, game state or wall clock.
// Radial vectors point away from the anchor. Positive radial speed is outward.
fn bodyState(p,v,c) {
    #{p:p,v:v,a:zero(),mass:c.mass,g:vec3(0.0,0.0,-c.gravity),anchor:zero(),
      power:0.0,onTime:0.0,braking:0.0,bendLeft:0.0,bendTime:0.0,guide:vec3(0.0,1.0,0.0),turn:0.0,work:0.0,follow:false,linked:false,length:0.0,taut:false,tension:0.0,impulse:0.0,contacts:0,
      radial:zero(),tangent:v,pull:zero(),motor:false,clock:0.0,count:0,h:1.0/c.hz}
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
fn motorAt(p,anchor,strength) {
    let ray=diff(anchor,p);let d=mag(ray);
    if d<1.0e-8 {zero()} else {scale(ray,strength/d)}
}
fn setMotor(on,c) {
    if this.motor && !on && this.linked && c.ratchet {
        this.follow=true;this.bendTime=0.44;this.bendLeft=c.turnLimit;
        this.work=0.0;this.turn=0.0;
    }
    if on || !this.linked {this.follow=false;}
    this.motor=this.linked && on;
    if !this.motor && this.linked && radialSpeed(this)< -1.0e-8 {
        this.taut=false;this.tension=0.0;
    }
    if !this.motor {this.onTime=0.0;}
    this.power=c.pullStrength;
    this.braking=0.0;
    if this.motor && c.accelRamp>0.0 {
        let x=limit(this.onTime/c.accelRamp,0.0,1.0);
        this.power*=0.52+0.48*x*x*(3.0-2.0*x);
    }
    if this.motor && c.stopAccel>0.0 {
        // Feedback winch. Brake only inward motion, never oppose the tangent.
        let r=mag(diff(this.p,this.anchor));
        let rem=limit(r-c.minLength,0.0,1.0e4);
        let target=limit(sqrt(2.0*c.stopAccel*rem),0.0,c.cruise);
        let closing= -radialSpeed(this);
        let wish=limit((target-closing)/0.20+dot(this.g,radiusDir(this)),-c.stopAccel,this.power);
        this.power=limit(wish,0.0,this.power);
        this.braking=limit(-wish,0.0,limit(closing*8.0,0.0,c.stopAccel));
    }
    this.pull=if this.motor {motorAt(this.p,this.anchor,this.power)} else {zero()};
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
    this.follow=false;this.motor=false;this.pull=zero();this.length=0.0;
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
// in specific kinetic energy up to midpoint iteration error. Radial motor
// force reduces passive tension, never supplies a second centripetal push.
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
// A slack body is ballistic under the local acceleration. When the
// endpoint would leave the sphere, split at the actual crossing and
// remove only outgoing radial speed. The remaining time belongs to the arc.
fn integrateLine(a,strength,h) {
    let n=radiusDir(this);let r=diff(this.p,this.anchor);
    let d=mag(r);let l=this.length;
    let radial=dot(this.v,n);
    if d>=l-1.0e-9 && radial>= -1.0e-10 {
        if radial>0.0 {
            this.v=diff(this.v,scale(n,radial));this.impulse=this.mass*radial;
        }
        if dot(a,n)+dot(this.v,this.v)/l>=strength {
            this.orbit(n,a,h);return;
        }
    }
    let net=plus(a,this.pull);
    let p1=ballistic(this.p,this.v,net,h);
    if mag(diff(p1,this.anchor))<=l {
        // Velocity Verlet for the central motor. Both half impulses lie
        // along their instantaneous radii, preserving angular momentum.
        let last=if strength>0.0 {motorAt(p1,this.anchor,strength)} else {zero()};
        this.v=plus(this.v,scale(plus(a,scale(plus(this.pull,last),0.5)),h));
        this.p=p1;return;
    }
    let lo=0.0;let hi=h;
    for j in 0..29 {
        let mid=0.5*(lo+hi);let q=ballistic(r,this.v,net,mid);
        if dot(q,q)>l*l {hi=mid;} else {lo=mid;}
    }
    n=unit(ballistic(r,this.v,net,hi));
    this.p=plus(this.anchor,scale(n,l));
    let last=scale(n,-strength);
    this.v=plus(this.v,scale(plus(a,scale(plus(this.pull,last),0.5)),hi));
    let out=limit(dot(this.v,n),0.0,1.0e30);
    this.impulse+=this.mass*out;
    this.v=diff(this.v,scale(n,out));
    if h-hi>1.0e-10 {this.orbit(n,a,h-hi);}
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
// Rotate only in the inward/tangent plane, without changing speed.
fn turnIntoArc(c,stick,h) {
    if !this.follow || c.bend<=0.0 || this.bendTime<=0.0 || this.bendLeft<=0.0 {return;}
    this.bendTime-=h;
    let n=radiusDir(this);let w=plane(this.v,n);
    let inward= -dot(this.v,n);let speed=mag(this.v);let side=mag(w);
    if inward<3.0 || side>=0.38*speed || this.length<=c.minLength {this.bendLeft=0.0;return;}
    let u=if side>0.35 {unit(w)} else {
        let target=plane(stick,n);
        if mag(target)<0.12 {target=plane(this.guide,n);}
        if mag(target)<0.05 {return;}
        unit(target)
    };
    let t=dot(this.v,u);
    if t<0.0 {u=scale(u,-1.0);t= -t;}
    let fade=limit((0.38-side/speed)*6.0,0.0,1.0)*limit(this.bendTime*8.0,0.0,1.0);
    let angle=limit(c.bend*h*fade/speed,0.0,this.bendLeft);
    let cs=cos(angle);let sn=sin(angle);
    let oldE=kinetic(this);
    this.v=plus(this.v,plus(scale(n,inward*(1.0-cs)+t*sn),scale(u,inward*sn+t*(cs-1.0))));
    this.work+=kinetic(this)-oldE;this.turn+=angle;this.bendLeft-=angle;
}
fn advance(c,stick,dive,planes,h) {
    let oldP=this.p;let oldV=this.v;
    if this.motor {this.onTime+=h;}
    if planes.len()==0 && !dive {this.turnIntoArc(c,stick,h);} else {this.bendLeft=0.0;}
    this.impulse=0.0;this.tension=0.0;this.taut=false;
    this.setMotor(this.motor,c);
    let a=this.loads(c,stick,dive);
    if this.motor && this.braking>0.0 {a=plus(a,scale(radiusDir(this),this.braking));}
    let net=plus(a,this.pull);
    if this.linked {
        this.integrateLine(a,if this.motor {this.power} else {0.0},h);
    } else {
        this.p=ballistic(this.p,this.v,a,h);
        this.v=plus(this.v,scale(a,h));
    }
    if planes.len()>0 {this.contacts(oldP,oldV,planes,net);}
    // Ratchet only AFTER resolving the actual displacement and contacts.
    // The floor limits reel length, not the body's freedom inside the ball.
    if this.linked {
        let d=mag(diff(this.p,this.anchor));
        // One-way free spool until the first natural catch. Does no work.
        if (this.motor || this.follow) && d<this.length && this.length>c.minLength {
            this.length=limit(d,c.minLength,this.length);
        }
        this.setMotor(this.motor,c);
        let n=radiusDir(this);let vr=dot(this.v,n);
        this.taut=d>=this.length-1.0e-8 && (vr>= -1.0e-8 || this.motor);
        if this.taut && !this.motor {this.follow=false;}
        if this.taut && vr>= -1.0e-8 {
            let tension=dot(plus(a,this.pull),n)+dot(plane(this.v,n),plane(this.v,n))/this.length;
            this.tension=this.mass*limit(tension,0.0,1.0e30);
            if tension<0.0 {this.taut=false;}
        }
    }
    this.sampleMotion();
    this.a=scale(diff(this.v,oldV),1.0/h);this.count+=1;
}
