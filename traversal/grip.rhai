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
