fn liveDevelopment(){true}
fn localSession(ped) {
    native_exists("0xBD224F14ACBC17C1") && native_exists("0xB8623387387D86A6") && native_exists("0x9616ACA1D6EF9966") &&
    !native_bool("0xBD224F14ACBC17C1",[]) && native_int("0xB8623387387D86A6",[ped])==0 && native_int("0x9616ACA1D6EF9966",[])==0
}
fn outdoor(ped) {
 if this.roofDeadline>0.0 && seconds()>this.roofDeadline {this.outside=true;return;}
 if !ped.valid || in_vehicle() || !localSession(ped) || !native_bool("0x0430B50DC8065BD9",[]) || !native_bool("0xAD4630A3414E9FF6",[ped]) {return;}
 if this.roofDeadline==0.0 {this.roofDeadline=seconds()+12.0;}
 let p=native_vec3("GET_ENTITY_COORDS",[ped,false]);
 if liveDevelopment() || mag(diff(p,vec3(-22.12,-926.37,184.4-L2b6)))>2.5 {
    this.outside=true;
    // Re-arm a manual reload only after the offline on-foot checks above.
    if !this.enabled {
        this.enabled=true;notify("Highline 4.4-L2b ON  |  Hold RT + A to reel");
    }
    return;
 }
 if native_bool("0x7F07AEBCA854B5CF",[ped,false]) {
    if !this.leave {native("0xE9500D321E10C3ED",[ped,true,false]);this.leave=true;}
    this.awake=seconds();return;
 }
 if seconds()-this.awake<0.65 {return;}
 let site=vec3(-34.0,-901.0,34.4-L2b2);
 if this.floorTest==0 {
   native("0x9D5FCC36F5C8DF0E",[site]);
   this.floorTest=worldRay(ped,plus(site,vec3(0.0,0.0,5.0)),diff(site,vec3(0.0,0.0,2.0)));return;
 }
 let result=readShape(this.floorTest);
 if result[0]==1 {return;}
 this.floorTest=0;
 if result[0]!=2 || result[2].z<0.94 || mag(diff(result[1],site))>0.45 {this.awake=seconds();return;}
 let dest=plus(result[1],vec3(0.0,0.0,1.03));
 native("0x53E25C7ADC65CCAE",[ped,dest,false,false,false,0.0]);
 if native_exists("0xBA3B9AE430D463F9") {native("0xBA3B9AE430D463F9",[ped,1.047]);}
 this.outside=true;this.enabled=true;this.actor=();this.lastPos=();
 log("Outdoor launch "+dest);notify("Highline 4.4-L2b Locking Winch ON   |   RT web   A pull   Release A to swing");
}
fn prepareRoof(){
 this.roofDeadline=0.0;this.outside=false;this.leave=false;this.awake=seconds();this.floorTest=0;
 for id in ["0x53E25C7ADC65CCAE","0xE9500D321E10C3ED","0x9D5FCC36F5C8DF0E","0x7F07AEBCA854B5CF","0xAD4630A3414E9FF6"] {if !native_exists(id) {this.outside=true;}}
}
