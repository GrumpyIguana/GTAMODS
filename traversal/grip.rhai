// Render-only. Never rotate the actor or write movement from a pose.
fn armBasis(ped) {
    if this.yaw {
        let angle=native_float("0x91D0AAF83DCF226A",[ped]);
        if abs(angle)<6.31 {return vec3(-sin(angle),cos(angle),0.0);}
    }
    if this.armForward!=() {this.armForward} else {this.dir}
}
fn sampleGrip(ped,pos,age,tumbling) {
    let forward=if tumbling && this.lead!=0 {this.dir} else {this.armBasis(ped)};
    if !tumbling {this.armForward=forward;}
    let side=vec3(forward.y,-forward.x,0.0);
    if this.lead==0 {
        let chest=plus(pos,vec3(0.0,0.0,0.44));
        this.lead=if dot(diff(this.hook,chest),side)< -0.02 {3} else {4};
        this.handBone=if this.lead==3 {34606} else {7966};
    }
    if tumbling && !this.cfg.controlledSwingPose {this.palmLocal=();}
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
fn poseBlend(old,next,dt) {
    if old==() {return next;}
    let k=blendGain(dt,0.065);
    plus(old,cap(scale(diff(next,old),k),dt*4.0))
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
    let f=this.armForward;
    let n=unit(diff(this.hook,pos));
    let line=this.poseVector(ped,pos,n,origin,f);
    let up=this.poseVector(ped,pos,vec3(0.0,0.0,1.0),origin,f);
    if !finite(line) || !finite(up) || abs(mag(line)-1.0)>0.08 || abs(mag(up)-1.0)>0.08 {return false;}
    let actual=if this.contains("presentation") && live.count>1 {this.presentation} else {live.v};
    let v=this.poseVector(ped,pos,cap(actual,55.0),origin,f);
    let a=this.poseVector(ped,pos,cap(live.a,35.0),origin,f);
    if !finite(v) || !finite(a) {return false;}
    let sign=if this.lead==3 {-1.0} else {1.0};
    let load=limit(live.tension/(live.mass*9.81),0.0,1.0);
    let arms=swingArms(unit(line),mag(diff(this.hook,pos)),v,a,unit(up),sign,load,limit(live.reelSpeed/this.cfg.maximumReelSpeed,0.0,1.0));
    if this.poseAt==() || now-this.poseAt>0.18 {this.poseLead=();this.poseFree=();}
    let dt=if this.poseAt==() {0.016} else {limit(now-this.poseAt,0.001,0.05)};
    this.poseAt=now;
    this.poseLead=poseBlend(this.poseLead,arms[0],dt);
    this.poseFree=poseBlend(this.poseFree,arms[1],dt);
    let other=if this.lead==3 {4} else {3};
    native("0x903113263CD8863E",[ped,other,ped,-1,this.poseFree,0,110,160]);
    native("0x903113263CD8863E",[ped,this.lead,ped,-1,this.poseLead,0,75,125]);
    let mode=if tumble {"ragdoll"} else {"flight"};
    if this.poseMode!=mode {
        this.poseMode=mode;this.counts[6]+=1;if this.cfg.diagnosticMode {log("HL45 pose "+mode+" hand "+this.lead);}
    }
    true
}
