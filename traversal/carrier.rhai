// P32. Only the owned async result may be hidden, frozen or positioned.
fn initRide() {
    this.rideReason="";this.rideNote="";this.rideSpeed=0.0;this.rideSample=();this.rideSampleAt=0.0;
    this.rideAuto=false;this.rideRead=false;this.rideHud=false;this.rideVerified=false;
    this.rideReport="";this.rideReportAt=0.0;this.rideAnimError="";
    this.rideBlocked=false;this.platform=();this.ridePed=();this.rideMode=false;this.riding=false;
    this.rideModel=6930548170662888139;this.rideStage="off";this.rideAnim=false;
    this.rideState="";this.rideBlend=0.0;this.rideUntil=0.0;this.rideRecover=0;this.rideFail=0;
    this.landingRow=22;this.rideLanding=0.0;this.rideProbe=0.0;this.rideTravel=0.0;
}
fn dropRide(reason) {
    if this.rideMode || this.platform!=() {
        try {carrier_remove();} catch {log("P32 remove failed");}
        try {native("0xD742B065B5269106",[this.rideModel]);} catch {}
        log("P32 "+reason);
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
    log("P32 handoff "+reason+" travel "+this.rideTravel+" v "+v);
}
fn retireRide(reason) {
    if this.riding {
        this.dismount(reason);
        if this.live.linked {this.stride=true;this.restore(false);}
    }
    this.stopRideClip();this.dropRide(reason);
}
fn rememberRide(value) {
    let data=load_data();
    if data.contains("carrierP32") && data.carrierP32==value {return;}
    data.carrierP32=value;
    if !save_data(data) {notify("P32 preference save failed");}
}
fn failRide(why) {
    this.retireRide(why);this.rideReason=why;this.rideStage="failed";this.rideHud=true;
    notify("P32 FAILED | "+why+" | F2 retry / F4 original");
    log("P32 FAILED "+why);
}
fn startRideMode(ped,now) {
    this.rideAuto=false;this.rideHud=true;
    this.rideReason="";this.rideNote="";this.rideAnimError="";this.rideSample=();this.rideVerified=false;
    if !localSession(ped) {this.failRide("offline on foot only");return;}
    if !this.canBrace {this.failRide("ragdoll control missing");return;}
    if this.previewOpen {this.closePreview();}
    if this.live.linked {this.restore(true);this.rideBlocked=true;}
    this.resetControl();this.resetStance();this.stances=false;this.experimental=false;this.modeEdge=false;
    for id in ["0xF7D1A79123E63D77","0xB5D931480F975EE7","0x42E65B68B32C7387","0xF848F103C6D37271","0x9DB903CF05D701C5",
        "0x622A2E49ED7C4747","0xD742B065B5269106","0x294E68AB82610485","0x53E25C7ADC65CCAE",
        "0x0121BBE16337CEB2","0x54F86920946442C7","0x4071352C9B321629","0xF6BAC47309907DF6",
        "0x37B27ED0E86B4B03","0xF0BA562555D0522C","0x805BFB3500369134","0x40A63F48119529C5",
        "0x6B68FAC1EAB5C3AD","0x5C8A0210F5D85AB9","0x5CE1AA79C886F927"] {
        if !native_exists(id) {this.failRide("missing "+id);return;}
    }
    if !native_bool("0xF848F103C6D37271",[this.rideModel]) {this.failRide("model unavailable");return;}
    this.rideAnim=true;this.rideMode=true;this.rideStage="loading";this.rideUntil=now+20.0;
    this.rideRequest=now;this.rideRetry=0;
    notify("P32 | Loading carrier and animation");
}
fn rideTick(ped,now) {
    if this.modeKeys!=0 || key_pressed("F11") {
        if this.rideMode {this.retireRide("mode changed");}
        this.rideAuto=false;this.rideStage="off";this.rideReason="";this.rideAnimError="";
        if this.rideHud {this.rememberRide(false);this.rideHud=false;}
        return;
    }
    if !this.rideMode && (key_pressed("F2") || this.rideAuto) {this.startRideMode(ped,now);}
    if !this.rideMode {return;}
    if !localSession(ped) {this.failRide("offline session ended");return;}
    if this.rideStage!="ready" && now>this.rideUntil {
        this.failRide(this.rideStage+" timeout "+this.rideNote);return;
    }
    if this.rideStage=="loading" && now>=this.rideRequest {
        this.rideRequest=now+0.25;
        native("0x9DB903CF05D701C5",[this.rideModel,false]);
        if !native_bool("0x622A2E49ED7C4747",[this.rideModel]) {this.rideNote="model streaming";return;}
        let below=diff(native_vec3("GET_ENTITY_COORDS",[ped,false]),vec3(0.0,0.0,7.0));
        if !finite(below) {this.failRide("nonfinite spawn point");return;}
        let reason=carrier_start(below);
        if reason!="" {
            if ["no active game TLS context","script program unavailable","previous task still draining","previous object still owned"].contains(reason) && this.rideRetry<6 {
                this.rideRetry+=1;this.rideNote=reason;return;
            }
            this.failRide(reason);return;
        }
        this.rideStage="creating";this.rideNote="awaiting object task";this.rideUntil=now+12.0;
        log("P32 requested at "+below);
    }
    if this.rideStage=="creating" {
        let status=carrier_status();
        if status=="waiting for original collector" {this.rideNote=status;return;}
        if status!="" {this.failRide(status);return;}
        let obj=carrier_result();
        if obj.valid {
            if !native_bool("0xD1F0E9882BD42914",[obj]) {this.rideNote="entity not registered";return;}
            if !native_bool("0x5C8A0210F5D85AB9",[obj]) {this.failRide("task returned non-object");return;}
            this.platform=obj;
            native("0xF7D1A79123E63D77",[obj,true,true]);
            native("0x37B27ED0E86B4B03",[obj,false]);
            native("0xF6BAC47309907DF6",[obj,false,false,false]);
            native("0x294E68AB82610485",[this.platform,true]);
            this.rideStage="ready";this.rideNote="";
        }
    }
    if this.rideStage=="ready" {
        if !native_bool("0xD1F0E9882BD42914",[this.platform]) {this.failRide("carrier destroyed");return;}
        if native_bool("0x805BFB3500369134",[this.platform]) {this.failRide("carrier still visible");return;}
        if !native_bool("0xF0BA562555D0522C",[this.platform]) {this.failRide("carrier collision active");return;}
        if !this.rideVerified {
            this.rideVerified=true;this.rememberRide(true);notify("P32 READY | RT web + A reel");
        }
    }
    if this.riding {
        if ped!=this.ridePed || !native_bool("0x6B68FAC1EAB5C3AD",[ped,this.platform]) {
            this.failRide("attachment lost");return;
        }
        let measured=native_vec3("GET_ENTITY_COORDS",[ped,false]);
        let actual=native_vec3("GET_ENTITY_COORDS",[this.platform,false]);
        let error=mag(diff(measured,this.ridePos));
        let rag=native_bool("0xA7E3A4AAB81B1688",[ped]);
        if rag || !finite(actual) || !finite(measured) || error>1.5 || mag(diff(actual,this.ridePos))>0.75 {
            this.rideFail+=1;
            if this.rideFail>=3 {this.failRide(if rag {"native ragdoll"} else if !finite(actual) || !finite(measured) {"invalid position"} else if error>1.5 {"player tracking error"} else {"carrier position rejected"});return;}
        } else {this.rideFail=0;}
        this.rideTravel=mag(diff(measured,this.rideOrigin));
    }
}
fn rideDisplay(now) {
    if !this.rideHud || !this.enabled || this.actor==() {return;}
    let p=native_vec3("GET_ENTITY_COORDS",[this.actor,false]);
    if this.rideSample==() || now-this.rideSampleAt>=0.12 {
        let dt=now-this.rideSampleAt;
        this.rideSpeed=if this.rideSample!=() && dt>0.0 && dt<0.5 {mag(diff(p,this.rideSample))/dt} else {0.0};
        this.rideSample=p;this.rideSampleAt=now;
    }
    let stage=if this.riding {"ATTACHED"} else if this.rideStage=="creating" {"LOADING"} else {this.rideStage.to_upper()};
    let anim=if this.rideAnimError!="" {"FAILED"} else if this.rideState!="" && this.clipSent && this.clipStatus=="Phase advancing" {"ACTIVE"} else {"INACTIVE"};
    let pose=if this.rideState=="" {"-"} else {this.rideState};
    let rag=if native_bool("0xA7E3A4AAB81B1688",[this.actor]) {"YES"} else {"NO"};
    let why=if this.rideReason!="" {this.rideReason} else if this.rideAnimError!="" {this.rideAnimError} else {"-"};
    let speed=(this.rideSpeed*10.0).round()/10.0;
    let line="CARRIER: "+stage+"  ANIMATION: "+anim+"  RAGDOLL: "+rag;
    draw_text(line,0.032,0.74,#{size:15});
    draw_text("POSE: "+pose+"  ACTUAL: "+speed+" m/s  "+this.rideNote,0.032,0.765,#{size:15});
    draw_text("FAILURE: "+why,0.032,0.79,#{size:15});
    let tag=line+" "+pose+" "+why+" "+this.rideNote;
    if tag!=this.rideReport || (this.riding && now>=this.rideReportAt) {
        log("P32 "+tag+" m/s "+speed+" at "+p+" solver "+this.live.v);
        this.rideReport=tag;this.rideReportAt=now+0.75;
    }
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
    if !this.rideMode || this.rideStage!="ready" {return false;}
    if this.actualRag {this.failRide("already ragdolling; retry standing");return false;}
    if native_bool("0x40A63F48119529C5",[ped]) {this.failRide("player already attached");return false;}
    this.stopRideClip();
    let p=this.live.p;
    this.rideYaw=carrier_heading(this.dir);this.rideTilt=0.0;
    this.ridePlace(p,this.live.v,0.0);
    this.rideVisible=native_bool("0x805BFB3500369134",[ped]);
    this.rideCollision=!native_bool("0xF0BA562555D0522C",[ped]);
    if !this.rideVisible || !this.rideCollision {this.failRide("player hidden or noncolliding");return false;}
    this.ridePed=ped;this.riding=true;this.rideOrigin=p;this.rideProbe=0.0;this.rideFail=0;
    this.rideTravel=0.0;this.rideRelease= -1.0;
    native("0xA95AB1D54ED7C88F",[ped,false]);
    native("0x54F86920946442C7",[ped,this.platform,-1,zero(),zero(),false,false,false,false,2]);
    if !native_bool("0x6B68FAC1EAB5C3AD",[ped,this.platform]) {
        this.dismount("attach failed");this.failRide("attachment rejected");return false;
    }
    log("P32 attached "+p);true
}
