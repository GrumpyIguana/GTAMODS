// P30: opt-in, offline animation tasks only. Never owns locomotion.
fn initPreview() {
    this.previewOpen=false;this.previewRows=();this.pick=0;
    this.clipRequested=false;this.clipSent=false;this.clipPed=();
    this.clipRate=1.0;this.clipLoop=true;this.clipAuto=false;
    this.clipVerified=[];this.clipGround=false;this.clipAir=false;
    this.clipStatus="Stopped";this.dictStatus="Idle";this.clipClock=0.0;
    this.clipMode="manual";this.clipAvailable=false;
}
fn unplay() {
    // Stop only our exact pair. STOP_ANIM_PLAYBACK would also affect other tasks.
    if this.clipSent {
        this.clipSent=false;
        try {
            if this.clipPed==player() {
                native("0x2BF15FF56800C95E",[this.clipPed,this.dictKey,this.clipKey,-4.0]);
            }
        } catch {log("P30 stop rejected");}
    }
    if this.clipRequested {
        this.clipRequested=false;
        try {native("0xAC5CC2B9B89CEBAF",[this.dictKey]);} catch {log("P30 dictionary release failed");}
    }
    this.dictStatus="Idle";this.clipStatus="Stopped";this.clipClock=0.0;
}
fn closePreview() {
    this.unplay();this.previewOpen=false;this.clipAuto=false;this.clipPed=();
}
fn chooseClip(index,now) {
    this.unplay();this.pick=index;
    let row=this.previewRows[index];
    this.dictKey=joaat(row[0]);this.clipKey=joaat(row[1]);
    if !this.clipAvailable {this.dictStatus="Missing SDK binding";return;}
    if !native_bool("0xF280EAF2AC80BB34",[this.dictKey]) {this.dictStatus="Dictionary absent";return;}
    native("0xCDE06B4B579D5D52",[this.dictKey]);
    this.clipRequested=true;this.dictStatus="Loading";this.clipStatus="Waiting";
    this.clipDeadline=now+4.0;this.clipPoll=now;this.clipChanges=0;
    this.clipPrev=();this.clipPoint=();this.clipMoved=0.0;
}
fn previewPhase() {
    if this.live.linked {
        if this.live.motor {return "pull";}
        if this.controlPose=="hang" {return "hang";}
        return "swing";
    }
    if this.controlPose=="release" || this.releasedNow {return "release";}
    if this.actualAir || this.actualFall {return "freefall";}
    "ground"
}
fn clipFollow(now) {
    let phase=this.previewPhase();
    if phase==this.clipMode {return;}
    this.clipMode=phase;
    // Use only live-confirmed pairs. Never issue the same task per tick.
    let index=switch phase {
        "pull"=>1, "swing"=>2, "release"=>3, "hang"=>4, "freefall"=>0, _=> -1
    };
    if index<0 {this.unplay();return;}
    if !this.clipVerified.contains(index) {
        this.unplay();this.clipStatus="Preview this phase first";return;
    }
    if index!=this.pick || !this.clipRequested {this.chooseClip(index,now);}
}
fn pollClip(ped,now) {
    if !this.clipRequested || now<this.clipPoll {return;}
    this.clipPoll=now+0.05;
    if !this.clipSent {
        if !native_bool("0xFF64BF35D8009017",[this.dictKey]) {
            if now>this.clipDeadline {this.unplay();this.dictStatus="Load timeout";}
            return;
        }
        this.dictStatus="Loaded";
        play_air_clip(ped,this.dictKey,this.clipKey,this.clipRate,this.clipLoop);
        this.clipSent=true;this.clipStatus="Sent / checking phase";this.clipAdvance=now;
        log("P30 submitted "+this.pick+" "+this.previewRows[this.pick][2]);
        return;
    }
    let phase=native_float("0x61D7758C9D8ADFC7",[ped,this.dictKey,this.clipKey]);
    let p=native_vec3("GET_ENTITY_COORDS",[ped,false]);
    let air=native_bool("0xB68DFF497791C813",[ped]) || native_bool("0x0E3B205C046D5EFD",[ped]);
    let rag=native_bool("0xA7E3A4AAB81B1688",[ped]);
    this.clipBody=if rag {"ragdoll"} else if air {"air"} else {"ground"};
    if this.clipPoint!=() {this.clipMoved=mag(diff(p,this.clipPoint));}
    this.clipPoint=p;
    if phase>=0.0 && phase<=1.0 {
        this.clipClock=phase;
        if this.clipPrev!=() && phase>this.clipPrev+0.0001 {
            this.clipAdvance=now;this.clipChanges+=1;
            if this.clipChanges>=2 {
                this.clipStatus="Phase advancing";
                if !this.clipVerified.contains(this.pick) {
                    this.clipVerified.push(this.pick);log("P30 phase advancing "+this.pick+" "+this.clipBody);
                }
                if !air && !rag && this.clipMoved<0.015 {this.clipGround=true;}
                if air && this.clipMoved>0.08 && this.clipMoved<8.0 {this.clipAir=true;}
            }
        }
        this.clipPrev=phase;
    }
    if now-this.clipAdvance>0.75 {
        this.clipStatus=if this.clipChanges>=2 {"Ended / interrupted"} else {"No phase change"};
        this.clipChanges=0;
    }
}
fn previewTick(now) {
    if key_pressed("F11") && this.previewOpen {this.closePreview();return;}
    let ped=player();
    if !this.enabled || !ped.valid || in_vehicle() || !localSession(ped) ||
        native_bool("0x18AFB44582A4E077",[ped]) || (this.previewOpen && ped!=this.clipPed) {
        if !this.previewOpen {notify("P30 | Enable Highline on foot offline");}
        this.closePreview();return;
    }
    if !this.previewOpen {
        this.previewOpen=true;this.clipPed=ped;this.clipBody="ready";this.clipMode="manual";
        if this.previewRows==() {this.previewRows=airIndex();}
        this.clipAvailable=true;
        for id in ["0xF280EAF2AC80BB34","0xCDE06B4B579D5D52","0xFF64BF35D8009017","0xAC5CC2B9B89CEBAF",
                   "0xB818030E885E113A","0x2BF15FF56800C95E","0x61D7758C9D8ADFC7"] {
            if !native_exists(id) {this.clipAvailable=false;this.dictStatus="Missing "+id;break;}
        }
    }
    let n=this.previewRows.len();
    try {
        let step=if key_pressed("PAGEDOWN") {1} else if key_pressed("PAGEUP") {-1} else {0};
        let replay=key_pressed("ENTER");
        if key_pressed("L") {this.clipLoop=!this.clipLoop;replay=this.clipRequested;}
        if key_pressed("R") {
            this.clipRate=if this.clipRate==1.0 {0.5} else if this.clipRate==0.5 {1.5} else {1.0};
            replay=this.clipRequested;
        }
        if key_pressed("END") {this.clipAuto=false;this.unplay();}
        else if step!=0 || replay {
            this.clipAuto=false;this.chooseClip((this.pick+n+step)%n,now);
        } else if key_pressed("HOME") {
            if this.clipAuto {this.clipAuto=false;this.unplay();}
            else if this.clipGround && this.clipAir {this.clipAuto=true;this.clipMode="manual";this.clipLoop=true;}
            else {notify("Preview stationary and moving in air first");}
        }
        if this.clipAuto {this.clipFollow(now);} else {this.clipMode="manual";}
        this.pollClip(ped,now);
    } catch (err) {
        this.clipAuto=false;this.unplay();this.clipStatus="Native rejected / check log";log("P30 "+err);
    }
    let row=this.previewRows[this.pick];
    draw_rect(0.022,0.13,0.66,0.177,"#0a101deb");
    draw_text("P30  "+(this.pick+1)+"/"+n+"   "+this.clipMode+"   "+this.dictStatus+"   "+this.clipStatus,0.033,0.14);
    draw_text(row[0],0.033,0.171,#{size:16});
    draw_text(row[1]+"   0x"+row[2]+"   "+row[3]+" s   "+this.clipRate+"x   loop "+this.clipLoop,0.033,0.197);
    draw_text(this.clipBody+"   phase "+(this.clipClock*100.0).round()+"%   Ground "+this.clipGround+"   Air motion "+this.clipAir,0.033,0.225,#{size:17});
    draw_text("Enter play   PgUp/Dn cycle   R rate   L loop   End stop   Home auto   F11 close",0.033,0.263,#{size:16});
}
