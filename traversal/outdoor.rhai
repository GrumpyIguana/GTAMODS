fn localSession(ped) {
    native_exists("0xBD224F14ACBC17C1") && native_exists("0xB8623387387D86A6") && native_exists("0x9616ACA1D6EF9966") &&
    !native_bool("0xBD224F14ACBC17C1",[]) && native_int("0xB8623387387D86A6",[ped])==0 && native_int("0x9616ACA1D6EF9966",[])==0
}
// The loader's tick count survives a script reload. Only arm on fresh startup.
fn prepareStreet(){
    this.outside=frame()>3;
    this.streetDeadline=0.0;this.streetIndex=0;this.floorTest=0;this.leave=false;
    this.awake=seconds();this.streetRetry=0.0;
    for id in ["0x53E25C7ADC65CCAE","0xE9500D321E10C3ED","0x9D5FCC36F5C8DF0E","0x7F07AEBCA854B5CF","0xAD4630A3414E9FF6"] {
        if !native_exists(id) {this.outside=true;}
    }
}
fn outdoor(ped) {
    let now=seconds();
    if this.streetDeadline>0.0 && now>this.streetDeadline {
        this.outside=true;log("Street spawn skipped: no verified floor");return;
    }
    if !ped.valid || !native_bool("0x0430B50DC8065BD9",[]) || !native_bool("0xAD4630A3414E9FF6",[ped]) {return;}
    if in_vehicle() || !localSession(ped) || native_bool("0x18AFB44582A4E077",[ped]) {this.outside=true;return;}
    let p=native_vec3("GET_ENTITY_COORDS",[ped,false]);
    if !finite(p) || mag(diff(p,vec3(-22.12,-926.37,184.36)))>3.0 {this.outside=true;return;}
    if this.streetDeadline==0.0 {this.streetDeadline=now+15.0;this.awake=now;}
    if native_bool("0x7F07AEBCA854B5CF",[ped,false]) {
        if !this.leave {native("0xE9500D321E10C3ED",[ped,true,false]);this.leave=true;}
        this.awake=now;return;
    }
    if now-this.awake<0.65 || now<this.streetRetry {return;}
    let site=if this.streetIndex==0 {vec3(-114.54,-861.24,8.58)} else {vec3(-124.63,-865.56,8.70)};
    if this.floorTest==0 {
        native("0x9D5FCC36F5C8DF0E",[site]);
        // First hit from above head height must be the expected walkable floor.
        this.floorTest=worldRay(ped,plus(site,vec3(0.0,0.0,3.0)),diff(site,vec3(0.0,0.0,1.0)));
        this.sentAt=now;return;
    }
    let result=readShape(this.floorTest);
    if result[0]==1 && now-this.sentAt<0.25 {return;}
    this.floorTest=0;
    if result[0]!=2 || result[2].z<0.94 || mag(diff(result[1],site))>0.50 {
        this.streetIndex=1-this.streetIndex;this.streetRetry=now+0.18;return;
    }
    let dest=plus(result[1],vec3(0.0,0.0,1.03));
    this.outside=true;this.actor=();this.lastPos=();this.foot=();this.footJob=0;this.wipeQueries();
    native("0x53E25C7ADC65CCAE",[ped,dest,false,false,false,0.0]);
    let yaw=if this.streetIndex==0 {-2.879} else {-2.601};
    if native_exists("0xBA3B9AE430D463F9") {native("0xBA3B9AE430D463F9",[ped,yaw]);}
    log("Street spawn "+dest);notify("Highline | Street start");
}
