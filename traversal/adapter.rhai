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
fn skinPoint(palm,v,dt) {
    if dt<=0.0 || dt>0.055 || !finite(v) {return palm;}
    diff(palm,cap(scale(v,dt),1.05))
}
// Host adapter for the Swing profile. One velocity output owns movement.
// Read measured travel to reconcile engine impacts and free flight.
fn wipeQueries() {
    this.options=[];this.fan=[];this.ranked=[];this.fanAt= -10.0;this.look=zero();
    this.near=[];this.probes=[];this.forecast=[];this.forecastAt= -1.0;
}
fn clearPose() {
    this.lead=0;this.armForward=();this.palmLocal=();this.skipBone=false;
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
    this.attempt=();
    this.prepareRoof();this.owner=();this.enabled=false;this.ready=false;
    this.cfg=swingSettings();this.hud=this.cfg.showHud;
    this.gameClock=native_exists("0x030EFF3E882056A7") && native_exists("0x582C0998B0981713");
    this.tickNo= -1;this.stamp=0;this.prevStick=zero();this.missed=0.0;this.interval=0.0;
    this.last=seconds();this.nextToggle= -1.0;this.rbAt= -1.0;this.leftAt= -1.0;this.wasRB=false;this.wasLeft=false;this.toggleUntil= -1.0;this.keyToggle=false;
    this.dir=();this.lastDive=false;
    this.actor=();this.lastPos=();this.incoming=zero();this.freeAge=10.0;
    this.footJob=0;this.foot=();this.stride=false;this.rt=false;this.error=0.0;this.trace= -1.0;
    this.clearPose();this.wipeQueries();
    if !checkSettings(this.cfg) {notify("Highline settings invalid");return;}
    this.sim=bodyState(zero(),zero(),this.cfg);this.live=this.sim;
    this.moveX=joaat("INPUT_MOVE_LR");this.moveY=joaat("INPUT_MOVE_UD");
    this.attack=joaat("INPUT_ATTACK");this.altAttack=joaat("INPUT_ATTACK2");
    this.jump=joaat("INPUT_JUMP");this.sprint=joaat("INPUT_SPRINT");
    this.analog=native_exists("0xACD84A9C13C36472");
    this.project=native_exists("0x3374F13934AF2850");
    this.bones=native_exists("0xBF1794B1E83F8039");
    this.ik=native_exists("0x903113263CD8863E");
    this.yaw=native_exists("0x91D0AAF83DCF226A");
    // All hashes are checked against the local SDK when bundling.
    for id in ["GET_ENTITY_COORDS","0x91692E90E3664484","0x5EF7C058F31248D7","0xEB31C3C7A18DFDD6",
        "0xC22B06F181160A27","0x7075537FD7A862E4","0xAEF704E212175383",
        "0xD1F0E9882BD42914","0xF863094301664992","0x7A22D9359FD97A42","0x13D4BE90ACAD1FDA",
        "0x18AFB44582A4E077","0xA7E3A4AAB81B1688","0x0430B50DC8065BD9","0xB68DFF497791C813"] {
        if !native_exists(id) {log("Missing required binding "+id);notify("Highline unavailable. See RhaiHook.log");return;}
    }
    for k in ["PAD_RB","PAD_LEFT","PAD_RT","PAD_A","PAD_LB","PAD_DOWN","SPACE","SHIFT","F6","F7"] {key_down(k);}
    this.ready=true;
    notify("Highline Arc 4.4-L5 Locking Winch ready   |   RT web   |   RB + D-pad Left toggles");
    log("Highline 4.4-L5 Locking Winch ready / continuous / Hz "+this.cfg.hz+" / reel limit "+this.cfg.maximumReelSpeed);
}
fn restore(release) {
    if this.owner==() {return;}
    this.finishPull(this.seatedAt,"stop");
    let who=this.owner;
    let b=this.live;
    let v=b.unhook();
    // Restore per-actor gravity on RT up, shutdown, script reload, and
    // invalid gameplay transitions. No global physics changes.
    if !this.stride && native_bool("0xD1F0E9882BD42914",[who]) {
        native("0x5EF7C058F31248D7",[who,true]);
        // Reassert the measured exit velocity after returning gravity ownership.
        if release && this.exitReady && finite(v) {native("0x91692E90E3664484",[who,v]);}
        if this.brace {native("0xA95AB1D54ED7C88F",[who,true]);}
    }
    this.stride=false;this.owner=();this.live=b;this.sim=b;
    this.freeAge=if release {0.0} else {10.0};this.releaseV=v;
    this.incoming=v;this.error=0.0;this.clearPose();this.wipeQueries();
    log("Detach / handoff "+release+" / velocity "+v);
}
fn stop() {this.restore(true);hide();}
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
            this.foot=#{p:r[1],origin:this.footOrigin,at:this.footSince};
        }
    }
    this.footOrigin=pos;this.footSince=now;
    this.footJob=worldRay(ped,pos,diff(pos,vec3(0.0,0.0,1.28)));
}
fn latch(ped,pos,hit,now) {
    let b=bodyState(pos,this.incoming,this.cfg);
    if !b.bindLine(hit.p) {return;}
    this.live=b;this.sim=b;this.hook=b.anchor;this.face=hit.n;
    this.struck=now;this.trace=now;this.error=0.0;
    this.seed=sin(0.41*b.anchor.x+0.17*b.anchor.y+0.15*b.anchor.z)*3.14;
    this.clearPose();this.wipeQueries();
    this.seatedAt=pos;this.paid=b.length;this.plan=b.length;this.driveV=b.v;
    this.demand=0.0;this.groundedDrive=false;this.stall=0.0;this.expected=pos;
    this.owner=ped;this.brace=false;this.exitReady=false;this.achieved=0.0;
    // An inward run or a supported standing start can leave the line unloaded.
    // Keep the game's gait, gravity and controls until the line engages.
    let resting=mag(this.incoming)<0.36;
    this.stride=this.floorBelow(pos,now) && !native_bool("0xB68DFF497791C813",[ped])
        && !native_bool("0xA7E3A4AAB81B1688",[ped])
        && (resting || (radialSpeed(b)< -0.05 && ((native_exists("0xE890D75D3AD79003") && native_bool("0xE890D75D3AD79003",[ped]))
          || (native_exists("0xD3F03E97A81BA832") && native_bool("0xD3F03E97A81BA832",[ped])))));
    this.strideFirst=true;
    if !this.stride {this.takePhysics(ped);}
    log("Attach / anchor "+b.anchor+" / length "+b.length+" / incoming "+this.incoming+" / v "+b.v);
}
fn takePhysics(ped) {
    native("0x5EF7C058F31248D7",[ped,false]);
    // Keep normal ground departure available. The controller needs the
    // falling state to hand movement to physics during takeoff.
    this.brace=native_exists("0xA95AB1D54ED7C88F") && native_bool("0xB68DFF497791C813",[ped]) && !native_bool("0xA7E3A4AAB81B1688",[ped]);
    if this.brace {native("0xA95AB1D54ED7C88F",[ped,false]);}
}
fn observeFree(ped,pos,dt) {
    if this.lastPos==() {this.lastPos=pos;return;}
    if this.interval>dt {dt=this.interval;}
    let measured=scale(diff(pos,this.lastPos),1.0/dt);
    this.incoming=measured;
    // Centered free-flight chord to endpoint velocity. Ignore flat or
    // disturbed samples instead of adding gravity a second time on chains.
    if this.freeAge>=0.22 && native_bool("0xB68DFF497791C813",[ped]) && measured.z< -0.5 {
        this.incoming=plus(measured,scale(this.live.g,0.5*dt));
    }
    if native_exists("0x0E3B205C046D5EFD") && native_exists("0x5ACC207E04945AEF")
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
fn settleCable(b,pos,period) {
    let d=mag(diff(pos,b.anchor));
    this.presentation=scale(diff(pos,this.seatedAt),1.0/period);
    this.achieved=-dot(this.presentation,unit(diff(pos,b.anchor)));
    let gap=mag(diff(pos,this.expected));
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
    if b.motor && this.plan<this.paid && mag(this.presentation)<0.001 && gap>0.00001 {
        b.reelSpeed=0.0;rejected=true;
    }
    if this.attempt!=() && this.stall>=0.04 && this.stall-period<0.04 {this.attempt.stalls+=1;}
    if rejected && period>0.0 && b.count>0 {
        let observed=scale(diff(pos,this.seatedAt),1.0/period);
        if finite(observed) {b.v=observed;}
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
    if native_exists("0x5ACC207E04945AEF") {return native_float("0x5ACC207E04945AEF",[ped]);}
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
fn drive(ped,pos,dt,now,stick,dive,want) {
    let c=this.cfg;
    let air=native_bool("0xB68DFF497791C813",[ped]);
    if want && this.attempt==() {
        this.attempt=#{hit:this.live.anchor,p:pos,initial:this.paid,blocked:0,assisted:0,peak:0.0,
            obs:zero(),radial:0.0,fast:0.0,rise:0.0,stalls:0,next:now,activated:false,probe:0,
            wasAir:air,transitions:0,before:(),after:(),awaiting:false};
        log("HL45 A+ "+pos+" length "+this.paid);
    }
    if this.stride {
        let g=this.live;
        let period=if this.interval>dt {this.interval} else {dt};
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
            this.live=g;this.sim=g;this.error=0.0;
            this.displayLine(ped,pos,now,g,stick,dive,false,[],g.v);
            return;
        }
        // This sample already includes every elapsed ground interval.
        // Do not integrate them again on transition to the pendulum.
        this.stride=false;this.interval=0.0;
        if !inside {g.solveLimits(this.live.p,[]);g.sampleMotion();}
        this.live=g;this.sim=g;this.takePhysics(ped);
    }
    let period=if this.interval>dt {this.interval} else {dt};
    let b=this.settleCable(this.live,pos,period);
    this.pullObservation(pos,this.presentation,air);
    let edge=b.motor!=want;
    if edge {
        this.groundedDrive=false;this.stall=0.0;this.forecastAt= -1.0;
        b.setMotor(want,c);
        this.paid=b.length;
        if !want {
            this.attempt.obs=b.v;
            this.finishPull(pos,"A-");
        }
        log("Motor "+want+" / length "+b.length+" / v "+b.v);
    }
    let n=radiusDir(b);
    this.supported=!air && this.floorBelow(pos,now) &&
        !native_bool("0x0E3B205C046D5EFD",[ped]) && !native_bool("0xA7E3A4AAB81B1688",[ped]);
    this.groundedDrive=want && this.supported && n.z<0.0 && this.paid>c.minLength;
    let stopped=false;
    if want {
        // Contact can disengage the drum for a single sample. No latched
        // wall state, no use of historical takeoff flags for physics.
        stopped=this.confirmedWall(ped,pos,scale(n,-1.0),now);
        if this.groundedDrive {
            this.attempt.assisted+=1;
            if !this.attempt.activated && this.stall>=0.08 && native_exists("0x4D5F4AE35AED4C0E")
               && !native_bool("0x4D5F4AE35AED4C0E",[ped]) && native_exists("0x0F1DF8CF8EFCEE52") {
                native("0x0F1DF8CF8EFCEE52",[ped]);this.attempt.activated=true;
            }
        }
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
    let total=b.fixedCount(dt);
    for j in 0..total {b.advance(c,stick,dive,planes,b.h);}
    if b.clock>1.0e-10 {b.advance(c,stick,dive,planes,b.clock);}
    if stopped {b.motor=true;}
    b.clock=0.0;
    let cmd=scale(diff(b.p,origin),1.0/dt);
    if excess>0.0 {
        let room=limit(c.maximumReelSpeed+dot(cmd,n),0.0,c.maximumReelSpeed);
        cmd=diff(cmd,scale(n,limit(excess/(0.12+dt),0.0,room)));
    }
    if !finite(cmd) || !finite(b.v) {this.restore(false);this.enabled=false;return;}
    this.plan=b.length;this.expected=plus(pos,scale(cmd,dt));
    this.demand=b.motorTarget;
    if want {
        this.attempt.peak=this.demand;
        if this.attempt.awaiting {this.attempt.after=this.demand;this.attempt.awaiting=false;}
    }
    // Preserve the predicted endpoint separately. Only observed motion
    // commits a shorter cable or supplies momentum to a release.
    b.length=this.paid;this.live=b;this.sim=b;this.driveV=cmd;
    for ctl in [this.moveX,this.moveY,this.jump,this.sprint] {
        native("0xF863094301664992",[0,ctl,true]);
    }
    native("0x91692E90E3664484",[ped,cmd]);
    if want && now>=this.attempt.next {
        this.attempt.next=now+0.40;
        let row="HL45 target "+this.demand+" radialIn "+this.achieved+" req "+cmd+" obs "+this.presentation;
        row+=" paid "+this.paid+" plan "+this.plan+" tension "+b.tension+" motorN "+b.motorForce;
        log(row+" support "+this.supported+" task "+this.taskState(ped)+" speedAfter "+this.engineSpeed(ped));
    }
    this.renderDt=dt;this.displayLine(ped,pos,now,b,stick,dive,want,planes,cmd);
}
fn displayLine(ped,pos,now,live,stick,dive,want,planes,cmd) {
    let tumble=native_bool("0xA7E3A4AAB81B1688",[ped]);
    let wrist=this.sampleGrip(ped,pos,now-this.struck,tumble);
    let palm=this.aimGrip(ped,pos,wrist,now-this.struck,tumble);
    if this.project && palm!=() {
        // Rendered camera and wrist use adjacent game frames. Reproject
        // at the presentation time, independent of missed script callbacks.
        let strand=palm;
        if !this.stride && !tumble && this.contains("renderDt") {
            // A nearby sweep may be well ahead of the actual impact. Use
            // measured motion here so a pending wall does not snap the
            // wrist forward or keep moving it after the actor is blocked.
            let speed=if planes.len()>0 {this.presentation} else {live.v};
            strand=skinPoint(palm,speed,this.renderDt);
        }
        silk(strand,live.anchor,now-this.struck,if live.taut {1.0} else {0.06},this.seed);
    }
    if this.hud {this.showPhysics(live,pos,this.dir,stick,dive,want,now,planes);}
    let status=if want {"PULL"} else if live.taut {"TAUT"} else {"SLACK"};
    draw_text(status+"    |    Hold A to pull    Release RT to let go",0.327,0.89);
    if this.hud && now>=this.trace {
        log("Body / "+status+" / pos "+pos+" / velocity "+live.v+" / command "+cmd+" / length "+live.length+" / distance "+mag(diff(live.p,live.anchor))+" / tension "+live.tension+" / drift "+this.error);
        this.trace=now+0.65;
    }
}
fn tick() {
    if !this.ready {return;}
    if !this.outside && !this.enabled && this.owner==() {this.outdoor(player());}
    let now=seconds();let elapsed=now-this.last;this.last=now;
    let rb=key_down("PAD_RB");let left=key_down("PAD_LEFT");
    let rbEdge=(rb && !this.wasRB) || key_pressed("PAD_RB");
    let leftEdge=(left && !this.wasLeft) || key_pressed("PAD_LEFT");
    if rbEdge {this.rbAt=now;log("HL44 RB down");}
    if leftEdge {this.leftAt=now;log("HL44 Left down");}
    let combo=(leftEdge && (rb || now-this.rbAt<=0.22)) ||
              (rbEdge && (left || now-this.leftAt<=0.22));
    this.wasRB=rb;this.wasLeft=left;
    let f6=key_down("F6");
    let toggle=combo || (f6 && !this.keyToggle) || key_pressed("F6");
    this.keyToggle=f6;
    if now<this.toggleUntil {draw_text(if this.enabled {"HIGHLINE ON"} else {"HIGHLINE OFF"},0.43,0.78);}
    if toggle && now>=this.nextToggle {
        this.rbAt= -1.0;this.leftAt= -1.0;this.toggleUntil=now+2.0;this.nextToggle=now+0.24;this.restore(true);this.enabled=!this.enabled;this.outside=true;
        this.rt=false;this.lastPos=();this.actor=();this.wipeQueries();
        notify(if this.enabled {"Physics ON   |   RT web   Hold A to pull   Release A to lock"} else {"Highline OFF"});
        log("Toggle / enabled "+this.enabled);return;
    }
    if !this.enabled {return;}
    if key_pressed("F7") || (rb && !left && key_pressed("PAD_DOWN")) {
        this.hud=!this.hud;this.forecastAt= -1.0;
        notify(if this.hud {"Physics debug ON"} else {"Physics debug OFF"});
    }
    let ped=player();
    if !ped.valid || in_vehicle() || native_bool("0x18AFB44582A4E077",[ped]) {
        this.restore(false);this.actor=();this.lastPos=();this.rt=false;this.wipeQueries();return;
    }
    if this.actor!=ped {
        this.restore(false);this.actor=ped;this.lastPos=();this.freeAge=10.0;
        this.wipeQueries();this.rt=false;
    }
    let held=key_down("PAD_RT") || key_down("SPACE");
    // Suppress native jump before A-down, including anchor acquisition.
    if held {
        native("0xF863094301664992",[0,this.jump,true]);
        native("0xF863094301664992",[0,this.sprint,true]);
    }
    let want=key_down("PAD_A") || key_down("SHIFT");
    let pos=native_vec3("GET_ENTITY_COORDS",[ped,false]);
    if !finite(pos) {this.restore(false);this.lastPos=();return;}
    this.interval=0.0;this.missed=0.0;
    if this.gameClock {
        let frame=native_int("0x030EFF3E882056A7",[]);
        let stamp=native_int("0x582C0998B0981713",[]);
        let gap=(stamp-this.stamp).to_float()*0.001;
        if this.tickNo>=0 && frame-this.tickNo>1 && gap>0.0 && gap<=0.12 && elapsed<0.2 {
            this.interval=gap;
        }
        this.tickNo=frame;this.stamp=stamp;
    }
    if !held && this.live.linked {
        let h=native_float("0xEB31C3C7A18DFDD6",[]);
        if this.interval>h {h=this.interval;}
        if h>0.0 && h<=0.12 && elapsed<0.25 && this.live.count>0 {
            let observed=scale(diff(pos,this.seatedAt),1.0/h);
            if finite(observed) {
                this.pullObservation(pos,observed,native_bool("0xB68DFF497791C813",[ped]));
                if this.live.motor {this.paid=limit(mag(diff(pos,this.live.anchor)),this.plan,this.paid);}
                // Use instantaneous solver momentum if the engine followed
                // its chord, otherwise preserve actual post-contact motion.
                if mag(diff(pos,this.expected))>0.002 || mag(diff(observed,this.driveV))>0.25 {
                    this.live.v=observed;
                }
                this.exitReady=true;
                if this.attempt!=() {this.attempt.obs=this.live.v;}
            }
        }
        this.finishPull(pos,if want {"RT-"} else {"A-/RT-"});
        log("HL45 RT- "+pos);
        this.restore(true);this.rt=false;this.lastPos=pos;return;
    }
    let dt=native_float("0xEB31C3C7A18DFDD6",[]);
    if elapsed>0.25 || !(dt>0.0 && dt<=0.12) || !native_bool("0x0430B50DC8065BD9",[]) {
        this.lastPos=pos;return;
    }
    let rot=native_vec3("0x7A22D9359FD97A42",[2]);
    let camera=finite(rot);
    if camera {this.dir=facing(rot);}
    else if this.dir==() {this.dir=vec3(0.0,1.0,0.0);}
    let gaitCheck=!this.live.linked && !want && !native_bool("0xB68DFF497791C813",[ped])
        && ((native_exists("0xE890D75D3AD79003") && native_bool("0xE890D75D3AD79003",[ped]))
         || (native_exists("0xD3F03E97A81BA832") && native_bool("0xD3F03E97A81BA832",[ped])));
    if gaitCheck || (held && (want || this.stride || !this.live.linked)) {
        this.watchFloor(ped,pos,now);
    } else {this.foot=();this.footJob=0;}
    let axes=this.readMove();let stick=moveDir(this.dir,axes);
    let dive=key_down("PAD_LB") || key_down("C");
    native("0xF863094301664992",[0,this.attack,true]);
    native("0xF863094301664992",[0,this.altAttack,true]);
    if !this.live.linked {
        let sampled=this.lastPos!=();
        this.observeFree(ped,pos,dt);
        if held && !this.rt {this.wipeQueries();}
        let view=this.dir;
        if camera {
            view=scale(this.dir,cos(rot.x));view.z=sin(rot.x);
            let eye=native_vec3("0x13D4BE90ACAD1FDA",[]);
            if finite(eye) && mag(diff(pos,eye))<42.0 {
                let hit=this.scanAnchors(ped,pos,eye,view,this.dir,stick,this.incoming,now,held);
                if hit!=() {
                    if this.project {
                        let xy=screen(hit.p);if xy!=() {bracket(xy[0],xy[1]);}
                    }
                    if held && sampled {this.latch(ped,pos,hit,now);}
                }
            }
        }
        if !this.live.linked {
            marker();
            if this.hud {this.showPhysics(bodyState(pos,this.incoming,this.cfg),pos,view,stick,dive,want,now,[]);}
            draw_text(if held {"Seeking clear anchor"} else {"RT web    RB + D-pad Down debug"},0.38,0.89);
        }
    }
    this.lastPos=pos;this.rt=held;
    if this.live.linked {this.drive(ped,pos,dt,now,stick,dive,want);}
}
