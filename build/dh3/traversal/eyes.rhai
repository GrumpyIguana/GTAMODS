// P33. A presentation-only rig. No joint, task or entity orientation inputs.
fn initEyes() {
    this.initHands();
    this.firstPerson=false;this.fpId=0;this.fpHidden=();this.fpRetry=0.0;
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
