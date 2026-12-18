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
// Only the free-flight observer reads displacement to estimate momentum.
fn wipeQueries() {
    this.options=[];this.fan=[];this.ranked=[];this.fanAt= -10.0;this.look=zero();
    this.near=[];this.probes=[];this.forecast=[];this.forecastAt= -1.0;
}
fn clearPose() {
    this.armLoad=0.6;this.aimAxis=();this.lastGrip=0.0;this.lead=0;this.armForward=();this.palmLocal=();this.skipBone=false;
}
fn start() {
    this.owner=();this.enabled=false;this.ready=false;
    this.cfg=swingSettings();this.hud=this.cfg.showHud;
    this.gameClock=native_exists("0x030EFF3E882056A7") && native_exists("0x582C0998B0981713");
    this.tickNo= -1;this.stamp=0;this.prevStick=zero();this.missed=0.0;this.interval=0.0;
    this.last=seconds();this.nextToggle= -1.0;this.padToggle=false;this.keyToggle=false;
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
    notify("Highline Arc 3.0 ready   |   RB + D-pad Left to enable");
    log("Highline 3.0 ready / continuous / Hz "+this.cfg.hz+" / acceleration "+this.cfg.pullStrength);
}
fn restore(release) {
    if this.owner==() {return;}
    let who=this.owner;
    let b=this.live;
    let v=b.unhook();
    // Restore per-actor gravity on RT up, shutdown, script reload, and
    // invalid gameplay transitions. No global physics changes.
    if !this.stride && native_bool("0xD1F0E9882BD42914",[who]) {
        native("0x5EF7C058F31248D7",[who,true]);
        if this.brace {native("0xA95AB1D54ED7C88F",[who,true]);}
        if release && finite(v) {native("0x91692E90E3664484",[who,v]);}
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
    this.watch=#{seconds:0.0,path:0.0,still:0.0,lost:0.0,sim:zero(),real:zero(),ask:zero(),contact:false,gap:false,contacts:0};
    this.trim=zero();this.launchAge=0.0;this.launching=false;this.refused=0.0;this.confirmed=0.0;this.lastDrive=zero();this.reject=();this.limiter=b.length;this.seatedAt=pos;this.still=0.0;this.reaction=false;this.returnRate=0.0;
    this.owner=ped;this.brace=false;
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
// Authoritative full steps plus a read-only remainder sample. Commit the
// remainder at input edges to avoid retroactively applying a new force.
fn catchUp(old,dt,planes) {
    let c=this.cfg;
    let missed=limit(this.interval-dt,0.0,0.075);
    if missed>0.003 && old.count>0 {
        for k in 0..10 {
            if missed<=1.0e-8 {break;}
            let h=limit(missed,0.0,old.h);
            old.advance(c,this.prevStick,this.lastDive,planes,h);
            missed-=h;
        }
        old.clock=0.0;return old;
    }
    ()
}
// Sample the response to the previous drive before any new actuation.
fn motionAudit(ped,b,dp,h,solid) {
    if !this.cfg.audit || h<=0.0 || h>0.15 || b.count==0 {return;}
    let q=this.watch;
    let speed=mag(this.lastDrive);
    let slow=speed>5.0 && mag(dp)<0.5*h;
    let denied=speed>5.0 && dot(dp,this.lastDrive)<0.25*h*speed*speed;
    q.still=if slow {q.still+h} else {0.0};
    q.lost=if denied {q.lost+h} else {0.0};
    q.contact=q.contact || solid || b.contacts!=q.contacts;
    q.contacts=b.contacts;q.gap=q.gap || this.interval>0.0;
    q.sim=plus(q.sim,scale(b.v,h));q.real=plus(q.real,dp);
    q.ask=plus(q.ask,scale(this.lastDrive,h));q.path+=mag(b.v)*h;q.seconds+=h;
    if (q.lost>=0.15 && q.lost-h<0.15) || (q.still>=0.15 && q.still-h<0.15) {
        log("Drive refused / stale "+q.still+" / lost "+q.lost+" / solid "+solid+" / requested "+this.lastDrive+" / measured "+scale(dp,1.0/h));
    }
    if q.seconds>=0.5 {
        let error=mag(diff(q.sim,q.real))/limit(q.path,0.001,1.0e6);
        if q.path>3.0*q.seconds && error>=0.05 {
            log("Drive discrepancy / ratio "+error+" / seconds "+q.seconds+" / sim "+q.sim+" / request "+q.ask+" / observed "+q.real+" / contact "+q.contact+" / gap "+q.gap+" / tumble "+native_bool("0xA7E3A4AAB81B1688",[ped]));
        }
        q.sim=zero();q.real=zero();q.ask=zero();q.path=0.0;q.seconds=0.0;q.contact=false;q.gap=false;
    }
    this.watch=q;
}
fn drive(ped,pos,dt,now,stick,dive,want) {
    let c=this.cfg;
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
    let b=this.sim;let old=this.live;
    let planes=this.contactsAt(ped,pos,old.v,now);
    // A sustained grounded obstruction can have no sweep hit (walking
    // controller or a railing). Infer support only from consecutive actual
    // positions. Never touch an airborne, moving or newly attached body.
    let period=if this.interval>dt {this.interval} else {dt};
    let solid= (c.ratchet || (!want && !old.motor)) && native_exists("0x38B06F0020E78AE1") && native_bool("0x38B06F0020E78AE1",[ped]);
    let travel=diff(pos,this.seatedAt);
    this.motionAudit(ped,old,travel,period,solid);
    this.presentation=if period>=0.003 && period<=0.06 {scale(travel,1.0/period)} else {zero()};
    let priorLoss=this.reject;
    let response=slideReaction(old.v,travel,period,solid,priorLoss);
    this.reject=response[1];
    if mag(diff(old.v,response[0]))>0.00001 {
        old.v=response[0];old.clock=0.0;old.contacts+=1;old.sampleMotion();b=old;
    }
    let moved=mag(diff(pos,this.seatedAt));this.seatedAt=pos;
    if (old.motor || this.reaction) && moved<period*0.18 && !native_bool("0xB68DFF497791C813",[ped]) {
        this.still+=period;
    } else {this.still=0.0;}
    this.reaction=this.still>=0.12;
    let before=old.v;
    // A hook can miss game frames. Replay only the missing interval with
    // the old controls before processing this edge. Never jump the actor.
    let caught=this.catchUp(old,dt,planes);
    if caught!=() {old=caught;b=old;}
    // Evaluate the command consumed since the last observed position.
    // A slowly sliding actor can be almost completely blocked along the drive.
    let requested=this.lastDrive;
    let speed=mag(requested);
    let sensed=scale(travel,1.0/period);
    // Consume the measured normal only after corroborating engine contact.
    // A single scalar cap can destroy legitimate tangential motion.
    if c.ratchet && solid && priorLoss!=() && period<=0.06 && mag(requested)>3.0 {
        let normal=scale(priorLoss,-1.0);
        if dot(normal,requested)< -3.0 && abs(dot(normal,sensed))<0.65 && abs(normal.z)<0.72 {
            planes.push(#{n:normal,b:dot(normal,pos)});
        }
    }
    if c.depart && !this.brace && native_exists("0xA95AB1D54ED7C88F")
       && native_bool("0x0E3B205C046D5EFD",[ped]) && native_bool("0xB68DFF497791C813",[ped]) && !native_bool("0xA7E3A4AAB81B1688",[ped]) {
        this.brace=true;native("0xA95AB1D54ED7C88F",[ped,false]);
    }
    if this.launching && want && speed>0.2 && period<0.09 && dot(sensed,requested)>0.0 {
        // Only credit progress on the launch axis up to the last actuator request.
        let u=unit(requested);
        let increment=limit(dot(diff(sensed,old.v),u),0.0,limit(speed-dot(old.v,u),0.0,period*45.0));
        if increment>0.0 {
            old.v=plus(old.v,scale(u,increment));old.sampleMotion();old.clock=0.0;b=old;
        }
    }
    let along=dot(sensed,unit(requested));
    let err=mag(diff(sensed,requested));
    // Calibrate small sustained drive losses in clear air. Never store trim
    // as momentum or carry it across an input edge or contact.
    let loss=diff(requested,sensed);
    if c.tracking>0.0 && !solid && !this.launching && old.motor==want && period>=0.004
      && period<=0.055 && this.refused==0.0 && speed>4.0 && err<limit(speed*0.3,2.0,5.0)
      && this.interval==0.0 && planes.len()==0 && !native_bool("0xA7E3A4AAB81B1688",[ped]) {
        let weight=period/(0.115+period);
        this.trim=cap(plus(scale(this.trim,1.0-weight),scale(loss,weight)),c.tracking);
    } else {this.trim=zero();}
    let resisted=period>=0.003 && period<=0.10 && speed>2.0
       && (along<0.35*speed || (err>2.0 && along<0.75*speed)) && mag(sensed)<0.90*speed;
    if resisted {
        this.refused+=period;this.confirmed=0.0;
    } else if this.refused>=0.075 && period<=0.10 {
        if speed<0.01 || (along>=0.85*speed && mag(diff(sensed,requested))<0.05*speed+0.02) {
            this.confirmed+=period;
        } else {this.confirmed=0.0;}
        if this.confirmed>=0.06 {this.refused=0.0;this.confirmed=0.0;}
    } else {this.refused=0.0;this.confirmed=0.0;}
    if this.refused>=0.075 {
        // Subtract only the rejected motion and never add kinetic energy.
        let loss=diff(old.v,sensed);
        let axis=unit(loss);
        let dv=limit(dot(old.v,axis),0.0,mag(loss));
        old.v=diff(old.v,scale(axis,dv));
        old.clock=0.0;old.sampleMotion();b=old;
    }
    this.prevStick=stick;
    // Last tick's command was a prediction. A collision or a blocked
    // controller must not reel in a distance it did not actually travel.
    this.error=mag(diff(pos,old.p));
    let actual=mag(diff(pos,old.anchor));
    if (old.motor || old.follow) && this.error>0.0005 && old.length<this.limiter && actual>old.length {
        old.length=limit(actual,old.length,this.limiter);
        b=old;b.clock=0.0;
    }
    // The driver consumes the previous command before sampling A-up.
    // Finish that last reeling interval at the distance the actor really
    // reached. Follow measured inward travel only during the free spool interval.
    if (old.motor || old.follow) && !want && actual<old.length && old.length>c.minLength && this.error>0.0005 {
        old.length=limit(actual,c.minLength,old.length);
        old.p=pos;old.sampleMotion();
        b=old;b.clock=0.0;
    }
    let edge=want!=old.motor;
    if edge || !want {
        this.launchAge=0.0;
        this.launching=c.depart && want && old.anchor.z-pos.z>2.0 && mag(sensed)<8.0 && mag(old.v)<8.0
            && native_exists("0x0E3B205C046D5EFD") && !native_bool("0x0E3B205C046D5EFD",[ped])
            && !native_bool("0xB68DFF497791C813",[ped]) && !native_bool("0xA7E3A4AAB81B1688",[ped]);
    }
    if edge || this.error>0.025 || old.contacts!=b.contacts || this.lastDive!=dive {
        b=old;b.clock=0.0;
    }
    if this.error>0.025 {
        // The game may resolve a contact or suppress movement between
        // callbacks. Reconcile position only. Do not refit velocity to
        // a slowed animation or extend the line to match the actor.
        let previous=b.p;
        b.p=pos;
        b.solveLimits(previous,planes);
        b.sampleMotion();
    }
    this.limiter=old.length;
    if edge {
        log("Motor "+want+" / pos "+b.p+" / v "+b.v+" / radial "+radialSpeed(b)+" / length "+b.length);
        this.forecastAt= -1.0;
    }
    let reconciled=if this.error>0.025 {b.p} else {old.p};
    if edge && !want && this.dir!=() {b.guide=this.dir;}
    b.setMotor(want,c);
    let total=b.fixedCount(dt);
    for j in 0..total {b.advance(c,stick,dive,planes,b.h);}
    let live=b;
    if b.clock>1.0e-10 {live.advance(c,stick,dive,planes,b.clock);}
    live.clock=0.0;
    if this.reaction {
        // Model a static reaction to the rejected drive, keeping the same
        // small contact probe until the character is free to move again.
        // No discontinuity on A up or RT up. A normal release is untouched.
        let maxV=limit(mag(before)-c.pullStrength*period,if want {c.pullStrength*0.04} else {0.0},1.0e9);
        live.v=cap(live.v,maxV);live.sampleMotion();
        live.a=scale(diff(live.v,before),1.0/period);
        b=live;
    }
    if this.refused>=0.075 {
        // During sustained rejection store only supported speed. Leave
        // the next integrated chord free to probe for renewed movement.
        live.v=cap(live.v,mag(sensed));live.sampleMotion();
        live.a=scale(diff(live.v,before),1.0/period);b=live;
    }
    if !finite(live.v) || !finite(live.p) {
        log("Invalid body state");this.restore(true);this.enabled=false;return;
    }
    this.sim=b;this.live=live;this.lastDive=dive;
    // Match the integrated chord with a velocity, never a coordinate
    // write. Continuous momentum lives in live.v, not the chord average.
    // Keep a missed host displacement separate from the integrated
    // chord. Resolve an overstretched web over several callbacks instead
    // of demanding an unbounded one-frame correction through an obstacle.
    let cmd=scale(diff(live.p,reconciled),1.0/dt);
    // Smooth out actor-side delays, only along an overstretched radius.
    // The limited correction is never stored as momentum or passed to RT up.
    let stretch=limit(actual-old.length,0.0,1.0e4);
    let desired=limit(stretch/(0.12+dt),0.0,6.0);
    this.returnRate=limit(desired,0.0,this.returnRate+dt*25.0);
    if this.returnRate>0.0 {
        cmd=plus(cmd,scale(unit(diff(live.anchor,pos)),this.returnRate));
    }
    // Gait can reject horizontal writes while accepting lift. Keep the
    // launch actuator separate from stored momentum. Only a measured
    // response may be captured as motion during departure.
    if this.launching {
        this.launchAge+=dt;
        let toward=unit(diff(live.anchor,pos));
        if this.launchAge>0.95 || toward.z<0.10 || (native_bool("0x0E3B205C046D5EFD",[ped]) && mag(sensed)>5.0 && dot(sensed,toward)>3.0)
          || native_bool("0xA7E3A4AAB81B1688",[ped]) {this.launching=false;}
        else {
            let requestedSpeed=limit(this.launchAge*c.pullStrength,0.0,12.0);
            let boost=limit(requestedSpeed-dot(cmd,toward),0.0,12.0);
            cmd=plus(cmd,scale(toward,boost));
            if this.refused>=0.075 && !native_bool("0xB68DFF497791C813",[ped]) {
                cmd.z=limit(cmd.z,limit(this.launchAge*19.0,0.0,7.8),1.0e5);
            }
        }
    }
    if c.tracking>0.0 && dot(this.trim,cmd)>0.0 {
        cmd=plus(cmd,cap(this.trim,0.15*mag(cmd)));
    }
    for w in planes {
        let gap=limit(dot(pos,w.n)-w.b,0.0,1.0e9);
        let normal=dot(cmd,w.n);
        if normal< -gap/dt {cmd=plus(cmd,scale(w.n,-gap/dt-normal));}
    }
    for ctl in [this.moveX,this.moveY,this.jump,this.sprint] {
        native("0xF863094301664992",[0,ctl,true]);
    }
    this.lastDrive=cmd;
    native("0x91692E90E3664484",[ped,cmd]);
    this.renderDt=dt;this.displayLine(ped,pos,now,live,stick,dive,want,planes,cmd);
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
    if now>=this.trace {
        log("Body / "+status+" / pos "+pos+" / velocity "+live.v+" / command "+cmd+" / length "+live.length+" / distance "+mag(diff(live.p,live.anchor))+" / tension "+live.tension+" / drift "+this.error);
        this.trace=now+0.65;
    }
}
fn tick() {
    if !this.ready {return;}
    let now=seconds();let elapsed=now-this.last;this.last=now;
    let rb=key_down("PAD_RB");let left=key_down("PAD_LEFT");
    let combo=rb && left;let f6=key_down("F6");
    let toggle=(combo && !this.padToggle) || (f6 && !this.keyToggle);
    this.padToggle=combo;this.keyToggle=f6;
    if toggle && now>=this.nextToggle {
        this.nextToggle=now+0.24;this.restore(true);this.enabled=!this.enabled;
        this.rt=false;this.lastPos=();this.actor=();this.wipeQueries();
        notify(if this.enabled {"Physics ON   |   RT web   Hold A to pull   Release A to coast"} else {"Highline OFF"});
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
        // Account only for whole missing host callbacks before RT-up.
        // Keep the last accepted contact velocity when motion was blocked.
        let releaseDt=native_float("0xEB31C3C7A18DFDD6",[]);
        if !this.reaction && releaseDt>0.0 && this.interval-releaseDt>0.003
            && native_bool("0x0430B50DC8065BD9",[]) {
            let planes=this.contactsAt(ped,pos,this.live.v,now);
            let caught=this.catchUp(this.live,releaseDt,planes);
            if caught!=() && finite(caught.v) {this.live=caught;}
        }
        this.restore(true);this.rt=false;this.lastPos=pos;
        return;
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
    if gaitCheck || (held && !want && (this.stride || !this.live.linked)) {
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
