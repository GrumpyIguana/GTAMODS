// Preserve observed direction. Scale only plausible free-fall samples,
// never a reset, a stationary reading or a contradictory speed.
fn fallSpeed(measured,speed) {
    let sample=mag(measured);
    if sample>0.6 && speed>0.6 && speed<150.0 && abs(sample-speed)<0.12*speed {
        return scale(measured,speed/sample);
    }
    measured
}
// An engine contact can arrive before a capsule result. Recover only the
// velocity rejected twice by a solid during passive travel. No position
// correction or lasting plane. An ordinary catch and release are unchanged.
fn slideReaction(v,travel,period,solid,last) {
    if !solid || period<0.003 || period>0.06 || mag(v)<6.0 {return [v,()];}
    let observed=scale(travel,1.0/period);
    let lost=diff(v,observed);
    if !finite(observed) || mag(observed)>0.78*mag(v) || mag(lost)<4.0 {return [v,()];}
    let normal=unit(lost);
    if last==() || dot(normal,last)<0.92 {return [v,normal];}
    let outV=diff(v,scale(normal,limit(dot(v,normal),0.0,mag(lost))));
    [outV,()]
}
// Host adapter for the Swing profile. One velocity output owns movement.
// Read measured travel to reconcile engine impacts and free flight.
fn wipeQueries() {
    this.options=[];this.fan=[];this.ranked=[];this.fanAt= -10.0;this.look=zero();
    this.near=[];this.probes=[];this.forecast=[];this.forecastAt= -1.0;
}
fn clearPose() {
    this.poseUntil= -1.0;this.wristAt= -1.0;this.poseSampleAt=0.0;this.poseAt=();this.poseLead=();this.poseFree=();this.poseMode="";
    this.lead=0;this.armForward=();this.palmLocal=();this.poseLoad=();
}
fn pullObservation(pos,obs,air) {
    if this.attempt==() {return;}
    let d=this.attempt;
    d.obs=obs;d.radial=dot(obs,unit(diff(d.hit,pos)));
    if d.radial>d.fast {d.fast=d.radial;}
    if pos.z-d.p.z>d.rise {d.rise=pos.z-d.p.z;}
    if air && !d.wasAir {
        d.transitions+=1;
        if d.before==() {d.before=this.demand;d.awaiting=true;}
    }
    d.wasAir=air;this.attempt=d;
}
fn finishPull(pos,reason) {
    if this.attempt==() {return;}
    let d=this.attempt;
    let row="HL45 pull / "+reason+" start "+d.initial+" final "+this.paid+" min "+this.paid;
    row+=" retracted "+(d.initial-this.paid)+" peakTarget "+d.peak+" peakIn "+d.fast;
    row+=" takeoffBefore "+d.before+" after "+d.after+" airborneTransitions "+d.transitions;
    row+=" horizontal "+mag(horizontal(diff(pos,d.p)))+" rise "+d.rise+" outgoing "+d.obs;
    row+=" shortfalls "+d.blocked+" stalls "+d.stalls+" groundTicks "+d.assisted;
    log(row+" resets 1 reason "+reason);
    this.attempt=();this.demand=0.0;
}
fn start() {
    this.musicNext=0.0;this.musicLast="";this.musicBeat=0.0;this.musicCalm=0.0;
    this.musicOK=true;this.musicStarted=false;this.musicReadyAt=0.0;
    this.radioIndex= -1;this.radioCount=0;this.radioOn=false;this.radioUntil=0.0;
    this.radioOK=native_exists("0x0045375EEF69681D") && native_exists("0x3F95236C1750883B") && native_exists("0xAF1FE2180E9DF134");
    this.musicLoadingCheck=native_exists("0x6F9A64F38E2B40A7");
    for id in ["0xF6740262543ACD06","0x9C3A7C8B37E7C516"] {
        if !native_exists(id) {this.musicOK=false;log("Music unsupported "+id);}
    }
    this.initRide();this.initPreview();
    this.startGuard();
    this.attempt=();
    this.initFire();this.shotLog= -1.0;this.initOrbit();this.prepareStreet();this.owner=();this.enabled=false;this.ready=false;
    this.cfg=swingSettings();this.initStats();this.initBody();this.initControl();this.motorJ=0.0;this.residualJ=0.0;this.reconcileJ=0.0;this.controlJ=0.0;this.lossJ=0.0;this.setupJ=0.0;
    this.sinceEdge=1.0;this.rawStick=zero();this.moveSource=0;this.ltSource=0;this.quiet=0.0;this.ltGap=0.0;
    this.activeStick=false;this.counts=[0,0,0,0,0,0,0,0,0,0];this.lostTime=0.0;
    this.canRun=native_exists("0xE890D75D3AD79003");this.canSprint=native_exists("0xD3F03E97A81BA832");
    this.canFall=native_exists("0x0E3B205C046D5EFD");this.canSpeed=native_exists("0x5ACC207E04945AEF");
    this.canWake=native_exists("0x0F1DF8CF8EFCEE52");this.canSleep=native_exists("0x4D5F4AE35AED4C0E");
    this.hud=this.cfg.showHud;
    this.gameClock=native_exists("0x030EFF3E882056A7") && native_exists("0x582C0998B0981713");
    this.tickNo= -1;this.stamp=0;this.prevStick=zero();this.missed=0.0;this.interval=0.0;
    this.last=seconds();this.nextToggle= -1.0;this.rbAt= -1.0;this.leftAt= -1.0;this.wasRB=false;this.wasLeft=false;this.toggleUntil= -1.0;this.keyToggle=false;this.chordSince= -1.0;this.chordDone=false;
    this.dir=();this.lastDive=false;
    this.actor=();this.lastPos=();this.incoming=zero();this.freeAge=10.0;
    this.footJob=0;this.foot=();this.stride=false;this.rt=false;this.error=0.0;this.trace= -1.0;
    this.clearPose();this.wipeQueries();
    if !checkSettings(this.cfg) {notify("Highline settings invalid");return;}
    this.live=bodyState(zero(),zero(),this.cfg);
    this.lookY=joaat("INPUT_LOOK_UD");this.throttleKey=joaat("INPUT_AIM");this.boostTime=0.0;this.pressure=0.0;this.ltGap=0.0;this.ltSource=0;this.activeStick=false;this.quiet=0.0;
    this.moveX=joaat("INPUT_MOVE_LR");this.moveY=joaat("INPUT_MOVE_UD");
    this.nativePress=native_exists("0x6A8DA5B50C5DE432");
    this.attack=joaat("INPUT_ATTACK");this.altAttack=joaat("INPUT_ATTACK2");
    this.jump=joaat("INPUT_JUMP");this.sprint=joaat("INPUT_SPRINT");
    this.unboundMove=native_exists("0x13ADF63AA47B2F63");
    this.analog=native_exists("0xACD84A9C13C36472");
    this.project=native_exists("0x3374F13934AF2850");
    this.bones=native_exists("0xBF1794B1E83F8039");
    this.ik=native_exists("0x903113263CD8863E");
    this.poseLocal=native_exists("0xD3651963B68394E5");
    this.poseHeld=false;this.poseNext= -1.0;
    this.yaw=native_exists("0x91D0AAF83DCF226A");
    // All hashes are checked against the local SDK when bundling.
    for id in ["GET_ENTITY_COORDS","0x91692E90E3664484","0x5EF7C058F31248D7","0xEB31C3C7A18DFDD6",
        "0xC22B06F181160A27","0x7075537FD7A862E4","0xAEF704E212175383",
        "0xD1F0E9882BD42914","0xF863094301664992","0x7A22D9359FD97A42","0x13D4BE90ACAD1FDA",
        "0x18AFB44582A4E077","0xA7E3A4AAB81B1688","0x0430B50DC8065BD9","0xB68DFF497791C813"] {
        if !native_exists(id) {log("Missing required binding "+id);notify("Highline unavailable. See RhaiHook.log");return;}
    }
    for k in ["PAD_LT","PAD_RB","PAD_LEFT","PAD_RIGHT","F1","F2","F3","F4","F5","F8","MOUSELEFT","PAD_RT","PAD_A","PAD_LB","PAD_DOWN","SPACE","SHIFT","F6","F7"] {key_down(k);}
    this.aimShown=false;this.webInput=false;this.commandId="";this.commandAt= -1.0;
    this.ready=true;
    log("HL29 fields seconds buttonsRT1A2LT4 rawLT appliedLT air falling rag phase linked rootForward rootUp omegaEstimated omegaRequest rootTiltRad wristDot measuredV requestedV dt poseUs winchJ residualJ reconcileJ controlsJ frameMs brace catchJ setupJ length reel tension vehicle ikMode stabilize pose tuning selectedMode controlPose observedTask priorOwner priorMode priorCmd displacement trackingError contact fallback ikAge stance targetUp wristErrorM angularCorrection");
    // A persisted launcher command is not a fresh toggle.
    let initial=load_data();
    if initial.contains("switchId") {this.commandId=initial.switchId;}
    this.readSwitch();
    notify("P34.8 | Highline OFF | RB + D-pad Left to enter first person");
    log("Highline 4.4-L5-P34.8 Locking Winch ready / continuous / Hz "+this.cfg.hz+" / reel limit "+this.cfg.boostSpeed);
}
// Native gravity takes over after RT up. Ease only excessive upward speed.
fn trimRise(v,c) {
    let extra=v.z-c.releaseRiseKnee;
    if extra<=0.0 {return v;}
    vec3(v.x,v.y,c.releaseRiseKnee+extra/(1.0+extra/c.releaseRiseRange))
}
fn restore(release) {
    if this.riding && !release {this.dismount("reset");this.stride=true;}
    if !release && this.rideMode && (!this.enabled || this.actor!=player() || in_vehicle()) {this.dropRide("reset");}
    if !release {this.resetControl();}
    this.pin=();this.pinVelocity=zero();
    this.fireAt= -1.0;this.gun=0;
    this.boostTime=0.0;this.pressure=0.0;this.ltGap=0.0;this.ltSource=0;this.activeStick=false;this.quiet=0.0;
    if this.owner==() {if !release {this.resetFlight();}return;}
    this.finishPull(this.seatedAt,"stop");
    let who=this.owner;
    let b=this.live;
    let v=b.unhook();
    b.g=vec3(0.0,0.0,-this.cfg.gravity);b.a=b.g;
    if this.riding {this.dhSweep=();this.transition("RELEASED","RT up");this.rideRelease=seconds()+0.32;this.ridePos=b.p;}
    // Restore per-actor gravity on RT up, shutdown, script reload, and
    // invalid gameplay transitions. No global physics changes.
    if !this.riding && !this.stride && native_bool("0xD1F0E9882BD42914",[who]) {
        native("0x5EF7C058F31248D7",[who,true]);
        // Reassert the measured exit velocity after returning gravity ownership.
        if release && this.exitReady && finite(v) {native("0x91692E90E3664484",[who,v]);}
        if this.brace {native("0xA95AB1D54ED7C88F",[who,true]);}
    }
    this.stride=false;this.owner=();this.live=b;
    this.freeAge=if release {0.0} else {10.0};this.releaseV=v;
    this.incoming=v;this.error=0.0;this.wipeQueries();
    this.wristAt= -1.0;this.palmLocal=();this.brace=false;
    if !release || this.bodyPhase=="ground" {this.resetFlight();}
    log("Detach / handoff "+release+" / velocity "+v);
}
fn stop() {this.endOrbit();this.retireRide("shutdown");this.closePreview();this.clearSolar();this.rounds=[];this.flushAir();this.flushStats();this.restore(true);this.resetControl();this.clearWall();this.releaseGuard();hide();}
// The gait flags can persist in open air. Require a recent walkable floor
// under the character and expire it on a miss or a change of location.
fn floorBelow(pos,now) {
    if this.foot==() {return false;}
    // The native may retire handles before a callback. Reuse the last
    // stationary footprint only when the actor has not left that spot.
    let stationary=this.stride && mag(diff(pos,this.foot.origin))<0.02;
    if now-this.foot.at> (if stationary {0.6} else {0.17}) {return false;}
    let d=diff(pos,this.foot.p);
    d.z>=0.42 && d.z<=1.25 && d.x*d.x+d.y*d.y<0.81
}
fn watchFloor(ped,pos,now) {
    if this.footJob!=0 {
        let r=readShape(this.footJob);
        if r[0]==1 && now-this.footSince<=0.1 {return;}
        // An expired query handle gives no new information. A clear
        // result or a steep face invalidates support immediately.
        this.footJob=0;
        if r[0]==0 || r[0]==2 {this.foot=();}
        if r[0]==2 && r[2].z>=0.7 && now-this.footSince<=0.1 {
            this.foot=#{p:r[1],normal:unit(r[2]),origin:this.footOrigin,at:this.footSince};
        }
    }
    // Do not re-cast against the same stationary footprint every frame.
    if this.stride && this.foot!=() && now-this.foot.at<0.09 && mag(diff(pos,this.foot.origin))<0.01 {return;}
    this.footOrigin=pos;this.footSince=now;
    this.footJob=worldRay(ped,pos,diff(pos,vec3(0.0,0.0,1.28)));
}
fn latch(ped,pos,hit,now) {
    let b=bodyState(pos,this.incoming,this.cfg);
    let attachPoint=hit.p;
    let speed=zero();
    if hit.pin!=() {
        let current=this.pinPosition(hit.pin);
        if current==() || mag(diff(current,hit.p))>8.0 || mag(diff(current,pos))<this.cfg.minLength {return;}
        let elapsed=now-hit.pinTime;
        if elapsed>0.001 {speed=cap(scale(diff(current,hit.p),1.0/elapsed),110.0);}
        attachPoint=current;b.v=diff(b.v,speed);
    }
    b.g=vec3(0.0,0.0,-this.cfg.swingGravity);
    if !b.bindLine(attachPoint) {return;}
    this.pin=hit.pin;this.pinVelocity=speed;
    this.towStart= -1.0;this.towTrace= -1.0;this.towActive=false;
    if this.pin!=() {
        b.v=plus(b.v,speed);b.sampleMotion();
        log("Vehicle web attached model "+this.pin.model+" offset "+this.pin.offset);
    }
    this.dhSweep=();this.dhCast=now+0.36;this.live=b;this.hook=b.anchor;this.face=hit.n;
    this.struck=now;this.trace=now;this.error=0.0;
    this.seed=sin(0.41*b.anchor.x+0.17*b.anchor.y+0.15*b.anchor.z)*3.14;
    if this.bodyPhase=="ground" {this.clearPose();}
    this.wipeQueries();
    this.liftLeft=0.0;this.launchPending=false;this.launchUntil= -1.0;this.lastLaunch= -10.0;this.seatedAt=pos;this.paid=b.length;this.plan=b.length;this.driveV=b.v;
    this.supported=false;this.demand=0.0;this.groundedDrive=false;this.stall=0.0;this.expected=pos;
    this.sinceEdge=1.0;this.steerInput=zero();this.phase=0.0;
    this.owner=ped;this.brace=false;this.exitReady=false;this.achieved=0.0;
    // An inward run or a supported standing start can leave the line unloaded.
    // Keep the game's gait, gravity and controls until the line engages.
    let resting=mag(this.incoming)<0.36;
    this.stride=!this.riding && this.pin==() && this.floorBelow(pos,now) && !native_bool("0xB68DFF497791C813",[ped])
        && !native_bool("0xA7E3A4AAB81B1688",[ped])
        && (resting || (radialSpeed(b)< -0.05 && ((this.canRun && native_bool("0xE890D75D3AD79003",[ped]))
          || (this.canSprint && native_bool("0xD3F03E97A81BA832",[ped])))));
    if this.experimental && (this.buttonA || this.actualAir || this.actualFall || this.actualRag) {this.hold28(ped);}
    this.strideFirst=true;
    if !this.stride {this.takePhysics(ped);}
    log("Attach / anchor "+b.anchor+" / length "+b.length+" / incoming "+this.incoming+" / v "+b.v);
}
fn takePhysics(ped) {
    if this.rideMode {
        if !this.rideTake(ped) && this.live.linked {this.deferRide("waiting for carrier",false,seconds());}
        return;
    }
    if this.experimental && (this.buttonA || this.actualAir || this.actualFall || this.actualRag) {this.hold28(ped);}
    native("0x5EF7C058F31248D7",[ped,false]);
    // Keep normal ground departure available. The controller needs the
    // falling state to hand movement to physics during takeoff.
    this.brace=!this.stances && !this.experimental && this.canBrace && native_bool("0xB68DFF497791C813",[ped]) && !native_bool("0xA7E3A4AAB81B1688",[ped]);
    if this.brace {native("0xA95AB1D54ED7C88F",[ped,false]);}
}
fn observeFree(ped,pos,dt) {
    if this.lastPos==() {this.lastPos=pos;return;}
    if this.interval>0.0 && abs(this.interval-dt)>0.0011 {dt=this.interval;}
    let measured=scale(diff(pos,this.lastPos),1.0/dt);
    this.incoming=measured;
    // Centered free-flight chord to endpoint velocity. Ignore flat or
    // disturbed samples instead of adding gravity a second time on chains.
    if this.freeAge>=0.22 && native_bool("0xB68DFF497791C813",[ped]) && measured.z< -0.5 {
        this.incoming=plus(measured,scale(this.live.g,0.5*dt));
    }
    if this.canFall && this.canSpeed
       && native_bool("0x0E3B205C046D5EFD",[ped]) && !native_bool("0xB68DFF497791C813",[ped]) {
        this.incoming=fallSpeed(measured,native_float("0x5ACC207E04945AEF",[ped]));
    }
    // Prefer the exact launch over the chord average during an immediate
    // airborne recast only when the observed motion agrees with it.
    if this.freeAge<0.22 && native_bool("0xB68DFF497791C813",[ped]) {
        this.freeAge+=dt;
        let v=plus(this.releaseV,scale(this.live.g,this.freeAge));
        if mag(diff(v,measured))<0.20+this.cfg.gravity*dt {this.incoming=v;}
        else {this.freeAge=10.0;}
    } else {this.freeAge=10.0;}
}
// Commit only actual winch travel. The next solver prediction is provisional.
fn settleCable(b,pos,period,now) {
    let d=mag(diff(pos,b.anchor));
    this.presentation=scale(diff(pos,this.seatedAt),1.0/period);
    let relative=if this.pin==() {this.presentation} else {diff(this.presentation,this.pinVelocity)};
    this.achieved=-dot(relative,unit(diff(pos,b.anchor)));
    let expected=if b.count>0 {plus(this.seatedAt,scale(this.driveV,period))} else {this.expected};
    let gap=mag(diff(pos,expected));
    this.error=gap;
    if b.motor {
        this.paid=limit(d,this.plan,this.paid);
        if d>this.plan+0.002 && this.plan<this.paid {
            this.stall+=period;
            if this.attempt!=() {this.attempt.blocked+=1;}
        } else {this.stall=0.0;}
    }
    let rejected=gap>0.003+period*0.3 || this.stall>0.04;
    // A fully rejected displacement cannot supply initial velocity
    // to the next step. Friction, gait changes and air flags never
    // reset the commanded rate. Limit drive work only on a hard stop.
    if b.motor && now>=this.launchUntil && this.plan<this.paid && mag(this.presentation)<0.001 && gap>0.00001 {
        b.reelSpeed=0.0;rejected=true;
    }
    if this.attempt!=() && this.stall>=0.04 && this.stall-period<0.04 {this.attempt.stalls+=1;}
    if rejected && period>0.0 && b.count>0 {
        let observed=this.presentation;
        if finite(observed) {
            // Measure error against the previous chord, not the next frame.
            // Preserve the solver's endpoint through small timing and pose noise.
            let residual=diff(observed,this.driveV);
            let withinTolerance=this.pin==() && !this.supported && mag(observed)>1.0 &&
                mag(residual)<limit(0.06*mag(this.driveV),0.65,2.5) && dot(observed,this.driveV)>0.0;
            if !withinTolerance {b.v=observed;}
        }
        // No accumulated error or delayed payout. Reconcile the body,
        // never derive commanded speed from the observed radial velocity.
    }
    b.length=this.paid;b.p=pos;b.clock=0.0;b.sampleMotion();
    this.seatedAt=pos;
    b
}
fn taskState(ped) {
    for pair in [["0xA7E3A4AAB81B1688","ragdoll"],["0xFF5F4068312543A6","jump"],
        ["0x0E3B205C046D5EFD","fall"],["0xB68DFF497791C813","air"],
        ["0xD3F03E97A81BA832","sprint"],["0xE890D75D3AD79003","run"],
        ["0xD464F8E521B3E7B4","walk"],["0x1070FE7F53D6DAC1","still"],
        ["0x4C80A64DFE011982","onFoot"]] {
        if native_exists(pair[0]) && native_bool(pair[0],[ped]) {return pair[1];}
    }
    "unknown"
}
fn engineSpeed(ped) {
    if this.canSpeed {return native_float("0x5ACC207E04945AEF",[ped]);}
    ()
}
// Only classify an existing contact after sustained failure to move.
// No predictive sweeps. Ground contact alone is not evidence of a wall.
fn confirmedWall(ped,pos,u,now) {
    if this.stall<0.18 || !native_exists("0x38B06F0020E78AE1") ||
       !native_bool("0x38B06F0020E78AE1",[ped]) {this.attempt.probe=0;return false;}
    if this.attempt.probe!=0 {
        let r=readShape(this.attempt.probe);
        if r[0]==1 && now-this.attempt.probed<0.10 {return false;}
        this.attempt.probe=0;
        if r[0]==2 && now-this.attempt.probed<0.10 && dot(r[2],u)< -0.25 &&
           r[2].z<0.65 && mag(diff(r[1],pos))<=this.cfg.bodyRadius+0.06 {return true;}
    }
    this.attempt.probe=worldRay(ped,pos,plus(pos,scale(u,this.cfg.bodyRadius+0.06)));
    this.attempt.probed=now;false
}
// Leave headroom below the observed engine limit. The cable may go slack
// when the body coasts faster than the motor. Never clip free velocity.
fn smoothDrum(b,c,requested,dt) {
    // Reserve enough cable for angular momentum and drum braking.
    // Stop adding power before a short radius amplifies sideways speed.
    let radius=mag(diff(b.p,b.anchor));
    let angular=mag(plane(b.v,radiusDir(b)))*radius;
    let ceiling=c.swingBudget;
    let reserve=max(c.minLength,angular/ceiling);
    let room=max(0.0,b.length-reserve);
    let remaining=max(c.minLength,b.length-requested*dt);
    let predicted=angular/remaining;
    let budget=sqrt(max(0.0,ceiling*ceiling-predicted*predicted));
    let brake=85.0;
    let next=sqrt(2.0*brake*room+brake*brake*dt*dt)-brake*dt;
    limit(requested,0.0,limit(next,0.0,budget))
}
// Active winch brake. Use actual distance, even when the line is slack.
// Ease into the final meters and leave sideways and outward motion alone.
fn brakeApproach(c,h) {
    let room=max(0.0,mag(diff(this.p,this.anchor))-c.minLength);
    let step=c.approachBrake*h;
    let speed=min(c.approachGain*room,sqrt(2.0*c.approachBrake*room+step*step)-step);
    let n=radiusDir(this);
    let excess= -dot(this.v,n)-speed;
    if excess>0.0 {
        this.v=plus(this.v,scale(n,min(excess,2.0*step)));
        this.sampleMotion();
    }
    this.reelSpeed=min(this.reelSpeed,speed);
    this.motorTarget=min(this.motorTarget,speed);
    speed
}
fn drive(ped,pos,dt,now,stick,dive,want) {
    let c=this.cfg;
    let air=this.actualAir;
    if want && this.attempt==() {
        this.attempt=#{hit:this.live.anchor,p:pos,initial:this.paid,blocked:0,assisted:0,peak:0.0,
            obs:zero(),radial:0.0,fast:0.0,rise:0.0,stalls:0,next:now,activated:false,probe:0,
            wasAir:air,transitions:0,before:(),after:(),awaiting:false};
        if this.cfg.diagnosticMode {log("HL45 A+ "+pos+" length "+this.paid);}
    }
    if this.stride {
        let g=this.live;
        let period=if this.interval>0.0 && abs(this.interval-dt)>0.0011 {this.interval} else {dt};
        if !this.strideFirst {
            let estimate=scale(diff(pos,this.seatedAt),1.0/period);
            if finite(estimate) && mag(estimate)<18.0 {g.v=estimate;}
        }
        this.strideFirst=false;
        this.seatedAt=pos;g.p=pos;g.sampleMotion();
        let idleAllowance=if mag(g.v)<0.36 {0.012} else {0.0001};
        let inside=mag(diff(pos,g.anchor))<=g.length+idleAllowance;
        let future=plus(pos,scale(g.v,dt));
        let resting=mag(g.v)<0.36;
        let clear=mag(diff(future,g.anchor))<g.length-0.00001 || resting;
        if !want && !dive && inside && clear && this.floorBelow(pos,now) && !native_bool("0xB68DFF497791C813",[ped])
            && !native_bool("0xA7E3A4AAB81B1688",[ped]) {
            g.tension=0.0;g.impulse=0.0;g.taut=false;
            g.a=scale(diff(g.v,this.live.v),1.0/period);
            this.live=g;this.error=0.0;
            this.displayLine(ped,pos,now,g,stick,dive,false,[],g.v);
            return;
        }
        // This sample already includes every elapsed ground interval.
        // Do not integrate them again on transition to the pendulum.
        this.stride=false;this.interval=0.0;
        if !inside {g.solveLimits(this.live.p,[]);g.sampleMotion();}
        this.live=g;this.takePhysics(ped);if this.rideMode && !this.riding {return;}
    }
    let period=if this.interval>0.0 && abs(this.interval-dt)>0.0011 {this.interval} else {dt};
    let b=this.live;
    if this.riding {
        this.presentation=b.v;this.seatedAt=b.p;this.paid=b.length;
        this.achieved= -radialSpeed(b);this.error=0.0;
    } else {b=this.settleCable(b,pos,period,now);}
    if c.bodyTelemetry {this.reconcileJ+=0.5*b.mass*(dot(b.v,b.v)-dot(this.live.v,this.live.v));}
    this.pullObservation(pos,this.presentation,air);
    // Solve in the moving contact frame; the host and release use world velocity.
    if this.pin!=() {b.v=diff(b.v,this.pinVelocity);b.sampleMotion();}
    let beforeSetup=dot(b.v,b.v);
    let edge=b.motor!=want;
    if edge {
        this.groundedDrive=false;this.stall=0.0;this.forecastAt= -1.0;
        this.launchPending=want && !air;this.pullAge=0.0;this.liftLeft=0.0;
        // Limit only powered reeling. Sample the remaining reach on each press.
        let reach=limit((mag(diff(b.anchor,pos))-c.minLength)/35.0,0.0,1.0);
        this.pullLimit=c.boostSpeed*(0.25+0.75*sqrt(reach));
        if this.pin!=() && want {
            // On a receding or approaching car A takes up slack, never pays out.
            b.length=limit(mag(diff(pos,b.anchor)),c.minLength,b.length);
        }
        b.setMotor(want,c);
        this.paid=b.length;
        if !want {
            this.launchUntil= -1.0;
            this.attempt.obs=b.v;
            this.finishPull(pos,"A-");
        }
        if this.cfg.diagnosticMode {log("Motor "+want+" / length "+b.length+" / v "+b.v);}
    }
    if want {
        // Change drum speed only. An already faster body can coast inward.
        let ramp=limit(this.pullAge/0.20,0.0,1.0);
        this.pullAge+=dt;
        let cruise=c.startReelSpeed+(c.baseReelSpeed-c.startReelSpeed)*ramp;
        let base=limit(cruise/c.boostSpeed,0.0,1.0);
        let boost=this.pressure*(0.70+0.30*this.boostTime/c.boostSeconds);
        c.reelAcceleration=c.poweredAcceleration+(c.boostAcceleration-c.poweredAcceleration)*this.pressure;
        let requested=this.pullLimit*(base+(1.0-base)*boost);
        if (air || this.actualRag || this.actualFall || mag(b.v)>30.0) && this.pin==() {
            requested=smoothDrum(b,c,requested,dt);
            if c.winchTuning {
                // Limit positive motor demand, never existing world speed.
                c.reelAcceleration=limit(c.reelAcceleration,0.0,c.winchAccel);
                let radialLoad=dot(b.tangent,b.tangent)/limit(b.length,c.minLength,1.0e6)+dot(b.g,radiusDir(b));
                let force=b.mass*limit(radialLoad+c.reelAcceleration,1.0,1.0e6);
                requested=limit(requested,0.0,c.winchPower/force);
            }
        }
        c.maximumReelSpeed=limit(b.reelSpeed-c.reelAcceleration*dt,requested,this.pullLimit);
    }
    let n=radiusDir(b);
    this.supported=!air && this.floorBelow(pos,now) &&
        !native_bool("0x0E3B205C046D5EFD",[ped]) && !native_bool("0xA7E3A4AAB81B1688",[ped]);
    this.groundedDrive=want && this.supported && n.z<0.0 && this.paid>c.minLength;
    let stopped=false;
    if want {
        // Contact can disengage the drum for a single sample. No latched
        // wall state, no use of historical takeoff flags for physics.
        stopped=!this.riding && this.confirmedWall(ped,pos,scale(n,-1.0),now);
        if this.groundedDrive && this.pin==() {
            // Maintain a bounded takeoff target while the ground controller
            // rejects the first command. No accumulated impulse or travel debt.
            let dist=mag(diff(b.anchor,pos));
            let first=this.launchPending && now-this.lastLaunch>0.35;
            if (first || now<this.launchUntil) && !stopped && b.anchor.z-pos.z>0.5 && dist>c.minLength+0.25 {
                if first {
                    this.launchPending=false;this.lastLaunch=now;this.launchUntil=now+0.60;this.liftLeft=2.0;
                    this.liftOrigin=pos;this.liftNormal=this.foot.normal;
                    this.liftRate=0.0;this.liftChecked=false;
                    if this.canWake {
                        native("0x0F1DF8CF8EFCEE52",[ped]);this.attempt.activated=true;
                    }
                }
                let up=this.liftNormal;
                let rise=dot(diff(pos,this.liftOrigin),up);
                if rise>=0.23 {this.launchUntil= -1.0;}
                else {
                    let room=dist-c.minLength;
                    let limitSpeed=limit(sqrt(2.0*c.reelAcceleration*room),0.0,this.pullLimit*c.launchSpeed/c.boostSpeed);
                    let inward=scale(n,-1.0);
                    let along=plane(inward,up);
                    let axis=if dot(inward,up)<0.97 && mag(along)>0.001 {
                        plus(scale(unit(along),sqrt(1.0-0.97*0.97)),scale(up,0.97))
                    } else {inward};
                    let speed=limit(c.launchSpeed*(0.25+0.75*sqrt(limit(room/90.0,0.0,1.0))),0.0,limitSpeed);
                    let closing=-radialSpeed(b);
                    if first {
                        this.liftRate=limit(closing+speed*dot(axis,inward),0.0,limitSpeed);
                        b.length=limit(dist,c.minLength,this.paid);this.paid=b.length;
                        if this.cfg.diagnosticMode {log("HL45 launch distance "+dist+" axis "+axis+" speed "+speed);}
                    }
                    // Limit forward drive until liftoff. Replace only the missing
                    // component in the upward tangent, preserving sideways motion.
                    c.maximumReelSpeed=limit(this.liftRate,0.0,c.maximumReelSpeed);
                    let rate=c.maximumReelSpeed;
                    let tangent=plane(up,n);
                    if mag(tangent)>0.001 {
                        let lift=unit(tangent);
                        let missing=dot(axis,lift)*speed-dot(b.v,lift);
                        if missing>0.0 {b.v=plus(b.v,scale(lift,missing));}
                    }
                    if rate>closing {b.v=plus(b.v,scale(inward,rate-closing));}
                    b.motorTarget=rate;b.reelSpeed=rate;b.sampleMotion();
                    if !this.liftChecked && now-this.lastLaunch>=0.10 {
                        this.liftChecked=true;if this.cfg.diagnosticMode {log("HL45 support after 100ms rise "+rise+" measured "+this.presentation);}
                    }
                }
            }
            this.attempt.assisted+=1;
            if !this.attempt.activated && this.stall>=0.08 && this.canSleep
               && !native_bool("0x4D5F4AE35AED4C0E",[ped]) && this.canWake {
                native("0x0F1DF8CF8EFCEE52",[ped]);this.attempt.activated=true;
            }
        }
    }
    if air || stopped {this.launchPending=false;this.launchUntil= -1.0;}
    if want && !this.supported && !stopped && this.pin==() && b.anchor.z>pos.z {
        let approach=b.brakeApproach(c,dt);
        c.maximumReelSpeed=min(c.maximumReelSpeed,approach);
    }
    let planes=if c.customCollisionPrevention {this.contactsAt(ped,pos,b.v,now)} else {[]};
    // Outside the constraint after a native impact, solve at the boundary.
    // Recover the gap by bounded radial velocity only. No position writes.
    let excess=limit(mag(diff(pos,b.anchor))-b.length,0.0,1.0e6);
    if excess>0.0 {b.p=plus(b.anchor,scale(n,b.length));}
    let origin=b.p;
    if stopped {
        b.motorTarget=limit(b.motorTarget+c.reelAcceleration*dt,0.0,c.maximumReelSpeed);
        b.motor=false;b.reelSpeed=0.0;
    }
    if air || native_bool("0xA7E3A4AAB81B1688",[ped]) || !this.supported {
        let gain=if c.inputSmoothing {blendGain(dt,c.steerTime)} else {1.0};
        this.steerInput=plus(this.steerInput,scale(diff(stick,this.steerInput),gain));
        if mag(this.steerInput)<0.0001 {this.steerInput=zero();}
        stick=this.steerInput;
    } else {this.steerInput=zero();stick=zero();}
    // A ground launch gets a fading upward force, never a height floor.
    // Integrate it through the rope solver so falling momentum survives.
    let gravity=b.g;
    if stopped || !want {this.liftLeft=0.0;}
    if this.liftLeft>0.0 {
        let k=limit((this.liftLeft-0.5*dt)/2.0,0.0,1.0);
        let gain=k*k*(3.0-2.0*k);
        let room=limit((b.anchor.z-pos.z)/4.0,0.0,1.0);
        b.g=plus(gravity,scale(this.liftNormal,7.5*gain*room));
        this.liftLeft=limit(this.liftLeft-dt,0.0,2.0);
    }
    // Carry the phase of the 120 Hz clock, not pending displacement.
    // Split at host observations so the outgoing velocity is current even
    // above 120 fps. Each fraction is consumed once. Bound work to 8 calls.
    let physicsAt=if this.sample {seconds()} else {0.0};
    let used=limit(dt,0.0,8.0*b.h-this.phase);
    this.lostTime+=dt-used;
    b.audit=c.bodyTelemetry;
    if b.audit {
        this.setupJ+=0.5*b.mass*(dot(b.v,b.v)-beforeSetup);
        b.windJ=0.0;b.catchJ=0.0;b.otherJ=0.0;b.driftJ=0.0;
    }
    let remain=used;
    for j in 0..8 {
        if remain<=1.0e-10 {break;}
        let h=limit(remain,0.0,b.h-this.phase);
        b.advance(c,stick,dive,planes,h);
        remain-=h;this.phase+=h;
        if this.phase>=b.h-1.0e-10 {this.phase=0.0;}
    }
    if b.audit {
        this.motorJ+=b.windJ;this.lossJ+=b.catchJ;this.residualJ+=b.driftJ;
        this.controlJ+=b.otherJ+b.mass*dot(diff(b.g,gravity),diff(b.p,origin));
        b.audit=false;
    }
    b.g=gravity;
    if this.sample {this.cost[3]+=((seconds()-physicsAt)*1000000.0).round().to_int();}
    if stopped {b.motor=true;}
    b.clock=0.0;
    let cmd=scale(diff(b.p,origin),1.0/used);
    if excess>0.0 {
        let room=limit(c.maximumReelSpeed+dot(cmd,n),0.0,c.maximumReelSpeed);
        cmd=diff(cmd,scale(n,limit(excess/(0.12+dt),0.0,room)));
    }
    if this.pin!=() {
        cmd=plus(cmd,this.pinVelocity);
        b.v=plus(b.v,this.pinVelocity);
        let assist=this.towDrive(ped,pos,b,cmd,want,stopped,now);
        cmd=plus(cmd,assist);b.v=plus(b.v,assist);b.sampleMotion();
    }
    if !finite(cmd) || !finite(b.v) {this.endOrbit();this.restore(false);this.enabled=false;return;}
    this.plan=b.length;this.expected=plus(pos,scale(cmd,dt));
    this.demand=b.motorTarget;
    if want {
        this.attempt.peak=this.demand;
        if this.attempt.awaiting {this.attempt.after=this.demand;this.attempt.awaiting=false;}
    }
    if this.riding {
        if this.pin!=() {b.p=plus(origin,scale(cmd,used));}
        this.driveV=cmd;this.exitReady=true;this.paid=b.length;
        if this.rideMove(ped,b,used,now) {
            this.displayLine(ped,pos,now,b,stick,dive,want,planes,cmd);
        }
        return;
    }
    // Preserve the predicted endpoint separately. Only observed motion
    // commits a shorter cable or supplies momentum to a release.
    b.length=this.paid;this.live=b;this.driveV=cmd;
    let writeAt=if this.sample {seconds()} else {0.0};
    for ctl in [this.moveX,this.moveY,this.jump,this.sprint] {
        native("0xF863094301664992",[0,ctl,true]);
    }
    this.checkWall(ped,pos,cmd,now);
    native("0x91692E90E3664484",[ped,cmd]);
    if this.sample {this.cost[4]+=((seconds()-writeAt)*1000000.0).round().to_int();}
    if this.cfg.diagnosticMode && want && now>=this.attempt.next {
        this.attempt.next=now+0.40;
        let row="HL45 target "+this.demand+" radialIn "+this.achieved+" req "+cmd+" obs "+this.presentation;
        row+=" stick "+stick+" channel "+this.moveSource+" LT "+this.pressure+" source "+this.ltSource;
        row+=" paid "+this.paid+" plan "+this.plan+" tension "+b.tension+" motorN "+b.motorForce;
        log(row+" support "+this.supported+" task "+this.taskState(ped)+" speedAfter "+this.engineSpeed(ped));
    }
    this.displayLine(ped,pos,now,b,stick,dive,want,planes,cmd);
}
fn displayLine(ped,pos,now,live,stick,dive,want,planes,cmd) {
    let poseBegin=seconds();
    let tumble=this.actualRag;
    let wrist=if this.fpId!=0 {()} else {this.sampleGrip(ped,pos,now,tumble)};
    if wrist!=() {this.alignment=dot(unit(wrist),unit(diff(this.hook,pos)));}
    let airborne=tumble || this.actualAir || this.actualFall;
    if airborne {this.poseUntil=now+0.11;}
    let trial=this.experimental && this.bypass=="" && !this.special28;
    if this.stances {this.stance=this.chooseStance(live.v,airborne);}
    if trial {this.controlPose=this.phase28(now,true,want,live.v);}
    let flight=(now<this.poseUntil || (trial && (want || now<this.controlUntil))) && !this.stride;
    this.counts[8]+=1;
    if tumble {this.counts[7]+=1;}
    let posed=false;
    if this.fpId==0 && !this.riding && this.cfg.airbornePosing && this.cfg.controlledSwingPose && flight && this.ik && !(this.stances && this.special28) && (!this.experimental || trial) {
        posed=this.airGrip(ped,pos,live,now,tumble);
        if !posed && this.poseAt!=() && now-this.poseAt<0.10 {posed=true;}
    }
    if !posed {this.poseAt=();this.poseMode="";}
    if this.cfg.diagnosticMode && posed && wrist!=() && now>=this.poseSampleAt {
        this.poseSampleAt=now+0.75;
        let desired=mag(this.poseLead);
        log("HL45 grip "+this.poseMode+" reach "+mag(wrist)+" targetReach "+desired+
            " alignment "+dot(unit(wrist),unit(diff(this.hook,pos))));
    }
    let palm=if this.fpId!=0 {
        if this.lead==0 {this.lead=4;this.handBone=7966;}
        this.eyePalm(1.0,0.52)
    } else if !this.riding && (posed || flight || (this.experimental && !trial)) {
        if wrist==() {()} else {plus(pos,wrist)}
    } else {this.aimGrip(ped,pos,wrist,now-this.struck,tumble)};
    this.armUs=((seconds()-poseBegin)*1000000.0).round().to_int();
    if this.sample {this.cost[8]+=this.armUs;}
    if this.project && palm!=() {
        // Draw at the measured hand even while the IK target is blending.
        let webAt=if this.sample {seconds()} else {0.0};
        if this.fpId!=0 {
            if !this.vmOK {this.eyeWeb(palm,live.anchor,now-this.struck,if live.taut {1.0} else {0.06},this.seed);}
        } else {silk(palm,live.anchor,now-this.struck,if live.taut {1.0} else {0.06},this.seed);}
        if this.sample {this.cost[7]+=((seconds()-webAt)*1000000.0).round().to_int();}
    }
    let hudAt=if this.sample {seconds()} else {0.0};
    if this.hud {this.showPhysics(live,pos,this.dir,stick,dive,want,now,planes);}
    let status=if want && (this.hud || this.cfg.diagnosticMode) {"PULL "+(live.reelSpeed*10.0).round()/10.0+" m/s  LT "+(this.pressure*100.0).round().to_int()+"%"} else if want {"PULL"} else if live.taut {"TAUT"} else {"SLACK"};
    if this.pin!=() {status=if want {"CAR GRAPPLE"} else if this.towActive {"TOW"} else {"CAR LINK"};}
    draw_text(status+"    |    A reel    LT boost    RB cannon    RT hold",0.327,0.89);
    if this.sample {this.cost[10]+=((seconds()-hudAt)*1000000.0).round().to_int();}
    if this.cfg.diagnosticMode && this.hud && now>=this.trace {
        log("Body / "+status+" / pos "+pos+" / velocity "+live.v+" / command "+cmd+" / length "+live.length+" / distance "+mag(diff(live.p,live.anchor))+" / tension "+live.tension+" / drift "+this.error);
        this.trace=now+0.65;
    }
}
// A new Highline session always starts on the normal F4 movement path.
// A manual mode or view choice lasts until the next deactivation.
fn defaultView() {
    if this.previewOpen {this.closePreview();}
    if this.rideMode {this.retireRide("Highline off");}
    this.rideHud=false;this.stances=false;this.experimental=false;
    this.firstPerson=false;this.dhAuto=true;this.fpRetry=0.0;
}
fn readSwitch() {
    let data=load_data();
    if data.contains("profileId") && data.profileId!=this.profileId {
        this.profileId=data.profileId;
        for name in ["bodyStabilization","airbornePosing","winchTuning","bodyTelemetry","customCamera","cameraSmoothing","controlledSwingPose","inputSmoothing","performanceLogging","diagnosticMode"] {
            if data.contains(name) && type_of(data[name])=="bool" {this.cfg[name]=data[name];}
        }
        if !this.cfg.customCamera && this.orbit!=0 {this.endOrbit();}
        if !this.cfg.airbornePosing {this.poseAt=();this.poseMode="";}
        if this.cfg.diagnosticMode {this.detailUntil=seconds()+60.0;}
    }
    if !data.contains("switchId") || data.switchId==this.commandId {return;}
    if data.mode!="on" && data.mode!="off" {return;}
    this.commandId=data.switchId;
    let on=data.mode=="on";
    if !on {this.endOrbit();this.defaultView();this.restore(true);this.resetControl();this.resetFlight();this.flushAir();}
    if this.enabled!=on {
        this.enabled=on;this.rt=false;this.lastPos=();this.actor=();this.wipeQueries();
    }
    let msg=if on {"Highline DH3 ON"} else {"Highline OFF | Normal controls"};
    notify(msg);log(msg+" / launcher switch");
}
// The hook exposes a digital LT; the game action carries analog pressure.
fn readThrottle(want,dt) {
    let down=this.buttonLT;
    let p=0.0;
    let source=this.rawSource;
    if down && want {
        if source!=0 {p=this.rawLT;}
        if source==0 {
            this.counts[3]+=1;this.ltGap+=dt;
            p=this.pressure;source=this.ltSource;
            if p<=0.0 && this.ltGap>=0.04 {p=1.0;source=3;this.counts[4]+=1;}
        } else {this.ltGap=0.0;}
        p=limit(p,0.0,1.0);
    } else {this.ltGap=0.0;}
    if source!=this.ltSource {this.counts[5]+=1;this.ltSource=source;}
    if down {native("0xF863094301664992",[0,this.throttleKey,true]);}
    this.pressure=p;
    this.boostTime=if p>0.0 {limit(this.boostTime+dt,0.0,this.cfg.boostSeconds)} else {0.0};
}
fn travelTick(now) {
    this.tickGuard();
    if !this.ready {return;}
    if !this.outside {
        if this.owner!=() || key_down("PAD_RT") || key_down("SPACE") {this.outside=true;}
        else {this.outdoor(player());}
    }
    let elapsed=now-this.last;this.frameMs=elapsed*1000.0;this.last=now;
    if now>=this.commandAt {this.commandAt=now+0.75;this.readSwitch();}
    let rb=key_down("PAD_RB");let left=key_down("PAD_LEFT");
    // Don't pair a pre-pause button with a new press on resume.
    if elapsed>0.50 || elapsed<0.0 {
        this.rbAt= -1.0;this.leftAt= -1.0;this.nextToggle= -1.0;
        this.chordSince= -1.0;this.chordDone=false;
    }
    // A level-sensitive recovery works even when a press edge was missed.
    let forceOn=false;
    if rb && left {
        if this.chordSince<0.0 {this.chordSince=now;}
        if !this.chordDone && now-this.chordSince>=1.0 {
            this.chordDone=true;forceOn=true;
        }
    } else {this.chordSince= -1.0;this.chordDone=false;}
    let rbEdge=(rb && !this.wasRB) || key_pressed("PAD_RB");
    let leftEdge=(left && !this.wasLeft) || key_pressed("PAD_LEFT");
    if rbEdge {this.rbAt=now;if this.cfg.diagnosticMode {log("HL44 RB down");}}
    if leftEdge {this.leftAt=now;if this.cfg.diagnosticMode {log("HL44 Left down");}}
    let combo=(leftEdge && (rb || now-this.rbAt<=0.22)) ||
              (rbEdge && (left || now-this.leftAt<=0.22));
    this.wasRB=rb;this.wasLeft=left;
    let f6=key_down("F6");
    let toggle=combo || (f6 && !this.keyToggle) || key_pressed("F6");
    this.keyToggle=f6;
    if now<this.toggleUntil {draw_text(if this.enabled {"HIGHLINE ON"} else {"HIGHLINE OFF"},0.43,0.78);}
    if forceOn {
        this.toggleUntil=now+2.0;this.nextToggle=now+0.24;
        if !this.enabled {
            this.enabled=true;this.outside=true;this.rt=false;
            this.lastPos=();this.actor=();this.wipeQueries();
        }
        notify("Highline ON | RT web");log("HL45 hold recovery ON");
    } else if toggle && now>=this.nextToggle {
        if combo {this.chordDone=true;}
        this.rbAt= -1.0;this.leftAt= -1.0;this.toggleUntil=now+2.0;this.nextToggle=now+0.24;this.endOrbit();this.defaultView();this.restore(true);this.resetControl();this.resetFlight();this.flushAir();this.enabled=!this.enabled;this.outside=true;
        this.rt=false;this.lastPos=();this.actor=();this.wipeQueries();
        notify(if this.enabled {"Highline ON | RT web | A reel | RB + Left to exit"} else {"Highline OFF"});
        log("Toggle / enabled "+this.enabled);return;
    }
    if key_pressed("F2") && !this.enabled {this.enabled=true;this.outside=true;this.rt=false;}
    if !this.enabled {this.clearSolar();this.rounds=[];this.webInput=false;return;}
    let poseKey=key_down("F8") || (rb && !left && key_down("PAD_RIGHT"));
    if poseKey && !this.poseHeld && now>=this.poseNext {
        this.poseNext=now+0.25;
        this.cfg.controlledSwingPose=!this.cfg.controlledSwingPose;
        this.poseAt=();this.poseMode="";this.poseLead=();this.poseFree=();
        let label=if this.cfg.controlledSwingPose {"Swing pose ON"} else {"Swing pose OFF | Original grip"};
        log(label);notify(label);
    }
    this.poseHeld=poseKey;
    if key_pressed("F7") || (rb && !left && key_pressed("PAD_DOWN")) {
        this.hud=!this.hud;this.forecastAt= -1.0;
        notify(if this.hud {"Physics debug ON"} else {"Physics debug OFF"});
    }
    let ped=player();
    if !ped.valid || in_vehicle() || native_bool("0x18AFB44582A4E077",[ped]) {
        if this.rideMode {this.dhAuto=true;}
        this.clearSolar();this.rounds=[];this.endOrbit();this.restore(false);this.actor=();this.lastPos=();this.rt=false;this.wipeQueries();return;
    }
    if this.actor!=ped {
        this.clearSolar();this.rounds=[];this.endOrbit();this.restore(false);this.actor=ped;this.lastPos=();this.freeAge=10.0;
        this.wipeQueries();this.rt=false;
    }
    if key_pressed("F1") {
        this.firstPerson=!this.firstPerson;this.endOrbit();this.fpRetry=0.0;this.wipeQueries();
        notify(if this.firstPerson {"DH3 first person"} else {"Third person"});
    }
    if key_pressed("F2") || key_pressed("F3") || key_pressed("F5") || key_pressed("F11") {
        if this.fpId!=0 {this.closeEyes();this.wipeQueries();}
    }
    if this.previewOpen && (key_pressed("F4") || key_down("F4")) {this.closePreview();}
    if key_pressed("F4") && (this.rideMode || this.stances || this.experimental) {this.fpRetry=0.0;}
    this.selectControl();
    if this.modeKeys!=0 || key_pressed("F11") {this.dhAuto=false;}
    if this.dhAuto && this.outside && !this.rideMode && !this.previewOpen && !this.live.linked && localSession(ped) {
        this.dhAuto=false;
        try {this.startRideMode(ped,now);} catch (err) {this.failRide("DH3 "+err);}
    }
    if this.rideMode || key_pressed("F2") || (this.rideHud && this.modeKeys!=0) {
        try {this.rideTick(ped,now);} catch (err) {if this.rideMode {this.deferRide("native error "+err,true,now);} else {this.failRide("native error "+err);}}
    }
    // Sample before disabling gunfire. The game can see a controller
    // even when the hook's separate XInput poll misses it.
    let trigger=key_down("PAD_RT");
    let source="RT";
    if !trigger && this.fpId!=0 {
        if key_down("MOUSELEFT") {trigger=true;source="mouse";}
        else if this.unboundMove && native_float("0x13ADF63AA47B2F63",[0,this.attack])>0.12 {
            trigger=true;source="game RT unbound";
        } else if this.analog && native_float("0xACD84A9C13C36472",[0,this.attack])>0.12 {
            trigger=true;source="game RT";
        } else if this.nativePress && native_bool("0x6A8DA5B50C5DE432",[0,this.attack]) {
            trigger=true;source="game attack";
        }
    }
    let held=trigger || key_down("SPACE");
    this.rideIntent(held);
    if !this.live.linked {
        marker(held,now);
        if !this.aimShown {log("P6c center reticle submitted");this.aimShown=true;}
    }
    if !this.cfg.handCannon && held && !this.webInput {
        let current=this.captureGun(ped);
        if current!=0 || (!native_bool("0xB68DFF497791C813",[ped]) && !native_bool("0xA7E3A4AAB81B1688",[ped])) {this.gun=current;}
    }
    if held!=this.webInput {
        this.webInput=held;
        if held {log(if trigger {"HL45 RT pressed via "+source} else {"HL45 Space pressed"});}
        else if !this.live.linked {log("HL45 released without anchor");}
    }
    // Only consume the shared trigger when an actual web command is read.
    if trigger {
        native("0xF863094301664992",[0,this.attack,true]);
        native("0xF863094301664992",[0,this.altAttack,true]);
    }
    // Suppress native jump before A-down, including anchor acquisition.
    if held {
        native("0xF863094301664992",[0,this.jump,true]);
        native("0xF863094301664992",[0,this.sprint,true]);
    }
    let want=key_down("PAD_A") || key_down("SHIFT");
    let readAt=if this.sample {seconds()} else {0.0};
    let pos=native_vec3("GET_ENTITY_COORDS",[ped,false]);
    if this.sample {this.cost[4]+=((seconds()-readAt)*1000000.0).round().to_int();}
    if !finite(pos) {this.endOrbit();this.restore(false);this.lastPos=();return;}
    this.interval=0.0;this.missed=0.0;
    if this.gameClock {
        let frame=native_int("0x030EFF3E882056A7",[]);
        let stamp=native_int("0x582C0998B0981713",[]);
        let gap=(stamp-this.stamp).to_float()*0.001;
        if this.tickNo>=0 && frame>this.tickNo && gap>=0.004 && gap<=0.12 && elapsed<0.2 {
            this.interval=gap;
        }
        this.tickNo=frame;this.stamp=stamp;
    }
    this.flameBudget=310;
    if this.rounds.len()>0 {
        let step=native_float("0xEB31C3C7A18DFDD6",[]);
        if step>0.0 && step<=0.12 && elapsed<0.25 {this.flyRounds(ped,step);}
    }
    // Fire is independent of RT, including the frame the cable is released.
    if key_pressed("F10") {
        this.cfg.solarShot=!this.cfg.solarShot;this.cast="IDLE";this.fireAt= -1.0;
        notify(if this.cfg.solarShot {"Solar Shot | RB"} else {"Hand cannon | RB"});
    }
    if this.suns.len()>0 || this.bursts.len()>0 || (this.cfg.solarShot && (rb || rbEdge || this.cast!="IDLE")) {
        this.sunFrame=true;this.sunRoot=pos;this.sunHeld=rb;this.sunEdge=rbEdge;
        this.sunBlocked=combo || left || key_down("PAD_DOWN") || key_down("PAD_RIGHT") ||
            key_pressed("PAD_DOWN") || key_pressed("PAD_RIGHT") || elapsed>=0.25 || elapsed<0.0;
    }
    if !this.cfg.solarShot && (rb || rbEdge || this.fireAt>=0.0) {
        let shortcut=combo || left || key_down("PAD_DOWN") || key_down("PAD_RIGHT") || key_pressed("PAD_DOWN");
        if elapsed<=0.25 && native_bool("0x0430B50DC8065BD9",[]) {
            this.swingFire(ped,pos,now,rb,rbEdge,shortcut);
        } else {this.fireAt= -1.0;}
    }
    if this.riding {pos=this.ridePos;}
    this.bodyPed=ped;this.bodyPoint=pos;
    let frameTime=native_float("0xEB31C3C7A18DFDD6",[]);
    this.bodyDt=if this.interval>0.0 {this.interval} else {frameTime};
    this.bodyValid=elapsed<0.25 && frameTime>0.0 && frameTime<=0.12 && native_bool("0x0430B50DC8065BD9",[]);
    this.actualAir=this.riding || native_bool("0xB68DFF497791C813",[ped]);
    this.actualFall=this.canFall && native_bool("0x0E3B205C046D5EFD",[ped]);
    this.actualRag=native_bool("0xA7E3A4AAB81B1688",[ped]);
    this.impactTick(ped,pos,now);
    this.buttonRT=held;this.buttonA=want;this.buttonLT=key_down("PAD_LT");
    if this.bodyValid && !this.riding {this.beforeMovement(now);}
    else {this.priorCmd=();this.priorPoint=();this.priorDrive="none";this.missTime=0.0;}
    this.rawLT=();this.rawSource=0;
    if this.buttonLT || this.inputBits>=4 {
        if this.unboundMove {
            this.rawLT=native_float("0x13ADF63AA47B2F63",[0,this.throttleKey]);
            if this.rawLT>0.01 && this.rawLT<=1.01 {this.rawSource=1;}
        }
        if this.rawSource==0 && this.analog {
            this.rawLT=native_float("0xACD84A9C13C36472",[0,this.throttleKey]);
            if this.rawLT>0.01 && this.rawLT<=1.01 {this.rawSource=2;}
        }
    }
    let useEyes=this.firstPerson && !this.stances && !this.experimental && !this.previewOpen && !key_pressed("F11");
    if !useEyes && this.fpId!=0 {this.closeEyes();}
    if useEyes && this.bodyValid {
        if this.orbit!=0 {this.endOrbit();}
        try {this.eyeFrame(ped,pos,this.bodyDt,now);}
        catch (err) {
            this.closeEyes();this.firstPerson=false;notify("P33 camera unavailable | F1 retry");log("P33 camera error "+err);
        }
    }
    if !held && this.live.linked {
        this.releasedNow=true;
        if this.bodyValid && this.orbit!=0 {
            let viewRot=native_vec3("0x7A22D9359FD97A42",[2]);
            if finite(viewRot) {this.airOrbit(ped,pos,viewRot,this.bodyDt,now);}
        }
        let h=frameTime;
        if this.interval>0.0 && abs(this.interval-h)>0.0011 {h=this.interval;}
        if !this.riding && h>0.0 && h<=0.12 && elapsed<0.25 && this.live.count>0 {
            let observed=scale(diff(pos,this.seatedAt),1.0/h);
            if finite(observed) {
                this.pullObservation(pos,observed,native_bool("0xB68DFF497791C813",[ped]));
                if this.live.motor {this.paid=limit(mag(diff(pos,this.live.anchor)),this.plan,this.paid);}
                // Use instantaneous solver momentum if the engine followed
                // its chord, otherwise preserve actual post-contact motion.
                if mag(diff(observed,this.driveV))>0.25 {
                    this.reconcileJ+=0.5*this.live.mass*(dot(observed,observed)-dot(this.live.v,this.live.v));
                    this.live.v=observed;
                }
                this.exitReady=true;
                if this.attempt!=() {this.attempt.obs=this.live.v;}
            }
        }
        this.finishPull(pos,if want {"RT-"} else {"A-/RT-"});
        if !this.stride && this.exitReady && this.live.v.z>this.cfg.releaseRiseKnee {
            let pre=this.live.v;
            this.live.v=trimRise(pre,this.cfg);
            log("RT rise m/s "+pre.z+" -> "+this.live.v.z);
        }
        log("HL45 RT- "+pos);
        let pending=this.fireAt;let equipped=this.gun;
        this.restore(true);
        this.fireAt=pending;this.gun=equipped;
        this.rt=false;this.lastPos=pos;return;
    }
    let dt=frameTime;
    let visible=native_bool("0x0430B50DC8065BD9",[]);
    if this.orbit!=0 && !visible {this.endOrbit();}
    if elapsed>0.25 || !(dt>0.0 && dt<=0.12) || !visible {
        if this.live.linked && dt>0.0 && dt<10.0 {this.lostTime+=dt;}
        this.fireAt= -1.0;this.lastPos=pos;return;
    }
    let rot=if this.fpId!=0 {this.fpAngles} else {native_vec3("0x7A22D9359FD97A42",[2])};
    let camera=finite(rot);
    if this.fpId!=0 {
        this.dir=facing(rot);
        if this.live.linked {marker(false,now);}
    } else if camera {
        let cameraAt=if this.sample {seconds()} else {0.0};
        this.airOrbit(ped,pos,rot,if this.interval>0.0 && abs(this.interval-dt)>0.0011 {this.interval} else {dt},now);
        if this.sample {this.cost[9]+=((seconds()-cameraAt)*1000000.0).round().to_int();}
        if this.orbit!=0 {
            if !this.live.linked {rot=native_vec3("0x7A22D9359FD97A42",[2]);}
            if this.live.linked {marker(false,now);}
        }
        this.dir=facing(rot);
    }
    else if this.dir==() {this.dir=vec3(0.0,1.0,0.0);}
    let gaitCheck=!this.live.linked && !want && !native_bool("0xB68DFF497791C813",[ped])
        && ((this.canRun && native_bool("0xE890D75D3AD79003",[ped]))
         || (this.canSprint && native_bool("0xD3F03E97A81BA832",[ped])));
    if gaitCheck || (held && (want || this.stride || !this.live.linked || !native_bool("0xB68DFF497791C813",[ped]))) {
        let floorAt=if this.sample {seconds()} else {0.0};
        this.watchFloor(ped,pos,now);
        if this.sample {this.cost[5]+=((seconds()-floorAt)*1000000.0).round().to_int();}
    } else {this.foot=();this.footJob=0;}
    let inputAt=if this.sample {seconds()} else {0.0};
    let axes=this.readMove(dt);let stick=moveDir(this.dir,axes);
    let dive=key_down("PAD_LB") || key_down("C");
    if this.sample {this.cost[6]+=((seconds()-inputAt)*1000000.0).round().to_int();}

    if this.live.linked && this.pin!=() && !this.updatePin(if this.interval>0.0 && abs(this.interval-dt)>0.0011 {this.interval} else {dt}) {
        log("Vehicle web lost target");this.restore(true);this.lastPos=pos;return;
    }
    if !held {this.rideBlocked=false;}
    if !this.live.linked {
        let sampled=this.lastPos!=();
        if this.riding {this.incoming=this.live.v;} else {this.observeFree(ped,pos,dt);}
        if held && !this.rt {this.wipeQueries();}
        let view=this.dir;
        if camera {
            view=scale(this.dir,cos(rot.x));view.z=sin(rot.x);
            let eye=if this.fpId!=0 {this.fpEye} else {native_vec3("0x13D4BE90ACAD1FDA",[])};
            if finite(eye) && mag(diff(pos,eye))<42.0 {
                let scanAt=if this.sample {seconds()} else {0.0};
                let hit=this.scanAnchors(ped,pos,eye,view,this.dir,stick,this.incoming,now,held);
                if this.sample {this.cost[5]+=((seconds()-scanAt)*1000000.0).round().to_int();}
                if hit!=() {
                    if this.project {
                        let xy=screen(hit.p);if xy!=() {bracket(xy[0],xy[1]);}
                    }
                    if held && sampled && ((!this.rideMode && this.rideStage!="failed" && !this.dhAuto) || (this.rideVerified && this.dhIntent && !this.actualRag)) && !this.rideBlocked {this.latch(ped,pos,hit,now);}
                }
            }
        }
        if !this.live.linked {
            let promptAt=if this.sample {seconds()} else {0.0};
            if this.hud {this.showPhysics(bodyState(pos,this.incoming,this.cfg),pos,view,stick,dive,want,now,[]);}
                    draw_text(if held {"WEB INPUT ON  |  Seeking anchor"} else {"HIGHLINE ON  |  Hold RT to attach"},0.38,0.89);
            if this.sample {this.cost[10]+=((seconds()-promptAt)*1000000.0).round().to_int();}
        }
    }
    this.lastPos=pos;this.rt=held;
    if this.live.linked {
        if camera && this.orbit==0 && this.fpId==0 {marker(false,now);}
        let ltAt=if this.sample {seconds()} else {0.0};
        this.readThrottle(want,dt);
        if this.sample {this.cost[6]+=((seconds()-ltAt)*1000000.0).round().to_int();}
        if this.riding && this.dhSweep!=() {
            if this.dhSweep.body.motor==want {this.resumeSweep(ped,now);return;}
            this.dhSweep=();
        }
        this.drive(ped,pos,dt,now,stick,dive,want);
    } else if this.riding {
        if this.dhSweep!=() {this.resumeSweep(ped,now);} else {this.rideCoast(ped,dt,now);}
    }
}
