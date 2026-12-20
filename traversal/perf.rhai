// Times cover synchronous script work only, in microseconds.
// Counts: steer edges, zeros while active, stick channel changes, LT gaps,
// digital LT starts, LT source edges, pose edges, tumble frames, linked frames, linked reversals below 50 ms.
fn initStats() {
    this.profileId=();this.sample=false;this.rows=[];this.countdown=0;
    this.flushAt=seconds()+4.0;this.lastLogUs=0;this.detailUntil=seconds()+60.0;
}
fn flushStats() {
    if this.rows.len()==0 {return;}
    let report="HLPerf1 "+this.lastLogUs+" "+(this.lostTime*1000000.0).round().to_int()+" "+this.counts+" "+this.rows;
    let t=seconds();log(report);this.lastLogUs=((seconds()-t)*1000000.0).round().to_int();
    this.rows=[];this.lostTime=0.0;this.counts=[0,0,0,0,0,0,0,0,0,0];
}
fn tick() {
    let startTime=seconds();
    if this.cfg.diagnosticMode && startTime>=this.detailUntil {this.cfg.diagnosticMode=false;}
    this.sample=this.cfg.performanceLogging && this.countdown<=0;
    if this.sample {
        this.cost=[0,0,0,0,0,0,0,0,0,0,0];
        this.countdown=if this.cfg.diagnosticMode {2} else {7};
    }
    this.countdown-=1;
    this.bodyValid=false;this.alignment=();this.wristError=();this.armUs=0;this.releasedNow=false;
    this.sunFrame=false;
    this.travelTick(startTime);
    if this.vmOK && this.fpId!=0 {
        try {this.handFrame(startTime);} catch (err) {this.vmOK=false;log("P34 presentation fallback "+err);}
    }
    if this.rideMode {
        if !this.enabled || this.actor==() {this.retireRide("inactive");}
        else if this.rideAnim {
            try {this.rideClips(startTime);} catch (err) {this.stopRideClip();this.rideAnim=false;this.rideAnimError="clip error "+err;log("P32 "+this.rideAnimError);}
        }
    }
    if this.rideHud {this.rideDisplay(startTime);}
    if this.enabled && this.bodyValid {this.bodyFrame(startTime);}
    // Sample the free hand after this frame's web grip has been selected.
    if this.previewOpen || key_pressed("F11") {this.previewTick(startTime);}
    if this.sunFrame {this.solarTick(this.actor,this.sunRoot);}
    else if this.cast!="IDLE" || this.suns.len()>0 || this.bursts.len()>0 {this.clearSolar();}
    if this.musicOK {
        try {this.musicTick(startTime);} catch (err) {this.musicNext=startTime+4.0;log("Music signal retry "+err);}
    }
    if this.sample {
        let total=((seconds()-startTime)*1000000.0).round().to_int();
        this.cost[0]=if !this.enabled {0} else if !this.live.linked {1} else if this.live.motor {3} else {4};
        this.cost[1]=(if this.cfg.customCamera {0} else {1})+(if this.cfg.controlledSwingPose {0} else {2})+
            (if this.cfg.cameraSmoothing {0} else {4})+(if this.cfg.inputSmoothing {0} else {8})+(if this.cfg.diagnosticMode {16} else {0});
        this.cost[2]=total;this.rows.push(this.cost);
        if startTime>=this.flushAt || this.rows.len()>=32 {
            this.flushStats();this.flushAt=startTime+4.0;
        }
    }
}
