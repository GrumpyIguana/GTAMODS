fn ownerInit() {
    this.camState="NATIVE_GAMEPLAY";this.camRequest=this.camState;
    this.camSample=0.0;this.armPose="relaxed";
    this.cineCheck=native_exists("0xCE552407408387F8");
}
fn cameraState(state,reason) {
    if state!=this.camState {
        log("HL362 owner "+this.camState+" -> "+state+" requested "+this.camRequest+" reason "+reason);
        this.camState=state;this.camSample=0.0;
    }
}
fn yieldCamera(reason) {
    this.camRequest="NATIVE_GAMEPLAY";
    if this.fpId!=0 || this.camState=="STABILIZED_TRAVERSAL" {this.cameraState("RESTORE_GAMEPLAY",reason);}
    this.endOrbit();
    this.cameraState("NATIVE_GAMEPLAY",reason);
}
fn hybridCamera(ped,pos,now) {
    if this.musicLoadingCheck && native_bool("0x6F9A64F38E2B40A7",[]) {this.yieldCamera("loading");return;}
    if this.cineCheck && native_bool("0xCE552407408387F8",[]) {this.yieldCamera("cinematic");return;}
    if !this.bodyValid {return;}
    this.camRequest="STABILIZED_TRAVERSAL";
    if this.fpId!=0 {
        if !native_bool("0x89B028FBEAC52BA8",[this.fpId]) {
            this.yieldCamera("camera destroyed");this.camRequest="STABILIZED_TRAVERSAL";this.fpRetry=0.0;
        } else if !native_bool("0x3AC92C60BBEA0759",[this.fpId]) {
            if !native_bool("0xB7CB1BED799F158E",[]) {this.yieldCamera("another director");return;}
            // Reuse the original camera and angles after a gameplay takeover.
            native("0x1B6BD1B0CCD7EE98",[true,false,0,true,false,0]);
            log("HL362 reclaim gameplay camera");
        }
    }
    this.eyeFrame(ped,pos,this.bodyDt,now);
    if this.fpId==0 {this.cameraState("NATIVE_GAMEPLAY","waiting for gameplay");return;}
    this.cameraState("STABILIZED_TRAVERSAL","Highline active");
    if now>=this.camSample {
        this.camSample=now+0.65;
        let actual=native_vec3("0x13D4BE90ACAD1FDA",[]);
        log("HL362 owner "+this.camState+" requested "+this.camRequest+" rendered "+actual+
            " target "+this.fpEye+" rag "+this.actualRag+" pose "+this.armPose);
    }
}
// Arm presentation samples only eye velocity, the input edges and solver telemetry.
fn handState(link,age,miss,drop,now) {
    if this.cast!="IDLE" {
        if this.cast=="THROWING" || this.cast=="RELEASE" || this.cast=="RECOVERY" {return "fire throw";}
        return "fire charge";
    }
    if age<0.12 && (link || miss) {return "web cast";}
    if link {
        if now-this.vmCatch<0.11 {return "attach";}
        if this.live.motor {return "retract";}
        if this.live.taut && this.vmLoad>0.55 {return "tension";}
        return "swing";
    }
    if !miss && drop<0.2 {return "release";}
    if now-this.vmLand<0.24 {return "land";}
    if this.vmAir {return "freefall";}
    "relaxed"
}
fn loadedGrip(load,effort) {
    limit(0.62+0.29*load+0.09*effort,0.0,1.0)
}