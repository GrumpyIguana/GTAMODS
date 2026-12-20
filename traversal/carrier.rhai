// P31. Only the owned async result may be hidden, frozen or positioned.
fn initRide() {
    this.rideBlocked=false;this.platform=();this.ridePed=();this.rideMode=false;this.riding=false;
    this.rideModel=6930548170662888139;this.rideStage="off";this.rideAnim=false;
    this.rideState="";this.rideUntil=0.0;this.rideRecover=0;this.rideFail=0;
    this.landingRow=22;this.rideLanding=0.0;this.rideProbe=0.0;this.rideTravel=0.0;
}
fn dropRide(reason) {
    if this.rideMode || this.platform!=() {
        try {carrier_remove();} catch {log("P31 remove failed");}
        try {native("0xD742B065B5269106",[this.rideModel]);} catch {}
        log("P31 "+reason);
    }
    this.platform=();this.rideMode=false;this.rideStage="off";
}
fn stopRideClip() {
    if this.rideState!="" {
        this.unplay();this.rideState="";this.rideLanding=0.0;
    }
}
fn dismount(reason) {
    if !this.riding {return;}
    let who=this.ridePed;let v=this.live.v;
    this.riding=false;this.ridePed=();this.brace=false;
    this.stopRideClip();
    if native_bool("0xD1F0E9882BD42914",[who]) {
        let attached=native_bool("0x40A63F48119529C5",[who]);
        let ours=attached && this.platform!=() && native_bool("0xD1F0E9882BD42914",[this.platform])
            && native_bool("0x6B68FAC1EAB5C3AD",[who,this.platform]);
        if ours {native("0x4071352C9B321629",[who,true,true]);}
        native("0xA95AB1D54ED7C88F",[who,true]);
        if ours || !attached {
            native("0xF6BAC47309907DF6",[who,this.rideCollision,true,false]);
            if this.rideVisible && !native_bool("0x805BFB3500369134",[who]) {native("0x37B27ED0E86B4B03",[who,true]);}
            if finite(v) {native("0x91692E90E3664484",[who,v]);}
        }
    }
    this.endOrbit();this.incoming=v;this.lastPos=();
    log("P31 handoff "+reason+" travel "+this.rideTravel+" v "+v);
}
fn retireRide(reason) {
    if this.riding {
        this.dismount(reason);
        if this.live.linked {this.stride=true;this.restore(false);}
    }
    this.stopRideClip();this.dropRide(reason);
}
fn startRideMode(ped,now) {
    if this.live.linked || this.experimental || this.stances || this.previewOpen {
        notify("P31 | Leave preview and select F4 while detached");return;
    }
    if !localSession(ped) || !this.canBrace {notify("P31 | Offline on foot only");return;}
    for id in ["0xB5D931480F975EE7","0x42E65B68B32C7387","0xF848F103C6D37271","0x9DB903CF05D701C5",
        "0x622A2E49ED7C4747","0xD742B065B5269106","0x294E68AB82610485","0x53E25C7ADC65CCAE",
        "0x0121BBE16337CEB2","0x54F86920946442C7","0x4071352C9B321629","0xF6BAC47309907DF6",
        "0x37B27ED0E86B4B03","0xF0BA562555D0522C","0x805BFB3500369134","0x40A63F48119529C5",
        "0x6B68FAC1EAB5C3AD","0x5C8A0210F5D85AB9","0x5CE1AA79C886F927"] {
        if !native_exists(id) {notify("P31 missing "+id);return;}
    }
    if !native_bool("0xF848F103C6D37271",[this.rideModel]) {notify("P31 | Model unavailable");return;}
    this.rideAnim=false;this.rideMode=true;this.rideStage="loading";this.rideUntil=now+15.0;
    native("0x9DB903CF05D701C5",[this.rideModel,false]);
}
fn rideTick(ped,now) {
    if this.modeKeys!=0 || key_pressed("F11") {
        if this.rideMode {this.retireRide("mode changed");}
        return;
    }
    if key_pressed("F2") {
        if this.rideMode {this.retireRide("off");notify("F4 | Original");return;}
        this.startRideMode(ped,now);
    }
    if !this.rideMode {return;}
    if !localSession(ped) {this.retireRide("offline only");return;}
    if key_pressed("INSERT") {
        this.rideAnim=!this.rideAnim;
        if !this.rideAnim {this.stopRideClip();}
    }
    if this.rideStage!="ready" && now>this.rideUntil {
        this.retireRide("timeout");notify("P31 timeout | F4");return;
    }
    if this.rideStage=="loading" && native_bool("0x622A2E49ED7C4747",[this.rideModel]) {
        let below=diff(native_vec3("GET_ENTITY_COORDS",[ped,false]),vec3(0.0,0.0,7.0));
        if !finite(below) || !carrier_start(below) {
            this.retireRide("spawn rejected");notify("P31 spawn unavailable | F4");return;
        }
        this.rideStage="creating";
    }
    if this.rideStage=="creating" {
        let obj=carrier_result();
        if obj.valid && native_bool("0xD1F0E9882BD42914",[obj]) && native_bool("0x5C8A0210F5D85AB9",[obj]) {
            this.platform=obj;
            native("0x37B27ED0E86B4B03",[obj,false]);
            native("0xF6BAC47309907DF6",[obj,false,false,false]);
            native("0x294E68AB82610485",[this.platform,true]);
            this.rideStage="ready";notify("P31 carrier ready | RT + A");
        }
    }
    if this.rideStage=="ready" && (!native_bool("0xD1F0E9882BD42914",[this.platform]) ||
       native_bool("0x805BFB3500369134",[this.platform]) || !native_bool("0xF0BA562555D0522C",[this.platform])) {
        this.retireRide("object lost");notify("P31 carrier lost | F4");return;
    }
    if this.riding {
        if ped!=this.ridePed || !native_bool("0x6B68FAC1EAB5C3AD",[ped,this.platform]) {
            this.retireRide("attachment lost");return;
        }
        let measured=native_vec3("GET_ENTITY_COORDS",[ped,false]);
        let actual=native_vec3("GET_ENTITY_COORDS",[this.platform,false]);
        let error=mag(diff(measured,this.ridePos));
        let rag=native_bool("0xA7E3A4AAB81B1688",[ped]);
        if rag || !finite(actual) || !finite(measured) || error>1.5 || mag(diff(actual,this.ridePos))>0.75 {
            this.rideFail+=1;
            if this.rideFail>=3 {this.retireRide("tracking rejected");notify("P31 tracking failed | F4");return;}
        } else {this.rideFail=0;}
        if now>=this.rideProbe {
            this.rideTravel=mag(diff(measured,this.rideOrigin));
            log("P31 measured "+measured+" predicted "+this.ridePos+" error "+error+" rag "+rag+" clip "+this.rideState+" v "+this.live.v);
            this.rideProbe=now+0.6;
        }
    }
    draw_text("F2 carrier "+this.rideStage+" | Insert clips "+this.rideAnim+" "+this.rideState,0.032,0.79,#{size:16});
}
fn ridePlace(p,v,h) {
    let yaw=this.rideYaw;
    if mag(horizontal(v))>1.0 {
        let delta=carrier_heading(v)-yaw;
        let change=limit(carrier_heading(vec3(-sin(delta),cos(delta),0.0)),-3.8*h,3.8*h);
        yaw+=change;
    }
    this.rideYaw=yaw;
    let pitch=limit(v.z/60.0,-0.34,0.34);
    this.rideTilt+=(pitch-this.rideTilt)*blendGain(h,0.20);
    native("0x53E25C7ADC65CCAE",[this.platform,p,false,false,true,-1.0]);
    native("0x0121BBE16337CEB2",[this.platform,vec3(this.rideTilt,0.0,yaw),2,false]);
    this.ridePos=p;
}
fn rideTake(ped) {
    if this.riding {return true;}
    if !this.rideMode || this.rideStage!="ready" || this.actualRag || native_bool("0x40A63F48119529C5",[ped]) {return false;}
    this.stopRideClip();
    let p=this.live.p;
    this.rideYaw=carrier_heading(this.dir);this.rideTilt=0.0;
    this.ridePlace(p,this.live.v,0.0);
    this.rideVisible=native_bool("0x805BFB3500369134",[ped]);
    this.rideCollision=!native_bool("0xF0BA562555D0522C",[ped]);
    if !this.rideVisible || !this.rideCollision {return false;}
    this.ridePed=ped;this.riding=true;this.rideOrigin=p;this.rideProbe=0.0;this.rideFail=0;
    this.rideTravel=0.0;this.rideRelease= -1.0;
    native("0xA95AB1D54ED7C88F",[ped,false]);
    native("0x54F86920946442C7",[ped,this.platform,-1,zero(),zero(),false,false,false,false,2]);
    if !native_bool("0x6B68FAC1EAB5C3AD",[ped,this.platform]) {
        this.dismount("attach failed");this.dropRide("F4 fallback");return false;
    }
    log("P31 attached "+p);true
}
