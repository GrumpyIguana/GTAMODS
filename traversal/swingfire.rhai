// Offline Highline. A firing task can take control of the airborne ped.
// Use the equipped firearm's projectile without starting a locomotion task.
fn captureGun(ped) {
    if !this.gunReady || !localSession(ped) {return 0;}
    // Live launcher reports bit 2, ordinary firearms bit 4. Exclude melee.
    if !native_bool("0xF5C1568E3496F097",[ped,6]) {return 0;}
    let selected=out();
    if !native_bool("0x465FE2ABC5781BB4",[ped,selected,0,true]) {return 0;}
    let gun=selected.int();
    if gun!=0 && native_bool("0xA30CCB4C6C838EE9",[gun]) {gun} else {0}
}
fn initFire() {
    this.rounds=[];this.gun=0;this.fireAt= -1.0;this.nextShot= -1.0;this.gunReady=true;
    this.coverKey=joaat("INPUT_COVER");
    for id in ["0xF5C1568E3496F097","0x465FE2ABC5781BB4","0xA30CCB4C6C838EE9","0x389F90D37989AB34","0x739BA6AEDB4EFF39"] {
        if !native_exists(id) {this.gunReady=false;log("RB missing "+id);break;}
    }
}
// Resolve the reticle at the actual surface depth, independent of web targets.
fn shotTarget(ped,pos) {
    let eye=native_vec3("0x13D4BE90ACAD1FDA",[]);
    let rot=native_vec3("0x7A22D9359FD97A42",[2]);
    if !finite(eye) || !finite(rot) || mag(diff(eye,pos))>42.0 {return ();}
    let view=scale(facing(rot),cos(rot.x));view.z=sin(rot.x);
    let far=plus(eye,scale(view,250.0));
    if native_exists("0x5CE1AA79C886F927") {
        let id=native_int("0x5CE1AA79C886F927",[eye,far,511,ped,0]);
        let hit=readShape(id);
        if hit[0]==2 {return hit[1];}
    }
    far
}
// Scripted shell. Use the free wrist, or a shoulder-relative fallback when
// animation streaming has not provided a usable bone sample yet.
fn handShell(ped,pos,now) {
    if !native_exists("0x5CE1AA79C886F927") || !native_exists("0x6256DACF8290A709") {
        notify("Hand cannon unavailable");this.fireAt= -1.0;return;
    }
    let aim=this.pressTarget;this.pressTarget=();
    if aim==() {aim=this.shotTarget(ped,pos);}
    if aim==() {return;}
    let right=!this.live.linked || this.lead!=4;
    let bone=if right {7966} else {34606};
    let forward=unit(horizontal(diff(aim,pos)));
    let side=vec3(forward.y,-forward.x,0.0);
    let start=plus(plus(pos,vec3(0.0,0.0,0.38)),scale(side,if right {0.32} else {-0.32}));
    if this.bones {
        let wrist=native_vec3("0xBF1794B1E83F8039",[ped,bone,zero()]);
        let reach=mag(diff(wrist,pos));
        if finite(wrist) && reach>0.035 && reach<1.5 {start=wrist;}
    }
    let ray=diff(aim,start);
    if mag(ray)<0.01 {return;}
    this.nextShot=now+0.55;
    this.rounds.push(#{p:start,v:scale(unit(ray),190.0),age:0.0,owner:ped,cannon:true});
    log("RB hand cannon "+bone+" from "+start+" target "+aim+" linked "+this.live.linked);
}
fn swingFire(ped,pos,now,rb,edge,shortcut) {
    if shortcut {this.fireAt= -1.0;return;}
    if rb {native("0xF863094301664992",[0,this.coverKey,true]);}
    // Reserve a short chord window. A quick tap fires on release.
    if edge {
        this.fireAt=now+0.085;this.pressTarget=this.shotTarget(ped,pos);
    }
    if this.fireAt<0.0 {return;}
    if rb && now<this.fireAt {return;}
    if !rb {this.fireAt= -1.0;}
    if now<this.nextShot || !localSession(ped) {return;}
    if this.cfg.handCannon {this.handShell(ped,pos,now);return;}
    this.nextShot=now+0.125;
    if !this.gunReady {notify("Swing fire unavailable");this.fireAt= -1.0;return;}
    if native_bool("0x739BA6AEDB4EFF39",[ped]) {return;}
    let current=this.captureGun(ped);
    if current!=0 {this.gun=current;}
    else if !this.live.linked && !native_bool("0xB68DFF497791C813",[ped]) &&
            !native_bool("0xA7E3A4AAB81B1688",[ped]) {this.gun=0;}
    if this.gun==0 {
        notify("Equip a gun to fire with RB");
        log("RB no firearm");this.fireAt= -1.0;return;
    }
    let aim=this.pressTarget;this.pressTarget=();
    if aim==() {aim=this.shotTarget(ped,pos);}
    if aim==() {return;}
    let start=plus(pos,vec3(0.0,0.0,0.42));
    if this.live.linked && this.bones && this.lead!=0 {
        let free=if this.lead==3 {7966} else {34606};
        let hand=native_vec3("0xBF1794B1E83F8039",[ped,free,zero()]);
        if finite(hand) && mag(diff(hand,pos))<1.5 {start=hand;}
    }
    let ray=diff(aim,start);
    if mag(ray)<0.01 {return;}
    // The equipped launcher in this build passes weapon flag 2, but
    // SHOOT_SINGLE_BULLET_BETWEEN_COORDS does not spawn its projectile.
    if this.gun==1897255226 {
        if !native_exists("0x5CE1AA79C886F927") || !native_exists("0x6256DACF8290A709") {
            notify("Launcher unavailable");log("RB launcher missing binding");return;
        }
        this.nextShot=now+0.55;
        let travel=limit(mag(ray)/78.0,0.05,3.5);
        let velocity=scale(ray,1.0/travel);
        velocity.z+=0.5*this.cfg.gravity*travel;
        this.rounds.push(#{p:start,v:velocity,age:0.0,owner:ped,cannon:false});
        log("RB launcher fired linked "+this.live.linked+" target "+aim);
        return;
    }
    let end=plus(aim,scale(unit(ray),0.5));
    native("0x389F90D37989AB34",[start,end,30,true,this.gun,ped,true,600.0,false]);
    if now>=this.shotLog {log("RB fire "+this.gun+" linked "+this.live.linked+" target "+aim);this.shotLog=now+1.0;}
}

// One swept segment per active round per frame. No blast on a miss or timeout.
fn flyRounds(ped,dt) {
    if this.rounds.len()==0 {return;}
    if !localSession(ped) {this.rounds=[];return;}
    let keep=[];let gravity=vec3(0.0,0.0,-this.cfg.gravity);
    for round in this.rounds {
        if round.owner!=ped {continue;}
        let accel=if round.cannon {zero()} else {gravity};
        let dest=ballistic(round.p,round.v,accel,dt);
        let id=native_int("0x5CE1AA79C886F927",[round.p,dest,511,ped,0]);
        let hit=readShape(id);
        if hit[0]==2 {
            let point=plus(hit[1],scale(hit[2],0.06));
            let power=if round.cannon {3.0} else {1.0};
            native("0x6256DACF8290A709",[point,0,power,true,false,0.25]);
            log("RB impact cannon "+round.cannon+" at "+point);continue;
        }
        if hit[0]!=0 {log("RB launcher sweep unavailable");continue;}
        round.age+=dt;
        if (round.cannon && round.age>=1.4) || round.age>=3.6 {log("RB launcher miss");continue;}
        round.p=dest;round.v=plus(round.v,scale(accel,dt));
        if this.project {
            let xy=screen(dest);
            if xy!=() {
                draw_rect(xy[0]-0.003,xy[1]-0.005,0.006,0.010,"#ff8329");
                draw_rect(xy[0]-0.0015,xy[1]-0.0025,0.003,0.005,"#fff1ac");
            }
        }
        keep.push(round);
    }
    this.rounds=keep;
}
