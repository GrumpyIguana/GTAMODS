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
