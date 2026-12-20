// Offline Solar Shot. No movement writes or task changes. Times in game seconds.
fn clearSolar() {
    this.flash=();
    this.cast="IDLE";this.suns=[];this.bursts=[];this.charge=0.0;
}
fn initSolar() {
    this.initHellfire();
    this.clearSolar();
    this.sphereSweep=native_exists("0xF608CDCF55A4837C");
    this.sunReady=native_exists("0x5CE1AA79C886F927") && native_exists("0x6256DACF8290A709");
}
fn sunMix(a,b,t) {plus(a,scale(diff(b,a),ease(t)))}
fn sunSize(c,q) {c.solarRadius+(c.solarMaxRadius-c.solarRadius)*q}
fn castPalm(ped,pos,arm) {
    if !this.bones {return ();}
    let bone=if arm==4 {7966} else {34606};
    let p=native_vec3("0xBF1794B1E83F8039",[ped,bone,zero()]);
    let span=mag(diff(p,pos));
    if finite(p) && span>0.035 && span<1.5 {p} else {()}
}
// Shoulder-relative cock, high arc, extension and cross-body follow-through.
fn overhand(ped,pos,arm,age,throwTime,follow) {
    if !this.ik {return;}
    let sign=if arm==4 {1.0} else {-1.0};
    let rot=native_vec3("0x7A22D9359FD97A42",[2]);
    if !finite(rot) {return;}
    let view=scale(facing(rot),cos(rot.x));view.z=sin(rot.x);
    let front=this.armBasis(ped);
    if front==() {front=facing(rot);}
    let side=vec3(front.y,-front.x,0.0);
    let reach=vec3(dot(view,side),dot(view,front),view.z);
    let socket=vec3(0.18*sign,0.0,0.43);
    let high=vec3(sign*0.39,-0.17,0.72);
    let cock=vec3(sign*0.43,-0.09,0.61+0.018*sin(age*6.0));
    let target=sunMix(vec3(sign*0.31,0.16,0.02),high,age/0.20);
    target=sunMix(target,cock,(age-0.20)/0.25);
    let end=plus(socket,scale(reach,0.64));
    if throwTime>=0.0 {
        let t=limit(throwTime/0.15,0.0,1.0);
        target=sunMix(cock,end,t);
        target.z+=0.22*sin(t*3.14159);
    }
    if follow>=0.0 {
        let across=plus(plus(socket,scale(reach,0.42)),vec3(-sign*0.22,0.0,-0.19));
        target=sunMix(end,across,follow/0.12);
        target=sunMix(target,vec3(sign*0.30,0.16,0.04),(follow-0.12)/0.13);
    }
    native("0x903113263CD8863E",[ped,arm,ped,-1,target,0,35,115]);
}
fn solarCast(ped,pos,dt) {
    if this.sunBlocked || !this.cfg.solarShot {this.cast="IDLE";return;}
    if this.sunHeld {native("0xF863094301664992",[0,this.coverKey,true]);}
    if this.cast=="IDLE" {
        if !this.sunEdge {return;}
        if !this.sunReady || !this.bones {notify("Solar Shot unavailable");return;}
        this.cast="WINDUP";this.castAge=0.0;this.heldAge=0.0;this.charge=0.0;
        this.throwTime= -1.0;this.follow= -1.0;this.letGo=false;this.castArm=4;
    }
    if this.live.linked && this.lead!=0 {this.castArm=7-this.lead;}
    if this.fpId!=0 && this.live.linked && this.vmOK && this.cfg.firstPersonArms && this.cfg.firstPersonHellfire {
        this.castArm=if this.vmSide>0.0 {3}else{4};
    }
    let arm=this.castArm;
    this.castAge+=dt;
    if this.cast=="RELEASE" {this.cast="RECOVERY";this.follow=0.0;}
    if this.cast=="RECOVERY" {
        this.follow+=dt;
        if this.follow>=0.25 {this.cast="IDLE";return;}
    } else if this.cast=="THROWING" {
        this.throwTime+=dt;
        if this.throwTime>=0.15 {this.cast="RELEASE";}
    } else {
        if !this.sunHeld {this.letGo=true;}
        if !this.letGo {this.heldAge+=dt;}
        this.charge=ease((this.heldAge-0.20)/limit(this.cfg.solarCharge-0.20,0.01,10.0));
        if this.castAge>=0.20 {this.cast="FORMING";}
        if this.castAge>=0.45 {
            if this.letGo {this.cast="THROWING";this.throwTime=0.0;}
            else {this.cast="CHARGING";}
        }
    }
    if this.castAge<0.085 {return;}
    if this.fpId==0 {this.overhand(ped,pos,arm,this.castAge,this.throwTime,this.follow);}
    let hand=if this.fpId!=0 {
        let depth=0.78+0.22*this.charge+0.13*ease(this.throwTime/0.15);
        this.eyePalm(if arm==4 {1.0} else {-1.0},depth)
    } else {this.castPalm(ped,pos,arm)};
    if hand==() {
        if this.cast=="RELEASE" {this.cast="IDLE";notify("Solar Shot | hand unavailable");}
        return;
    }
    let q=this.charge;let r=sunSize(this.cfg,q);
    if this.cast=="RECOVERY" {this.sunSparks(hand,this.follow,1.0-this.follow/0.25,true);return;}
    if this.cast=="RELEASE" {
        // Re-sample the moving wrist and the camera on the same tick, never the press pose.
        let aim=this.shotTarget(ped,pos);
        if aim==() || mag(diff(aim,hand))<0.01 {this.cast="IDLE";return;}
        let speed=this.cfg.solarSpeed+(this.cfg.solarMaxSpeed-this.cfg.solarSpeed)*q;
        let v=scale(unit(diff(aim,hand)),speed);
        this.suns.push(#{p:hand,v:v,r:r,q:q,age:0.0,spin:this.castAge,id:0,wait:0.0,debt:0.0,tip:hand});
        if this.hellfireOn() {this.flash=#{p:hand,v:v,r:r,q:q,age:0.0};}
        this.plasma(hand,v,r,q,0.0,true,this.castAge);return;
    }
    let formation=ease((this.castAge-0.20)/0.25);
    let lift=(0.07+r*0.72)*formation*(1.0-ease(this.throwTime/0.15));
    let center=if this.fpId!=0 {plus(hand,scale(this.fpUp,lift*0.25))} else {plus(hand,vec3(0.0,0.0,lift))};
    if formation<1.0 {this.sunSparks(center,this.castAge,1.0-formation,false);}
    if formation>0.0 {this.plasma(center,zero(),r*formation,q,this.castAge,false,0.0);}
}
fn sunHit(ped,hit,q) {
    let p=plus(hit[1],scale(hit[2],0.06));
    let power=this.cfg.solarPower+(this.cfg.solarMaxPower-this.cfg.solarPower)*q;
    this.ownBlast(ped,p,power,0.10+0.14*q);
    this.npcImpact(ped,hit[3]);
    if this.bursts.len()>=4 {this.bursts.remove(0);}
    this.bursts.push(#{p:p,q:q,age:0.0});
}
fn sunFlight(ped,dt) {
    let keep=[];
    for ball in this.suns {
        ball.age+=dt;ball.debt+=dt;
        if ball.age>this.cfg.solarLife {continue;}
        // Never advance past an outstanding sweep. Catch up from the last clear point.
        if ball.id==0 {
            ball.tip=plus(ball.p,scale(ball.v,ball.debt));ball.debt=0.0;ball.wait=0.0;
            if this.sphereSweep {
                ball.id=native_int("0xF608CDCF55A4837C",[ball.p,ball.tip,ball.r,511,ped,0]);
            }
        }
        let hit=if ball.id>0 {readShape(ball.id)} else {[-1]};
        ball.wait+=dt;
        if hit[0]<0 || (hit[0]==1 && ball.wait>0.10) {
            hit=readShape(native_int("0x5CE1AA79C886F927",[ball.p,ball.tip,511,ped,0]));
            if hit[0]!=0 && hit[0]!=2 {continue;}
        }
        if hit[0]==2 {this.sunHit(ped,hit,ball.q);continue;}
        if hit[0]==0 {ball.p=ball.tip;ball.id=0;}
        keep.push(ball);
    }
    this.suns=keep;
}
fn solarTick(ped,pos) {
    if !localSession(ped) || !native_bool("0x0430B50DC8065BD9",[ped]) {this.clearSolar();return;}
    let dt=native_float("0xEB31C3C7A18DFDD6",[]);
    if dt<=0.0 || dt>0.20 {this.cast="IDLE";return;}
    if this.suns.len()>0 {this.sunFlight(ped,dt);}
    let count=this.suns.len();
    this.solarCast(ped,pos,dt);
    this.launchFlare(dt);
    if this.bursts.len()>0 {this.sunBursts(dt);}
    // Newest first. Always prioritize the hand, then impacts, then shots in flight.
    for i in 0..count {
        let b=this.suns[count-1-i];
        this.plasma(b.p,b.v,b.r,b.q,b.age,true,b.spin);
    }
}
