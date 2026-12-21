// Offline test protection. Restore the original damage flag on exit.
fn releaseGuard(){
    if this.guard_who==() {return;}
    if native_bool("0xD1F0E9882BD42914",[this.guard_who]) {
        if this.guard_extra {native("0x3BD903475A3C78C9",[this.guard_who,false]);}
        native("0x46F179E0F2F92ADD",[this.guard_who,this.guard_previous]);
    }
    this.guard_who=();this.guard_extra=false;
}
fn startGuard(){
    this.guard_who=();this.guard_extra=false;this.guard_on=false;
    this.wallPed=();this.wallUntil= -1.0;this.wallJob=0;this.wallAt= -1.0;this.wallDir=zero();this.wallClear= -1.0;
    this.hitPed=();this.hitAt= -1.0;this.hitV=zero();this.hitPos=zero();
    this.hitUntil= -1.0;this.hitNext=0.0;this.hitFlash= -1.0;this.hitHP=0;this.hitContact=false;
    this.hitReady=native_exists("0x158C3F087DC97878") && native_exists("0x742054EA53D89812") && native_exists("0x92E8F3C3EA28A89F") && native_exists("0x38B06F0020E78AE1");
    this.guard_next=0.0;
    this.guard_down=key_down("F9");
    for name in ["0xD1F0E9882BD42914","0x0D0FFA028A20618C","0x46F179E0F2F92ADD","0x3BD903475A3C78C9","0x18AFB44582A4E077"] {
        if !native_exists(name) {this.guard_on=false;log("Missing "+name);return;}
    }
}
// A damage gate only. No movement or collision response changes.
fn clearWall() {
    if this.wallPed!=() && native_bool("0xD1F0E9882BD42914",[this.wallPed]) {
        native("0x46F179E0F2F92ADD",[this.wallPed,true]);
    }
    this.wallPed=();this.wallUntil= -1.0;
}
fn wallCover(ped,now) {
    if this.guard_on {return;}
    if this.wallPed==() {
        if !native_bool("0x0D0FFA028A20618C",[ped]) {return;}
        this.wallPed=ped;
    }
    this.wallUntil=now+0.28;
    if native_bool("0x0D0FFA028A20618C",[ped]) {
        native("0x46F179E0F2F92ADD",[ped,false]);
    }
}
fn checkWall(ped,pos,v,now) {
    if this.guard_on || this.riding || !finite(v) || mag(v)<5.0 {return;}
    // Look ahead in world geometry. Protect the first frame, stale/pending
    // sweeps and sharp changes of course while the new probe resolves.
    let fresh=now-this.wallAt>0.08 || this.wallJob==0;
    let r=readShape(this.wallJob);
    if r[0]==0 {this.wallClear=now;}
    if fresh || r[0]==2 || r[0]<0 || (r[0]==1 && now-this.wallClear>0.06) || dot(unit(v),this.wallDir)<0.85 {this.wallCover(ped,now);}
    if r[0]==1 && !fresh {return;}
    this.wallDir=unit(v);this.wallAt=now;
    let end=plus(pos,plus(scale(v,0.16),scale(this.wallDir,0.85)));
    this.wallJob=native_int("0x7075537FD7A862E4",[pos,end,0.95,17,ped,0]);
    if this.wallJob==0 {this.wallCover(ped,now);}
}
fn tickGuard(){
    if this.wallPed!=() && (seconds()>=this.wallUntil || !this.enabled || this.wallPed!=player() || in_vehicle()) {this.clearWall();}
    let down=key_down("F9");
    if down && !this.guard_down {
        this.clearWall();this.guard_on=!this.guard_on;this.guard_next=0.0;
        if !this.guard_on {this.releaseGuard();notify("Test protection OFF");}
    }
    this.guard_down=down;
    if !this.guard_on {return;}
    let ped=player();
    if !ped.valid || !localSession(ped) || native_bool("0x18AFB44582A4E077",[ped]) {
        this.releaseGuard();return;
    }
    let fresh=this.guard_who!=ped;
    if fresh {
        this.releaseGuard();this.guard_who=ped;
        this.guard_previous=native_bool("0x0D0FFA028A20618C",[ped]);
    }
    let allowed=native_bool("0x0D0FFA028A20618C",[ped]);
    if allowed {
        native("0x46F179E0F2F92ADD",[ped,false]);
        if native_bool("0x0D0FFA028A20618C",[ped]) {
            native("0x3BD903475A3C78C9",[ped,true]);this.guard_extra=true;
        }
    }
    if fresh || (allowed && seconds()>this.guard_next) {
        let canDamage=native_bool("0x0D0FFA028A20618C",[ped]);
        log("Offline player can take damage: "+canDamage);
        if fresh {notify(if canDamage {"Check test protection"} else {"Test protection ON | F9 toggles"});}
        this.guard_next=seconds()+5.0;
    }
}


