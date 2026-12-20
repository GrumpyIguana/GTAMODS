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
    this.initSolar();
    this.rounds=[];this.gun=0;this.fireAt= -1.0;this.nextShot= -1.0;this.gunReady=true;
    this.fireLighting=native_exists("0xF206D80B2D261FB3");
    this.hitCheck=native_exists("0xD1F0E9882BD42914") && native_exists("0xD225B15A307E896E") &&
        native_exists("0x73934974EDACB3CB") && native_exists("0x566D8862467FF9E2");
    this.headFX=native_exists("0x5C72F0C5D2FA312C") && native_exists("0xA30CCB4C6C838EE9");
    this.poolFX=native_exists("0x0C1416C020317316");
    this.coverKey=joaat("INPUT_COVER");
    for id in ["0xF5C1568E3496F097","0x465FE2ABC5781BB4","0xA30CCB4C6C838EE9","0x389F90D37989AB34","0x739BA6AEDB4EFF39"] {
        if !native_exists(id) {this.gunReady=false;log("RB missing "+id);break;}
    }
}
// Resolve the reticle at the actual surface depth, independent of web targets.
fn shotTarget(ped,pos) {
    let eye=if this.fpId!=0 {this.fpEye} else {native_vec3("0x13D4BE90ACAD1FDA",[])};
    let rot=if this.fpId!=0 {this.fpAngles} else {native_vec3("0x7A22D9359FD97A42",[2])};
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
    this.fireOrb(start,ray,0.0);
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

// Layered screen-space flame. Reserve overlay space for the web and HUD.
fn emberDisc(x,y,r,color,n) {
    let step=2.0/n.to_float();
    let t= -1.0+step*0.5;
    for i in 0..n {
        let w=r*0.5625*sqrt(1.0-t*t);
        draw_rect(x-w,y+r*(t-step*0.5),2.0*w,step*r,color);
        t+=step;
    }
}
fn fireOrb(p,v,age) {
    let phase=age*31.0;
    let pulse=sin(phase)*0.65+sin(phase*1.73)*0.35;
    if this.fireLighting {native("0xF206D80B2D261FB3",[p,255,99,22,7.5,2.7+0.45*pulse]);}
    if !this.project || this.flameBudget<74 {return;}
    let xy=screen(p);
    if xy==() {return;}
    let x=xy[0];let y=xy[1];
    let eye=native_vec3("0x13D4BE90ACAD1FDA",[]);
    let range=mag(diff(p,eye));
    let r=limit(0.84/(6.0+range),0.011,0.046)*(1.0+0.07*pulse);
    let rear=screen(diff(p,scale(unit(v),limit(age*mag(v),0.0,7.0))));
    let dx=0.0;let dy=0.0;
    if rear!=() {
        dx=limit(rear[0]-x,-3.0*r,3.0*r);
        dy=limit(rear[1]-y,-5.0*r,5.0*r);
    }
    // 148 items near the camera, 74 at distance.
    let k=if range<55.0 && this.flameBudget>=148 {2} else {1};
    this.flameBudget-=74*k;
    emberDisc(x,y,r*2.05,"#ff260519",9*k);
    emberDisc(x,y,r*1.48,"#ff5a0345",9*k);
    for i in 0..5 {
        let t=1.0-0.2*i.to_float();
        let sway=sin(phase-5.0*t);
        let u=x+t*(dx+r*0.34*sway);let b=y+t*(dy-r*(1.65+0.32*pulse));
        emberDisc(u,b,r*(0.93-0.70*t),if i<2 {"#ff39049e"} else {"#ff7309da"},4*k);
    }
    // Stagger the sparks around the moving rim and drift into the wake.
    for j in 0..(5*k) {
        let a=j.to_float()*2.4+phase*0.32;
        let t=0.5+0.5*sin(phase*0.78+j.to_float()*3.7);
        let u=x+0.56*r*cos(a)*(1.0+t)+dx*t*0.67;
        let b=y+r*(sin(a)*(1.0+t)-t)+dy*t*0.67;
        draw_rect(u,b,r*(0.035+0.04*t),r*(0.08+0.16*t),if t>0.6 {"#ff8015bc"} else {"#ffe27be6"});
    }
    emberDisc(x,y,r,"#ff4102ee",12*k);
    emberDisc(x+0.06*r*sin(phase),y+0.05*r*pulse,r*0.82,"#ff8804ff",9*k);
    emberDisc(x-0.07*r*pulse,y+0.06*r,r*0.63,"#ffcb24ff",6*k);
    emberDisc(x,y+0.10*r,r*(0.40+0.05*pulse),"#fffbdcff",4*k);
}
fn npcImpact(ped,actor) {
    if !this.cfg.impactGore || !this.hitCheck || !actor.valid || actor==ped ||
        !native_bool("0xD1F0E9882BD42914",[actor]) || !native_bool("0xD225B15A307E896E",[actor]) ||
        native_bool("0x73934974EDACB3CB",[actor]) || !native_bool("0x566D8862467FF9E2",[actor]) {return;}
    if this.headFX && native_bool("0xA30CCB4C6C838EE9",[1897255226]) {
        native("0x5C72F0C5D2FA312C",[actor,1897255226]);
    }
    if this.poolFX && native_bool("0xD1F0E9882BD42914",[actor]) {native("0x0C1416C020317316",[actor]);}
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
            this.ownBlast(ped,point,power,0.25);
            if round.cannon {this.npcImpact(ped,hit[3]);}
            log("RB impact cannon "+round.cannon+" at "+point);continue;
        }
        if hit[0]!=0 {log("RB launcher sweep unavailable");continue;}
        round.age+=dt;
        if (round.cannon && round.age>=1.4) || round.age>=3.6 {log("RB launcher miss");continue;}
        round.p=dest;round.v=plus(round.v,scale(accel,dt));
        if round.cannon {this.fireOrb(dest,round.v,round.age);}
        else if this.project {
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
