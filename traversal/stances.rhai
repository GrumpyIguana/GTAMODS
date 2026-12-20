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
