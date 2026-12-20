// F4 keeps P27 ownership. F5 changes only ragdoll permission and IK.
// No animation task has verified independent root motion on this build.
fn initControl() {
    this.stances=false;this.experimental=false;this.modeEdge=false;this.modeKeys=0;
    this.canBrace=native_exists("0xA95AB1D54ED7C88F");
    this.canImpact=native_exists("0x38B06F0020E78AE1");
    this.canRecover=native_exists("0x0D0FF113D58B1E2A");
    this.canChute=native_exists("0xF0E3EDFF82317425");
    this.canSwim=native_exists("0xED6A4B3D621CD89C");
    this.canClimb=native_exists("0xB74019DCAC1734B0");
    this.guardPed28=();this.controlUntil= -1.0;this.releaseUntil= -1.0;
    this.bypass="";this.rearmAt= -1.0;this.missTime=0.0;this.launchTest=();this.launchChecked=false;
    this.controlPose="ground";this.lastPhase28="";this.lastBrace28=false;
    this.priorCmd=();this.priorPoint=();this.priorAt= -1.0;this.priorDrive="none";
    this.priorMode="";this.travelDelta=();this.trackingError=();this.upState=false;
    this.contact28=false;this.special28=false;this.chute28=false;this.ikAt= -1.0;
}
fn unbrace28() {
    if this.guardPed28!=() {
        if native_bool("0xD1F0E9882BD42914",[this.guardPed28]) {
            native("0xA95AB1D54ED7C88F",[this.guardPed28,true]);
        }
        this.guardPed28=();
    }
}
fn resetControl() {
    this.unbrace28();this.controlUntil= -1.0;this.releaseUntil= -1.0;
    this.bypass="";this.missTime=0.0;this.launchTest=();this.launchChecked=false;this.controlPose="ground";
    this.priorCmd=();this.priorPoint=();this.priorDrive="none";this.ikAt= -1.0;
}
fn selectControl() {
    let keys=if key_down("F4") || key_pressed("F4") {1} else if key_down("F5") || key_pressed("F5") {2} else if key_down("F3") || key_pressed("F3") {3} else {0};
    let press=keys!=0 && keys!=this.modeKeys;this.modeKeys=keys;
    if !press {return;}
    if keys==2 && !this.canBrace {notify("P28 unavailable | no ragdoll control");return;}
    let next=keys==2;
    let active=keys==3;
    if this.experimental!=next || this.stances!=active {
        this.flushAir();this.modeEdge=true;
        if next && this.brace==true {
            // Transfer the existing permission without a one-frame gap.
            this.guardPed28=this.owner;this.brace=false;
        }
        if !next {
            let transfer=!active && this.guardPed28!=() && this.guardPed28==this.owner && !this.stride &&
                native_bool("0xB68DFF497791C813",[this.owner]) && !native_bool("0xA7E3A4AAB81B1688",[this.owner]);
            if transfer {this.brace=true;this.guardPed28=();}
            this.unbrace28();
        }
        if active && this.brace==true {
            if this.owner!=() && native_bool("0xD1F0E9882BD42914",[this.owner]) {
                native("0xA95AB1D54ED7C88F",[this.owner,true]);
            }
            this.brace=false;
        }
        this.stances=active;this.resetStance();
        this.experimental=next;this.bypass="";this.missTime=0.0;
        this.launchTest=();this.launchChecked=false;this.controlUntil= -1.0;this.releaseUntil= -1.0;
    }
    let msg=if active {"P29 | Procedural stances"} else if next {"P28 | Controlled trial"} else {"P27 | Original traversal"};
    notify(msg);log(msg);
}
fn hold28(ped) {
    if !this.experimental || this.special28 || this.bypass!="" || this.guardPed28==ped {return;}
    this.unbrace28();
    native("0xA95AB1D54ED7C88F",[ped,false]);
    this.guardPed28=ped;
}
fn yield28(reason,now) {
    this.unbrace28();this.bypass=reason;this.rearmAt=now+0.45;
    this.missTime=0.0;this.modeEdge=true;
    log("HL29 native recovery "+reason);
}
// Match the previous writer to this frame's world displacement. Never
// compare a fresh climbing command to a pre-command ground observation.
fn beforeMovement(now) {
    let ped=this.bodyPed;let pos=this.bodyPoint;let h=this.bodyDt;
    let air=this.actualAir || this.actualFall;
    this.travelDelta=();this.trackingError=();this.contact28=false;
    this.upState=this.canRecover && this.actualRag==false && native_bool("0x0D0FF113D58B1E2A",[ped]);
    this.chute28=this.canChute && air && native_bool("0xF0E3EDFF82317425",[ped]);
    this.special28=(this.canSwim && native_bool("0xED6A4B3D621CD89C",[ped])) ||
        (this.canClimb && native_bool("0xB74019DCAC1734B0",[ped]));
    if this.priorPoint!=() && now-this.priorAt<0.18 && h>0.001 && h<=0.12 {
        this.travelDelta=diff(pos,this.priorPoint);
        if this.priorCmd!=() {
            let measured=scale(this.travelDelta,1.0/h);
            let speed=mag(this.priorCmd);
            this.trackingError=mag(diff(this.priorCmd,measured));
            if speed>12.0 && this.trackingError>11.0 && mag(measured)<speed*0.60 && this.canImpact {
                this.contact28=native_bool("0x38B06F0020E78AE1",[ped]);
            }
            if this.priorDrive=="solver" && speed>1.0 && mag(measured)<speed*0.12 {
                this.missTime+=h;
            } else {this.missTime=0.0;}
        } else {this.missTime=0.0;}
    } else {this.missTime=0.0;}
    if air {this.controlUntil=now+0.16;}
    if this.experimental {
        if this.special28 {this.unbrace28();return;}
        if this.bypass!="" && now>=this.rearmAt && !this.live.linked && !this.buttonRT && !air && !this.actualRag {
            this.bypass="";
        }
        if this.guardPed28!=() && this.contact28 {this.yield28("impact",now);}
        if this.guardPed28!=() && this.missTime>=0.28 {this.yield28("blocked",now);}
        if air || now<this.controlUntil || (this.buttonRT && (this.buttonA || this.actualRag)) {
            this.hold28(ped);
        } else {this.unbrace28();}
    }
}
fn phase28(now,attached,powered,v) {
    if this.special28 {return "native";}
    if this.bypass!="" {return this.bypass;}
    let air=this.actualAir || this.actualFall;
    if this.actualRag && !air && !powered && attached {return "recovery";}
    if !air && now>=this.controlUntil {
        if attached && powered {return "departure";}
        if this.bodyPhase!="ground" {return "landing";}
        return "ground";
    }
    if !air {return "landing";}
    if attached {
        if powered {return "retract";}
        if mag(v)<2.5 {return "hang";}
        if v.z>0.8 {return "ascending";}
        if v.z< -0.8 {return "descending";}
        return "swing";
    }
    if now<this.releaseUntil {return "release";}
    "freefall"
}
// A shared local-space pose is blended between phases by poseBlend.
// Only verified hand slots 3 and 4 are used. The game animates the legs.
fn balance28(phase,side) {
    switch phase {
        "departure"=>vec3(side*0.41,-0.17,0.22),
        "retract"=>vec3(side*0.34,-0.22,0.12),
        "hang"=>vec3(side*0.23,0.08,-0.03),
        "descending"=>vec3(side*0.59,0.08,0.32),
        "ascending"=>vec3(side*0.46,-0.21,0.19),
        "release"=>vec3(side*0.64,-0.12,0.39),
        "freefall"=>vec3(side*0.56,0.24,0.33),
        "landing"=>vec3(side*0.38,0.23,0.16),
        _=>vec3(side*0.46,0.12,0.22)
    }
}
fn recordControl(now) {
    let linked=this.live.linked;
    let moving=linked && !this.stride;
    let mode=if this.stances {"P29"} else if this.experimental {"P28"} else {"P27"};
    let owner=if moving {"solver"} else if this.releasedNow && this.exitReady {"release"} else {"native"};
    let powered=moving && this.live.motor;
    if !powered {this.launchChecked=false;}
    if powered && !this.launchChecked && this.launchTest==() && !this.actualAir && !this.actualFall {
        this.launchTest=#{at:now,p:this.bodyPoint,mode:mode};
    }
    if this.launchTest!=() {
        let rise=this.bodyPoint.z-this.launchTest.p.z;
        let elapsed=now-this.launchTest.at;
        let lifted=(this.actualAir || this.actualFall) && rise>0.20;
        if lifted || elapsed>=0.35 || !powered {
            log("HL29 launch "+this.launchTest.mode+" seconds "+elapsed+" rise "+rise+" lifted "+lifted+" rag "+this.actualRag);
            if this.experimental && powered && !lifted && elapsed>=0.35 && rise<0.15 && this.guardPed28!=() && !this.actualAir && !this.actualFall {
                this.yield28("ground stall",now);
            }
            this.launchTest=();this.launchChecked=true;
        }
    }
    this.priorPoint=this.bodyPoint;this.priorAt=now;this.priorMode=mode;
    this.priorDrive=owner;
    this.priorCmd=if moving {this.driveV} else if owner=="release" {this.releaseV} else {()};
}