// Scope protection to the synchronous Highline explosion call only.
fn ownBlast(ped,p,power,shake) {
    let restoreDamage=native_bool("0x0D0FFA028A20618C",[ped]);
    if restoreDamage {native("0x46F179E0F2F92ADD",[ped,false]);}
    try {native("0x6256DACF8290A709",[p,0,power,true,false,shake]);}
    catch (err) {
        if restoreDamage {native("0x46F179E0F2F92ADD",[ped,true]);}
        throw err;
    }
    if restoreDamage {native("0x46F179E0F2F92ADD",[ped,true]);}
}

// Incoming measured speed, not a winch command. A brush must shed at least
// 35 percent of the incoming component before it counts as a hard stop.
fn chipAllowed(hp,top,prior) {top>0 && hp>101 && hp*3>top*2 && hp>=prior}
fn hardHit(v,w,fresh) {
    let speed=mag(v);
    fresh && speed>=89.408 && speed<200.0 && mag(w)<200.0 && dot(v,w)<=0.65*speed*speed
}
fn impactTick(ped,pos,now) {
    if this.riding {this.impactFlash(now);}
    let dt=this.bodyDt;
    if this.guard_on || !this.hitReady || !this.bodyValid || this.riding || dt<0.003 || dt>0.08 {
        this.hitPed=();this.hitUntil= -1.0;return;
    }
    if this.hitPed!=ped || now<=this.hitAt || now-this.hitAt>0.10 {
        this.hitPed=ped;this.hitPos=pos;this.hitV=zero();this.hitUntil= -1.0;this.hitContact=false;
    }
    this.hitAt=now;
    if this.live.linked || (now<=this.hitUntil && (this.actualAir || this.actualFall)) {this.hitUntil=now+0.75;}
    if now<=this.hitUntil {
        let w=scale(diff(pos,this.hitPos),1.0/dt);
        let contact=native_bool("0x38B06F0020E78AE1",[ped]);
        if !this.live.linked {this.checkWall(ped,pos,w,now);}
        if contact && mag(this.hitV)>5.0 {this.wallCover(ped,now);}
        if now>=this.hitNext && hardHit(this.hitV,w,contact && !this.hitContact)
            && (this.wallPed==ped || native_bool("0x0D0FFA028A20618C",[ped])) {
            let hp=native_int("0x158C3F087DC97878",[ped]);
            this.hitNext=now+1.5;
            if hp>0 {
                // Only subtract one point with a healthy reserve. Never heal or
                // invoke a damage event that could trigger a fatal reaction.
                let top=native_int("0x92E8F3C3EA28A89F",[ped,false]);
                if chipAllowed(hp,top,this.hitHP) {native("0x742054EA53D89812",[ped,hp-1,0,false,false]);}
                this.hitFlash=now+0.16;
                log("Highline impact mph "+mag(this.hitV)*2.236936+" hp "+hp+" after "+native_int("0x158C3F087DC97878",[ped]));
            }
        }
        if mag(w)>=89.408 {this.hitHP=native_int("0x158C3F087DC97878",[ped]);}
        this.hitContact=contact;this.hitV=w;
        if !this.actualAir && !this.actualFall {this.hitUntil= -1.0;this.hitV=zero();}
    } else {this.hitV=zero();this.hitContact=false;}
    this.hitPos=pos;
    this.impactFlash(now);
}
fn impactFlash(now) {
    // Brief red overlay independent of native death and damage tasks.
    if now<this.hitFlash {
        let fade=this.hitFlash-now;
        draw_rect(0.0,0.0,1.0,1.0,if fade>0.10 {"#B6101035"} else if fade>0.05 {"#B610101D"} else {"#B610100C"});
    }
}
