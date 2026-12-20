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
