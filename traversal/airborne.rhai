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
        if !this.riding && !linked && !(this.stances && this.special28) && (air || (trial && this.controlPose=="landing")) && (!this.experimental || trial) {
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
