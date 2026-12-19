// Independent yaw/pitch, in the same radians as the final rendered view.
fn initOrbit() {
    this.orbit=0;this.orbitOK=true;this.orbitUntil= -1.0;this.boomRay=0;
    this.lookX=joaat("INPUT_LOOK_LR");
    for id in ["0x1B6BD1B0CCD7EE98","0x2802AEBAB1981F49","0x3AC92C60BBEA0759","0x611B6219061182BE","0x89B028FBEAC52BA8","0xB7CB1BED799F158E","0xD81D29F467466460","0xE1AF7095FB508868","0xF52878E69C20597E"] {
        if !native_exists(id) {this.orbitOK=false;log("Orbit unavailable "+id);break;}
    }
}
fn endOrbit() {
    if this.orbit==0 {return;}
    let id=this.orbit;this.orbit=0;this.boomRay=0;this.orbitUntil= -1.0;
    if native_bool("0x89B028FBEAC52BA8",[id]) {
        if native_bool("0x3AC92C60BBEA0759",[id]) {
            native("0x1B6BD1B0CCD7EE98",[false,false,0,true,false,0]);
        }
        native("0x2802AEBAB1981F49",[id,false]);
    }
    log("Orbit released");
}
fn orbitAxis(control) {
    let v=0.0;
    if this.analog {v=native_float("0xACD84A9C13C36472",[0,control]);}
    if abs(v)<0.01 && this.unboundMove {v=native_float("0x13ADF63AA47B2F63",[0,control]);}
    if !(abs(v)>0.10 && abs(v)<=1.05) {return 0.0;}
    v*limit((abs(v)-0.10)/0.90,0.0,1.0)/abs(v)
}
// Follow travel without copying high-frequency ragdoll displacement.
// Critically damped position and velocity observer; never feeds the body.
fn followPivot(raw,h) {
    if this.orbit==0 || h>0.09 || mag(diff(raw,this.followAt))>7.5 {
        this.followAt=raw;this.followV=zero();return raw;
    }
    let predicted=plus(this.followAt,scale(this.followV,h));
    let error=diff(raw,predicted);
    let gain=h/(0.082+h);
    this.followV=cap(plus(this.followV,scale(error,gain*gain/h)),85.0);
    let lag=cap(scale(error,(1.0-gain)*(1.0-gain)),limit(this.boom*0.20,0.04,0.80));
    this.followAt=diff(raw,lag);
    this.followAt
}
fn airOrbit(ped,pos,rot,dt,now) {
    if !this.orbitOK {return;}
    let airborne=native_bool("0xB68DFF497791C813",[ped]) || native_bool("0x0E3B205C046D5EFD",[ped]);
    let tumble=native_bool("0xA7E3A4AAB81B1688",[ped]);
    if airborne || (tumble && (this.live.linked || this.orbit!=0 || key_down("PAD_RT"))) {
        this.orbitUntil=now+0.20;
    } else if now>this.orbitUntil {this.endOrbit();return;}
    let pivot=this.followPivot(plus(pos,vec3(0.0,0.0,0.55)),dt);
    if this.orbit==0 {
        if !native_bool("0xB7CB1BED799F158E",[]) {return;}
        let eye=native_vec3("0x13D4BE90ACAD1FDA",[]);
        let fov=native_float("0xE1AF7095FB508868",[]);
        if !finite(eye) || !(fov>0.01 && fov<179.0) {return;}
        let id=native_int("0xD81D29F467466460",[joaat("DEFAULT_SCRIPTED_CAMERA"),eye,rot,fov,true,2]);
        if id<=0 || !native_bool("0x89B028FBEAC52BA8",[id]) {
            this.orbitOK=false;log("Orbit creation failed "+id);return;
        }
        this.orbit=id;this.orbitYaw=rot.z;this.orbitPitch=rot.x;
        this.boom=limit(mag(diff(eye,pivot)),0.45,4.2);this.clearBoom=this.boom;this.orbitStart=now;
        native("0x1B6BD1B0CCD7EE98",[true,false,0,true,false,0]);
        log("Orbit start "+id+" fov "+fov);
    } else if !native_bool("0x89B028FBEAC52BA8",[this.orbit]) ||
        (now-this.orbitStart>0.35 && !native_bool("0x3AC92C60BBEA0759",[this.orbit])) {
        this.endOrbit();this.orbitOK=false;log("Orbit lost");return;
    }
    let x=this.orbitAxis(this.lookX);
    let y=this.orbitAxis(this.lookY);
    this.orbitYaw-=x*dt*3.8;
    this.orbitPitch=limit(this.orbitPitch-y*dt*2.8,-1.5706,1.5706);
    let angles=vec3(this.orbitPitch,0.0,this.orbitYaw);
    let view=scale(facing(angles),cos(angles.x));view.z=sin(angles.x);
    // Only shorten the camera arm near scenery. Never touch the cable.
    if this.boomRay!=0 {
        let hit=readShape(this.boomRay);
        if hit[0]!=1 || now-this.boomAt>0.1 {
            this.boomRay=0;
            if hit[0]==2 && mag(diff(pivot,this.boomOrigin))<2.0 && dot(view,this.boomView)>0.97 {
                this.clearBoom=limit(mag(diff(hit[1],this.boomOrigin))-0.25,0.25,4.2);
                if this.boom>this.clearBoom {this.boom=this.clearBoom;}
            }
            else if hit[0]==0 {this.clearBoom=4.2;}
        }
    }
    this.boom+=(this.clearBoom-this.boom)*dt/(0.16+dt);
    if this.boomRay==0 {
        this.boomOrigin=pivot;this.boomView=view;this.boomAt=now;
        this.boomRay=worldRay(ped,pivot,diff(pivot,scale(view,4.45)));
    }
    native("0x611B6219061182BE",[this.orbit,diff(pivot,scale(view,this.boom)),false]);
    native("0xF52878E69C20597E",[this.orbit,angles,2,false]);
}
