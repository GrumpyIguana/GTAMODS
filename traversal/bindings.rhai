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
