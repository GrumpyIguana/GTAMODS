// Check the swept root, head and feet before moving the collisionless carrier.
// Handoff lets GTA handle impacts; no repositioning or clearing nearby entities.
fn rideMove(ped,b,h,now) {
    let from=this.ridePos;let d=diff(b.p,from);let travel=mag(d);
    if !finite(b.p) || !finite(b.v) || travel>14.0 || b.p.z< -60.0 {
        this.retireRide("invalid step");return false;
    }
    if travel>0.0001 {
        let axis=unit(d);
        for z in [-0.72,0.0,0.64] {
            let a=plus(from,vec3(0.0,0.0,z));
            let end=plus(plus(a,d),scale(axis,0.17));
            let hit=readShape(native_int("0x5CE1AA79C886F927",[a,end,19,ped,0]));
            if hit[0]!=0 {
                let landed=hit[0]==2 && hit[2].z>0.56 && b.v.z<=0.0;
                this.rideBlocked=this.live.linked;
                this.dismount(if landed {"landing"} else {"impact"});
                if this.live.linked {this.stride=true;this.restore(false);}
                if landed && this.rideAnim {this.rideLanding=now+0.45;}
                return false;
            }
        }
    }
    this.ridePlace(b.p,b.v,h);
    this.live=b;this.incoming=b.v;this.presentation=b.v;this.bodyPoint=b.p;
    true
}
fn rideCoast(ped,dt,now) {
    let b=this.live;let left=limit(dt,0.0,8.0*b.h);
    for k in 0..8 {
        if left<=0.00000001 {break;}
        let h=limit(left,0.0,b.h);b.advance(this.cfg,zero(),false,[],h);left-=h;
    }
    this.rideMove(ped,b,dt,now);
}
fn rideClips(now) {
    if !this.rideAnim || !this.rideMode {return;}
    if !this.riding && now>=this.rideLanding {this.stopRideClip();return;}
    let actor=this.actor;
    let state="freefall";let index=0;
    if !this.riding {state="landing";index=this.landingRow;}
    else if this.live.linked {
        if this.live.motor {state="powered";index=1;}
        else if mag(this.live.v)<(if this.rideState=="hang" {3.5} else {2.3}) {state="hang";index=4;}
        else if this.live.v.z>0.9 || (this.rideState=="ascending" && this.live.v.z> -0.9) {state="ascending";index=3;}
        else {state="descending";index=2;}
    } else if now<this.rideRelease {state="release";index=3;}
    if state!=this.rideState {
        if this.previewRows==() {this.previewRows=airIndex();}
        this.clipPed=actor;this.clipLoop=state!="landing";this.clipRate=1.0;
        this.clipAvailable=true;
        for id in ["0xF280EAF2AC80BB34","0xCDE06B4B579D5D52","0xFF64BF35D8009017","0xAC5CC2B9B89CEBAF",
                   "0xB818030E885E113A","0x2BF15FF56800C95E","0x61D7758C9D8ADFC7","0x593B6EB7211B62A3"] {
            if !native_exists(id) {this.rideAnim=false;this.stopRideClip();notify("P31 animation binding missing");return;}
        }
        this.rideState=state;this.rideRecover=0;this.rideCheck=now+0.6;
        this.chooseClip(index,now);
    }
    this.pollClip(actor,now);
    if this.clipSent && this.clipLoop && now>=this.rideCheck {
        this.rideCheck=now+0.6;
        if !native_bool("0x593B6EB7211B62A3",[actor,this.dictKey,this.clipKey,3]) && now-this.clipAdvance>0.55 && this.rideRecover<2 {
            this.rideRecover+=1;this.clipSent=false;this.clipDeadline=now+1.0;
        }
    }
}
