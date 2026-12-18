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
    this.lead=0;this.armForward=();this.palmLocal=();this.skipBone=false;
}
fn finishPull(pos,reason) {
    if this.attempt==() {return;}
    let d=this.attempt;
    log("HL44 summary / RT "+d.hit+" A+ "+d.at+" "+reason+" "+seconds()+" req "+d.req+" delta "+diff(pos,d.p)+" clearance "+d.gap+" airAt "+d.airAt+" blocked "+d.blocked+" pending "+d.pending+" invalid "+d.invalid+" assistTicks "+d.assisted);
    this.attempt=();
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
    notify("Highline Arc 4.4-L2b Locking Winch ready   |   RT web   |   RB + D-pad Left toggles");
    log("Highline 4.4-L2b Locking Winch ready / continuous / Hz "+this.cfg.hz+" / reel limit "+this.cfg.maximumReelSpeed);
}
fn restore(release) {
    if this.owner==() {return;}
    this.finishPull(this.live.p,"stop");
    let who=this.owner;
    let b=this.live;
    let keepNative=!this.cfg.customCollisionPrevention && b.motor;
    let v=b.unhook();
    // Restore per-actor gravity on RT up, shutdown, script reload, and
    // invalid gameplay transitions. No global physics changes.
    if !this.stride && native_bool("0xD1F0E9882BD42914",[who]) {
        native("0x5EF7C058F31248D7",[who,true]);
        if this.brace {native("0xA95AB1D54ED7C88F",[who,true]);}
        if release && !keepNative && finite(v) {native("0x91692E90E3664484",[who,v]);}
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
    this.sweep=();this.stepRate=0.0;this.departure=0.0;this.launchZ=pos.z;this.waitLift=0.0;this.driveV=zero();this.reject=();this.limiter=b.length;this.seatedAt=pos;this.still=0.0;this.reaction=false;this.returnRate=0.0;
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
// A step requires a completed, unobstructed capsule corridor at all
// three heights. Do not spend time accumulated during a stall or a hitch.
fn clearStep(ped,pos,u,now,distance) {
    let c=this.cfg;let ready=false;
    if this.sweep!=() {
        let job=this.sweep;let pending=false;let blocked=false;
        for i in 0..job.ids.len() {
            if job.ids[i]==0 {continue;}
            let hit=readShape(job.ids[i]);
            if hit[0]==1 {pending=true;}
            else if hit[0]==0 {job.ids[i]=0;}
            else {
                blocked=true;
                if hit[0]==2 {this.attempt.blocked+=1;} else {this.attempt.invalid+=1;}
            }
        }
        let delta=diff(pos,job.p);let along=dot(delta,job.u);
        let fresh=now-job.at<0.105 && along>= -0.025 && along+distance<=job.span
            && mag(plane(delta,job.u))+distance*mag(diff(u,job.u))<0.045;
        if fresh && pending && !blocked {this.attempt.pending+=1;this.sweep=job;return false;}
        ready=fresh && !pending && !blocked;
    }
    let span=limit(mag(diff(this.hook,pos))-c.minLength,0.0,0.64);
    let ids=[];this.sweep=();
    let offset=c.halfHeight-c.bodyRadius;
    let base=0.09-offset;
    if this.floorBelow(pos,now) && u.z>0.0 {
        base=limit(this.foot.p.z-pos.z+c.bodyRadius+0.075,base,0.0);
    }
    for z in [base,0.0,offset] {
        let a=plus(pos,vec3(0.0,0.0,z));
        let id=native_int("0x7075537FD7A862E4",[a,plus(a,scale(u,span)),c.bodyRadius+0.05,17,ped,0]);
        if id==0 {this.attempt.invalid+=1;return false;}
        ids.push(id);
    }
    this.sweep=#{ids:ids,p:pos,u:u,span:span,at:now};
    ready
}
fn directPull(ped,pos,b,dt,now,stick,dive,planes,actual,period,sensed) {
    let c=this.cfg;let u=unit(diff(b.anchor,pos));
    let remaining=limit(actual-c.minLength,0.0,1.0e6);
    let top=limit(sqrt(2.0*c.reelAcceleration*remaining),0.0,c.maximumReelSpeed);
    let rate=limit(this.stepRate+c.reelAcceleration*dt,0.0,top);
    let step=limit(rate*dt,0.0,limit(remaining,0.0,0.27));
    for w in planes {
        let into= -dot(u,w.n);
        if into>0.0001 {step=limit((dot(pos,w.n)-w.b)/into,0.0,step);}
    }
    for ctl in [this.moveX,this.moveY,this.jump,this.sprint] {
        native("0xF863094301664992",[0,ctl,true]);
    }
    // Legacy checked steps are opt-in.
    let next=pos;
    if step<=0.000001 && remaining>0.001 {this.attempt.blocked+=1;}
    if step/dt>mag(this.attempt.req) && (this.attempt.airAt==() || mag(this.attempt.req)==0.0) {this.attempt.req=scale(u,step/dt);}
    let pendingBefore=this.attempt.pending;
    if step>0.000001 && this.clearStep(ped,pos,u,now,step) {
        native("0x53E25C7ADC65CCAE",[ped,plus(pos,scale(u,step)),true,true,false,0.0]);
        next=native_vec3("GET_ENTITY_COORDS",[ped,false]);
        if !finite(next) {this.restore(false);return;}
    }
    let achieved=mag(diff(b.anchor,next));
    let progress=limit(actual-achieved,0.0,step);
    this.stepRate=if achieved<=c.minLength+0.00001 {0.0} else if this.attempt.pending>pendingBefore {this.stepRate} else {progress/dt};
    b.p=next;b.length=limit(achieved,c.minLength,1.0e6);b.clock=0.0;
    let previous=b.v;b.v=scale(u,if progress>0.0 {this.stepRate} else {0.0});b.a=scale(diff(b.v,previous),1.0/dt);
    b.setMotor(true,c);b.reelSpeed=this.stepRate;b.sampleMotion();
    b.taut=true;b.impulse=0.0;b.pull=scale(u,limit(dot(diff(b.a,b.g),u),0.0,1.0e4));
    b.tension=b.mass*mag(b.pull);
    this.limiter=b.length;this.live=b;this.sim=b;this.driveV=b.v;
    this.reaction=false;this.still=0.0;this.returnRate=0.0;
    this.renderDt=0.0;this.displayLine(ped,next,now,b,stick,dive,true,planes,b.v);
}
// L2: GTA resolves the velocity command against its own world.
fn tug(ped,pos,dt,now,stick,dive) {
    let c=this.cfg;let b=this.live;
    let delta=diff(b.anchor,pos);let u=unit(delta);
    let remaining=limit(mag(delta)-c.minLength,0.0,1.0e6);
    let grounded=this.floorBelow(pos,now) && !native_bool("0xB68DFF497791C813",[ped]);
    if !b.motor {
        this.stepRate=limit(dot(b.v,u),0.0,c.maximumReelSpeed);
        log("HL44 tug / grounded "+grounded+" / anchor "+b.anchor);
    }
    let top=limit(sqrt(2.0*c.reelAcceleration*remaining),0.0,c.maximumReelSpeed);
    let lift=grounded && delta.z>0.15 && remaining>0.25;
    this.stepRate=limit(this.stepRate+c.reelAcceleration*dt,if lift && top>5.0 {5.0} else {0.0},top);
    let tangent=scale(plane(b.v,u),limit(1.0-3.0*dt,0.0,1.0));
    let cmd=plus(scale(u,this.stepRate),tangent);
    if lift && cmd.z<4.0 {cmd.z=limit(4.0,0.0,top);}
    cmd=cap(cmd,c.maximumReelSpeed);
    if !finite(cmd) {this.restore(false);return;}
    for ctl in [this.moveX,this.moveY,this.jump,this.sprint] {
        native("0xF863094301664992",[0,ctl,true]);
    }
    b.p=pos;b.length=limit(mag(delta),c.minLength,1.0e6);b.clock=0.0;
    b.a=scale(diff(cmd,b.v),1.0/dt);b.v=cmd;b.setMotor(true,c);
    b.reelSpeed=dot(cmd,u);b.taut=true;b.sampleMotion();
    b.pull=scale(u,limit(dot(diff(b.a,b.g),u),0.0,1.0e4));b.tension=b.mass*mag(b.pull);
    // Correct sustained under-travel along the rope only. No stored impulse.
    let span=if this.interval>dt {this.interval} else {dt};
    let along=dot(diff(pos,this.seatedAt),u)/span;
    let deficit=dot(cmd,u)-along;
    let assist=if remaining>1.0 && now-this.attempt.at>0.05 && span<=0.08 {
        limit((deficit-0.6)*3.0,0.0,12.0)
    } else {0.0};
    this.seatedAt=pos;this.limiter=b.length;this.live=b;this.sim=b;this.driveV=cmd;
    this.still=0.0;this.reaction=false;this.returnRate=0.0;this.reject=();
    if this.attempt.airAt==() || mag(this.attempt.req)==0.0 {this.attempt.req=cmd;}
    native("0x91692E90E3664484",[ped,cmd]);
    if assist>0.0 && native_exists("0xACCB24C8CE258313") {
        native("0xACCB24C8CE258313",[ped,0,scale(u,assist),false,false,true,false]);
        this.attempt.assisted+=1;
    }
    this.renderDt=dt;this.displayLine(ped,pos,now,b,stick,dive,true,[],cmd);
}
fn drive(ped,pos,dt,now,stick,dive,want) {
    let c=this.cfg;
    if !want {this.finishPull(pos,"A-");}
    else {
        let air=native_bool("0xB68DFF497791C813",[ped]);
        if this.attempt==() {
            let gap=if this.floorBelow(pos,now) {pos.z-this.foot.p.z-c.halfHeight} else {()};
            this.attempt=#{hit:this.live.anchor,at:now,p:pos,req:zero(),gap:gap,airAt:(),blocked:0,pending:0,invalid:0,assisted:0};
            log("HL44 A+ "+pos+" clearance "+gap);
        }
        if air && this.attempt.airAt==() {this.attempt.airAt=now-this.attempt.at;}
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
    let b=this.sim;let old=this.live;
    if !c.customCollisionPrevention && want {
        this.tug(ped,pos,dt,now,stick,dive);return;
    }
    let planes=if c.customCollisionPrevention {this.contactsAt(ped,pos,old.v,now)} else {[]};
    if !c.customCollisionPrevention && old.motor {
        // Lock at actual A-up position. Use observed travel after native impacts.
        let elapsedStep=if this.interval>dt {this.interval} else {dt};
        old.p=pos;old.clock=0.0;old.v=cap(scale(diff(pos,this.seatedAt),1.0/elapsedStep),c.maximumReelSpeed);
        old.length=limit(mag(diff(pos,old.anchor)),c.minLength,1.0e6);
        old.sampleMotion();this.limiter=old.length;b=old;this.interval=0.0;
    }
    // A sustained grounded obstruction can have no sweep hit (walking
    // controller or a railing). Infer support only from consecutive actual
    // positions. Never touch an airborne, moving or newly attached body.
    let period=if this.interval>dt {this.interval} else {dt};
    let solid=native_exists("0x38B06F0020E78AE1") && native_bool("0x38B06F0020E78AE1",[ped]);
    let travel=diff(pos,this.seatedAt);
    this.presentation=if period>=0.003 && period<=0.06 {scale(travel,1.0/period)} else {zero()};
    let response=if c.customCollisionPrevention {slideReaction(old.v,travel,period,solid,this.reject)} else {[old.v,()]};
    this.reject=response[1];
    if mag(diff(old.v,response[0]))>0.00001 {
        old.v=response[0];old.clock=0.0;old.contacts+=1;old.sampleMotion();b=old;
    }
    this.seatedAt=pos;
    let sensed=scale(travel,1.0/period);
    let ask=mag(this.driveV);
    let speed=dot(sensed,unit(this.driveV));
    let resisted=c.customCollisionPrevention && period<=0.10 && ask>0.025 && speed<0.55*ask;
    if resisted {this.still+=period;} else {this.still=0.0;}
    this.reaction=this.still>=0.075;
    if this.reaction && this.attempt!=() && this.still-period<0.075 {this.attempt.blocked+=1;}
    if this.reaction && this.still-period<0.075 {
        log("Winch rejected / request "+this.driveV+" / observed "+sensed+" / contact "+solid);
    }
    // Predict missed time only until the next trustworthy observation.
    if !this.reaction {
        let caught=this.catchUp(old,dt,planes);
        if caught!=() {old=caught;b=old;}
    }
    this.prevStick=stick;
    this.error=mag(diff(pos,old.p));
    let actual=mag(diff(pos,old.anchor));
    let edge=want!=old.motor;
    if edge || !want {
        this.sweep=();this.stepRate=0.0;this.departure=0.0;this.waitLift=0.0;this.launchZ=pos.z;
    }
    // A grounded start gets a checked step immediately, even while walking.
    if want && this.departure==0.0 && actual>c.minLength && this.floorBelow(pos,now)
       && !native_bool("0xB68DFF497791C813",[ped]) && !native_bool("0x0E3B205C046D5EFD",[ped]) {
        if edge || resisted || (mag(sensed)<2.0 && now-this.attempt.at<0.18) {
            this.departure=period;
            this.stepRate=limit(dot(sensed,unit(diff(old.anchor,pos))),0.0,c.maximumReelSpeed);
        }
    }
    if want && this.departure>0.0 {
        this.directPull(ped,pos,old,dt,now,stick,dive,planes,actual,period,sensed);
        return;
    }
    let missed=old.motor && actual>old.length+0.00001 && old.length<this.limiter;
    if missed {
        old.length=limit(actual,old.length,this.limiter);
        // Never accumulate powered speed against a rejected shortening.
        let paid=limit((this.limiter-actual)/period,0.0,c.maximumReelSpeed);
        old.reelSpeed=limit(old.reelSpeed,0.0,paid);
        let n=radiusDir(old);
        if radialSpeed(old)< -paid {old.v=diff(plane(old.v,n),scale(n,paid));}
    }
    if this.reaction {
        // Remove only unsupported velocity along the measured deficit.
        let lost=diff(old.v,sensed);let axis=unit(lost);
        old.v=diff(old.v,scale(axis,limit(dot(old.v,axis),0.0,mag(lost))));
        old.reelSpeed=0.0;
    }
    if edge || missed || this.reaction || this.error>0.025 || old.contacts!=b.contacts || this.lastDive!=dive {
        let previous=old.p;
        old.p=pos;old.clock=0.0;
        if !(edge && !want) {old.solveLimits(previous,planes);}
        old.sampleMotion();b=old;
    }
    this.limiter=old.length;
    if edge {
        log("Motor "+want+" / pos "+b.p+" / v "+b.v+" / radial "+radialSpeed(b)+" / length "+b.length);
        this.forecastAt= -1.0;
    }
    let reconciled=if this.error>0.025 {b.p} else {old.p};
    b.setMotor(want,c);
    if edge && !want {this.limiter=b.length;this.returnRate=0.0;}
    let total=b.fixedCount(dt);
    for j in 0..total {b.advance(c,stick,dive,planes,b.h);}
    let live=b;
    if b.clock>1.0e-10 {live.advance(c,stick,dive,planes,b.clock);}
    live.clock=0.0;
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
    let stretch=limit(actual-this.limiter,0.0,1.0e4);
    let desired=limit(stretch/(0.12+dt),0.0,6.0);
    this.returnRate=limit(desired,0.0,this.returnRate+dt*25.0);
    if this.returnRate>0.0 {
        cmd=plus(cmd,scale(unit(diff(live.anchor,pos)),this.returnRate));
    }
    for w in planes {
        let gap=limit(dot(pos,w.n)-w.b,0.0,1.0e9);
        let normal=dot(cmd,w.n);
        if normal< -gap/dt {cmd=plus(cmd,scale(w.n,-gap/dt-normal));}
    }
    for ctl in [this.moveX,this.moveY,this.jump,this.sprint] {
        native("0xF863094301664992",[0,ctl,true]);
    }
    if want && (this.attempt.airAt==() || mag(this.attempt.req)==0.0) {this.attempt.req=cmd;}
    this.driveV=cmd;
    if this.reaction && live.motor {
        // The chord remains a bounded probe. Commit only observed motion.
        live.p=pos;live.length=this.limiter;live.v=old.v;live.reelSpeed=0.0;
        live.sampleMotion();this.live=live;this.sim=live;
    }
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
        this.finishPull(pos,if want {"RT-"} else {"A-/RT-"});
        log("HL44 RT- "+pos);
        if !this.cfg.customCollisionPrevention && this.live.motor {
            // Leave the engine's current velocity untouched, including impacts.
            let h=native_float("0xEB31C3C7A18DFDD6",[]);
            if this.interval>h {h=this.interval;}
            if h>0.0 {this.live.v=cap(scale(diff(pos,this.seatedAt),1.0/h),this.cfg.maximumReelSpeed);}
            this.restore(true);this.rt=false;this.lastPos=pos;return;
        }
        // Account only for whole missing host callbacks before RT-up.
        // Keep the last accepted contact velocity when motion was blocked.
        let releaseDt=native_float("0xEB31C3C7A18DFDD6",[]);
        if !this.reaction && releaseDt>0.0 && this.interval-releaseDt>0.003
            && native_bool("0x0430B50DC8065BD9",[]) {
            let planes=if this.cfg.customCollisionPrevention {this.contactsAt(ped,pos,this.live.v,now)} else {[]};
            let caught=this.catchUp(this.live,releaseDt,planes);
            if caught!=() && finite(caught.v) {this.live=caught;}
        }
        if !this.stride && releaseDt>0.0 && this.live.motor {
            let observed=mag(diff(pos,this.live.anchor));
            if observed>this.live.length+0.001 && observed>=this.limiter-0.001 {
                this.live.v=plane(this.live.v,radiusDir(this.live));
            }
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
