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
    this.guard_who=();this.guard_extra=false;this.guard_on=true;this.guard_next=0.0;
    this.guard_down=key_down("F9");
    for name in ["0xD1F0E9882BD42914","0x0D0FFA028A20618C","0x46F179E0F2F92ADD","0x3BD903475A3C78C9","0x18AFB44582A4E077"] {
        if !native_exists(name) {this.guard_on=false;log("Missing "+name);return;}
    }
}
fn tickGuard(){
    let down=key_down("F9");
    if down && !this.guard_down {
        this.guard_on=!this.guard_on;this.guard_next=0.0;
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

