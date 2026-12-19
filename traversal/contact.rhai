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
