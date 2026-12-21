// P36 presentation only. Native view never creates a camera or hides the player.
// SET_IK_TARGET is a request. A projected joint does not imply drawn skin.
fn nativeInit() {
    this.firstPerson=false;this.cfg.customCamera=false;
    this.n36Prev=();this.n36Speed=0.0;this.n36Next=0.0;
    this.n36Cast= -1.0;this.n36Pose= -1.0;this.n36OK=true;
}
fn nativeFrame(now) {
    if !this.enabled || !this.bodyValid || this.fpId!=0 || this.firstPerson ||
       this.rideMode || this.previewOpen || this.stances || this.experimental {
        this.n36Prev=();this.n36Speed=0.0;return;
    }
    let ped=this.bodyPed;let pos=this.bodyPoint;
    let dt=this.bodyDt;
    if this.n36Prev!=() && dt>0.002 && dt<0.12 {
        let speed=mag(diff(pos,this.n36Prev))/dt;
        if speed<160.0 {this.n36Speed+=(speed-this.n36Speed)*blendGain(dt,0.05);}
    }
    this.n36Prev=pos;
    if this.cfg.windAudio {air_sound([this.n36Speed,0.0,0.0,limit(this.cfg.windVolume,0.0,1.0),0,0.0,0.0,0.0]);}
    let linked=this.live.linked;
    // Only pose the short acquisition interval. Attached frames already use
    // sampleGrip / aimGrip / airGrip and the measured world-space wrist.
    let casting=this.webInput && !linked && now<this.n36Cast && this.cast=="IDLE";
    if casting && !this.actualRag && this.ik && now>=this.n36Pose {
        this.n36Pose=now+0.032;
        let rot=native_vec3("0x7A22D9359FD97A42",[2]);
        let f=this.armBasis(ped);
        if finite(rot) && f!=() {
            let ray=scale(facing(rot),cos(rot.x));ray.z=sin(rot.x);
            let side=vec3(f.y,-f.x,0.0);
            let reach=vec3(0.15+dot(ray,side)*0.49,dot(ray,f)*0.55,0.42+ray.z*0.49);
            native("0x903113263CD8863E",[ped,4,ped,-1,reach,0,65,115]);
        }
    }
    if now<this.n36Next {return;}
    this.n36Next=now+if linked || this.actualAir || casting {0.35} else {2.0};
    let eye=native_vec3("0x13D4BE90ACAD1FDA",[]);
    let rot=native_vec3("0x7A22D9359FD97A42",[2]);
    let bone=if linked && this.lead==3 {34606} else {7966};
    let uv=();
    if this.project && this.bones {
        let hand=native_vec3("0xBF1794B1E83F8039",[ped,bone,zero()]);
        if finite(hand) && mag(diff(hand,pos))<1.48 && mag(diff(hand,pos))>0.035 {uv=screen(hand);}
    }
    log("HL36 gameplay cast/link/motor/air/rag "+[casting,linked,this.live.motor,this.actualAir,this.actualRag]+
        " camOffset "+diff(eye,pos)+" rot "+rot+" bone "+bone+" projected "+uv+" pose "+this.poseMode);
}
