// Radio availability alone does not mean a station is selected.
fn carRadio(now) {
    let index= -1;let count=0;let tuned=false;
    if this.radioOK && in_vehicle() && native_bool("0x0045375EEF69681D",[]) {
        index=native_int("0x3F95236C1750883B",[]);
        count=native_int("0xAF1FE2180E9DF134",[]);
        if index>=0 && index<count {this.radioUntil=now+0.55;}
        // Bridge the silent gap between stations, but never hold on exit.
        tuned=now<this.radioUntil;
    } else {this.radioUntil=0.0;}
    if index!=this.radioIndex || tuned!=this.radioOn || count!=this.radioCount {
        log("HLradio index "+index+" count "+count+" muted "+tuned);
        this.radioIndex=index;this.radioOn=tuned;this.radioCount=count;
    }
    tuned
}

// P34.1. The launcher owns audio. Send only transitions and a slow heartbeat.
fn musicState(state,now) {
    if state!=this.musicLast || now>=this.musicBeat {
        this.musicLast=state;this.musicBeat=now+4.0;
        // The running music helper understands two wire commands. HLradio carries the reason.
        log("HLmusic "+(if state=="radio" {"police"} else {state}));
    }
}
fn musicTick(now) {
    if now<this.musicNext {return;}
    this.musicNext=now+0.16;
    let ped=player();
    // A valid ped can exist during the intro. Gate only the first track.
    if !this.musicStarted {
        if !ped.valid || !this.outside ||
           (this.musicLoadingCheck && native_bool("0x6F9A64F38E2B40A7",[])) ||
           !native_bool("0x0430B50DC8065BD9",[]) ||
           !native_bool("0xAD4630A3414E9FF6",[ped]) ||
           (this.fpId==0 && !native_bool("0xB7CB1BED799F158E",[])) {
            this.musicReadyAt=0.0;return;
        }
        if this.musicReadyAt==0.0 {this.musicReadyAt=now+2.5;}
        if now<this.musicReadyAt {return;}
        this.musicStarted=true;
    }
    if !ped.valid {
        if this.musicLast!="" {this.musicState(this.musicLast,now);}
        return;
    }
    let wanted=native_int("0xF6740262543ACD06",[ped]);
    let police=wanted>0 || native_bool("0x9C3A7C8B37E7C516",[ped,false]);
    if police {this.musicCalm=now+8.0;}
    let playing=this.carRadio(now);
    this.musicState(if now<this.musicCalm {"police"} else if playing {"radio"} else {"calm"},now);
}
