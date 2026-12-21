// Gameplay dictionaries belong to the controller, never to the preview UI.
fn warmSlots(now) {
    if now<this.dhWarm {return;}
    this.dhWarm=now+0.75;
    if this.dhCache.len()==0 {
        for row in this.dhRows {
            let key=joaat(row[0]);
            if !this.dhCache.contains(key) && native_bool("0xF280EAF2AC80BB34",[key]) {
                this.dhCache.push(key);native("0xCDE06B4B579D5D52",[key]);
            }
        }
    } else {
        for key in this.dhCache {
            if !native_bool("0xFF64BF35D8009017",[key]) {native("0xCDE06B4B579D5D52",[key]);}
        }
    }
}
fn releaseSlots() {
    for key in this.dhCache {try {native("0xAC5CC2B9B89CEBAF",[key]);} catch {}}
    this.dhCache=[];this.dhRows=[];
}
fn stopRideClip() {
    if this.dhIndex>=0 && this.clipPed==player() {
        try {native("0x2BF15FF56800C95E",[this.clipPed,this.dictKey,this.clipKey,-4.0]);} catch {}
    }
    this.dhIndex= -1;this.dhConfirmed=false;this.dhReaction=0.0;this.rideState="";this.dhCandidate="";
    this.dhLastPhase= -1.0;this.dhCycle=0.0;this.dhNextPlay=0.0;this.dhMiss=0;
}
fn monitorSlot(now) {
    if this.dhIndex<0 {return;}
    let playing=native_bool("0x593B6EB7211B62A3",[this.clipPed,this.dictKey,this.clipKey,3]);
    let phase=native_float("0x61D7758C9D8ADFC7",[this.clipPed,this.dictKey,this.clipKey]);
    if playing && phase>=0.0 && phase<=1.0 {
        if this.dhLastPhase>=0.0 && (phase>this.dhLastPhase+0.00001 || (this.clipLoop && this.dhLastPhase-phase>0.5)) {
            this.clipAdvance=now;this.dhMiss=0;
            if !this.dhConfirmed || now>=this.dhNextTrace {
                log("DH3 verified "+this.rideState+" phase="+phase+" owned="+this.riding);
                this.dhNextTrace=now+1.5;
            }
            this.dhConfirmed=true;
        }
        this.dhLastPhase=phase;
        if this.clipLoop {this.dhCycle=phase;}
    }
    if (!playing && now-this.dhPlayAt>0.20) || now-this.clipAdvance>0.48 {
        log("DH3 interrupted "+this.rideState+" phase="+phase+" playing="+playing);
        this.dhIndex= -1;this.dhConfirmed=false;this.dhMiss+=1;
        this.dhNextPlay=now+limit(0.04*this.dhMiss,0.04,0.6);
    }
}
fn rideClips(now) {
    if !this.rideAnim || !this.rideMode || now<this.dhAnimAt {return;}
    this.dhAnimAt=now+0.022;
    if !this.riding && now>=this.rideLanding {if this.rideState!="" {this.stopRideClip();}return;}
    this.monitorSlot(now);
    let state="freefall";let index=0;
    let v=this.live.v;
    if !this.riding {state="landing";index=this.landingRow;}
    else if now<this.dhReaction {state="impact";index=17;}
    else if this.live.linked {
        let axis=unit(diff(this.live.anchor,this.live.p));
        let f=if mag(horizontal(v))>2.0 {unit(horizontal(v))} else {this.dir};
        let arc=dot(axis,f);let side=dot(axis,vec3(f.y,-f.x,0.0));
        if now<this.dhCast {state="cast";index=if axis.z>=0.0 {6} else {7};}
        else if this.live.motor {state="powered";index=1;}
        else if mag(v)<(if this.rideState=="hang" {3.5} else {2.3}) {state="hang";index=2;}
        else if arc>(if this.rideState=="dive" {0.79} else {0.87}) {state="dive";index=9;}
        else if arc<(if this.rideState=="rise" {-0.79} else {-0.87}) {state="rise";index=10;}
        else if arc>(if this.rideState=="descending" {0.28} else {0.36}) {state="descending";index=4;}
        else if arc<(if this.rideState=="ascending" {-0.28} else {-0.36}) {state="ascending";index=3;}
        else if side>(if this.rideState=="right" {0.32} else {0.42}) {state="right";index=12;}
        else if side<(if this.rideState=="left" {-0.32} else {-0.42}) {state="left";index=11;}
        else {state="bottom";index=8;}
    } else if now<this.rideRelease {state="release";index=if v.z>8.0 {14} else if v.z< -3.0 {15} else {5};}
    else if v.z> -30.0 {state="float";index=13;}

    if state!=this.dhCandidate {this.dhCandidate=state;this.dhSince=now;}
    if this.dhIndex==index || now<this.dhNextPlay {return;}
    let looping= !["cast","release","impact","landing"].contains(state);
    if this.dhIndex>=0 && looping && (now-this.dhSince<0.065 || now-this.dhPlayAt<0.13) {return;}
    let row=this.dhRows[index];let dict=joaat(row[0]);let clip=joaat(row[1]);
    if !native_bool("0xFF64BF35D8009017",[dict]) {return;}
    if this.dhIndex>=0 && !this.dhConfirmed {log("DH3 unverified transition "+this.rideState+" phase="+this.dhLastPhase);}
    let phase=if looping {this.dhCycle} else {0.0};
    play_dh_clip(this.actor,dict,clip,looping,phase,if looping {0.32} else {0.16});
    this.clipPed=this.actor;this.dictKey=dict;this.clipKey=clip;this.clipLoop=looping;
    this.dhPlayAt=now;this.clipAdvance=now;this.dhLastPhase= -1.0;this.dhConfirmed=false;
    this.rideState=state;this.dhIndex=index;
    log("DH3 submitted "+state+" slot="+row[2]+" start="+phase);
}
