fn vec3(x,y,z) {#{x:x,y:y,z:z}}
fn entity(x) {x}
fn player() {1}
fn valid_actor() {true}
fn joaat(t) {if t=="INPUT_COVER" {return 10;} if t=="INPUT_AIM" {return 9;} if t=="INPUT_LOOK_LR" {return 8;} if t=="INPUT_LOOK_UD" {return 7;} if t=="INPUT_SPRINT" {return 6;} if t=="INPUT_MOVE_LR" {return 3;} if t=="INPUT_MOVE_UD" {return 4;} if t=="INPUT_JUMP" {return 5;} if t=="INPUT_ATTACK" {1} else {2}}
fn out() {#{}}
fn floatout() {0.5}
fn draw_text(s,x,y) {}
fn draw_text(s,x,y,o) {}
fn draw_rect(x,y,w,h,c) {}
fn draw_glove(v) {if v.len()!=10 {throw "glove";}}
fn air_sound(v) {if v.len()!=8 {throw "mix";}}
fn draw_silk(v) {if v.len()!=9 {throw "silk";}}
fn hide() {}
fn notify(msg) {}
fn log(msg) {}
fn load_data() {if this.contains("command") {this.command} else {#{}}}
fn seconds() {this.time}
fn hostTick() {if this.cold==true {1} else {1000}}
fn native_exists(name) {if name=="0x53E25C7ADC65CCAE" {return this.street==true;}name!=this.missing}
fn key_down(k) {this.keys.contains(k)}
fn key_pressed(k) {this.press.contains(k)}
fn in_vehicle() {this.car}
fn native_float(name,args) {
    if name=="0x61D7758C9D8ADFC7" {return this.mockPhase;}
    if name=="0x311391AF095691A5" || name=="0xE1AF7095FB508868" {return 1.0;}
    if name=="0x5ACC207E04945AEF" {return mag(this.hostV);}
    if name=="0xEB31C3C7A18DFDD6" {return this.dt;}
    if name=="0x91D0AAF83DCF226A" {return this.heading;}
    if name=="0xACD84A9C13C36472" || name=="0x13ADF63AA47B2F63" {
        if args[1]==this.attack {return if this.analogTrigger==true {0.84} else {0.0};}
        if args[1]==this.throttleKey {return if this.contains("pressureInput") {this.pressureInput} else {0.0};}
        if args[1]==this.lookX {return if this.contains("pan") {this.pan} else {0.0};}
        if args[1]==this.lookY {return if this.contains("lookAxis") {this.lookAxis} else {0.0};}
        if !this.contains("axes") || ((this.raw==true)!=(name=="0x13ADF63AA47B2F63")) {return 0.0;}
        if args[1]==this.moveX {return this.axes.x;}
        return -this.axes.y;
    }
    throw name;
}
fn native_vec3(name,args) {
    if args.len()>0 && args[0]==55 {
        if name=="0xD3651963B68394E5" {return diff(args[1],this.carPos);}
        if name=="0x4F1ED7B7E7660CD7" {
            let v=args[1];if this.turn==true {v=vec3(-v.y,v.x,v.z);}
            return plus(this.carPos,v);
        }
    }
    if name=="0xD3651963B68394E5" {
        let x=diff(args[1],this.pos);
        let f=vec3(-sin(this.heading),cos(this.heading),0.0);
        return vec3(dot(x,vec3(f.y,-f.x,0.0)),dot(x,f),x.z);
    }
    if name=="0x4F1ED7B7E7660CD7" {
        let v=args[1];let r=if this.contains("roll") {this.roll} else {0.0};
        return plus(this.pos,vec3(v.x*cos(r)+v.z*sin(r),v.y,v.z*cos(r)-v.x*sin(r)));
    }
    if name=="0xD560FCBB94ED0EE3" {return this.mockEye;}
    if name=="GET_ENTITY_COORDS" {return this.pos;}
    if name=="0x13D4BE90ACAD1FDA" {return plus(this.pos,vec3(0.0,-3.0,2.0));}
    if name=="0x7A22D9359FD97A42" {if this.rendering==true && this.contains("mockRot") {return this.mockRot;} return vec3(0.42,0.0,this.angle);}
    if name=="0xBF1794B1E83F8039" {this.lastBone=args[1];if this.contains("handOffset") {return plus(this.pos,this.handOffset);}return plus(this.pos,vec3(0.16,0.55,0.47));}
    throw name;
}
fn native_bool(name,args) {
    if name=="0x6F9A64F38E2B40A7" {return this.loading==true;}
    if name=="0x9C3A7C8B37E7C516" {return this.arrest==true;}
    if ["0xE152AEA6B1DF64D3","0x32F80E5ECB9E97D7"].contains(name) {return this.fighting==true;}
    if name=="0x6A8DA5B50C5DE432" {return this.gameTrigger==true;}
    if ["0xF848F103C6D37271","0x622A2E49ED7C4747","0x5C8A0210F5D85AB9"].contains(name) {return true;}
    if name=="0x805BFB3500369134" {return args[0]==1 && this.hidden!=true;}
    if name=="0xF0BA562555D0522C" {return args[0]==82;}
    if name=="0x40A63F48119529C5" || name=="0x6B68FAC1EAB5C3AD" {return this.carriedMock==true;}
    if name=="0xF280EAF2AC80BB34" {return true;}
    if name=="0xFF64BF35D8009017" {return this.loadedAnim==true;}
    if name=="0xD225B15A307E896E" {return args[0]>=97;}
    if name=="0x73934974EDACB3CB" {return args[0]==98;}
    if name=="0x566D8862467FF9E2" {return args[0]!=97;}
    if ["0x0D0FF113D58B1E2A","0xF0E3EDFF82317425","0xED6A4B3D621CD89C","0xB74019DCAC1734B0"].contains(name) {return false;}
    if name=="0xA03313B33C26950B" {return args[0]==55 && this.gone!=true;}
    if name=="0x739BA6AEDB4EFF39" {return false;}
    if name=="0xF5C1568E3496F097" {
        let flag=if this.contains("weaponFlag") {this.weaponFlag} else {4};
        return this.armed==true && (args[1] & flag)!=0;
    }
    if ["0x465FE2ABC5781BB4","0xA30CCB4C6C838EE9"].contains(name) {return this.armed==true;}
    if name=="0xB7CB1BED799F158E" {return this.allowOrbit==true;}
    if name=="0x89B028FBEAC52BA8" || name=="0x3AC92C60BBEA0759" {return true;}
    if name=="0xAD4630A3414E9FF6" {return true;}
    if name=="0x7F07AEBCA854B5CF" {return false;}
    if name=="0xBD224F14ACBC17C1" {return this.online==true;}
    if name=="0x0D0FFA028A20618C" {return this.damageAllowed!=false;}
    if ["0xFF5F4068312543A6","0xD464F8E521B3E7B4"].contains(name) {return false;}
    if ["0x4D5F4AE35AED4C0E","0x4C80A64DFE011982","0x1070FE7F53D6DAC1"].contains(name) {return true;}
    if name=="0x0E3B205C046D5EFD" {return false;}
    if name=="0x38B06F0020E78AE1" {return this.mockCollision==true;}
    if name=="0xE890D75D3AD79003" {return this.running==true;}
    if name=="0xD3F03E97A81BA832" {return this.sprinting==true;}
    if name=="0x0430B50DC8065BD9" || name=="0xD1F0E9882BD42914" {return true;}
    if name=="0xB68DFF497791C813" {return this.air;}
    if name=="0xA7E3A4AAB81B1688" {return this.tumbling==true;}
    if name=="0x18AFB44582A4E077" {return false;}
    throw name;
}
fn native_int(name,args) {
    if name=="0xF6740262543ACD06" {return if this.wanted==true {2} else {0};}
    if name=="0xD81D48E75A8E2B98" {return 0;}
    if name=="0x6DEF2C9A2589560C" {return 12345;}
    if name=="0xF608CDCF55A4837C" {
        if args[3]==17 {return 39;}
        this.sweepRadius=args[2];this.crossPoint=args[1];return if this.noImpact==true {39} else {37};
    }
    if name=="0x5CE1AA79C886F927" {
        if this.carriedMock==true && args[2]==19 {return 39;}
        if this.rounds.len()>0 && mag(diff(args[0],args[1]))<15.0 {
            this.crossPoint=args[1];return if this.noImpact==true {39} else {37};
        }
        this.crossPoint=plus(args[0],scale(unit(diff(args[1],args[0])),8.0));return 37;
    }
    if name=="0xD81D29F467466460" {return 22;}
    if name=="0xB8623387387D86A6" || name=="0x9616ACA1D6EF9966" {return 0;}
    if name=="0x030EFF3E882056A7" {return (this.time/this.dt).round().to_int();}
    if name=="0x582C0998B0981713" {return (this.time*1000.0).round().to_int();}
    if name=="0xC22B06F181160A27" {
        if args[0]==this.pos && abs(args[1].z-this.pos.z+1.28)<0.00001 {
            this.footSample=diff(this.pos,vec3(0.0,0.0,1.0));return 25;
        }
        if args[2]==19 && this.fpId!=0 && args[0]==this.fpEye {this.lastEyeRay=args[0];return 21;}
        if mag(diff(args[0],this.pos))>2.0 {
            if this.carTarget==true && args[2]==19 {return 56;}
            return 21;
        }
        return 23;
    }
    if name=="0x7075537FD7A862E4" {return 13;}
    if name=="0xAEF704E212175383" {
        let h=args[0];this.resultActor=0;
        if h==56 {this.resultActor=55;this.resultHit=true;this.resultP=this.surface;this.resultN=this.normal;return 2;}
        if h==39 {this.resultHit=false;return 2;}
        if h==83 {if this.readyHit!=true {return 1;}h=37;}
        if h==37 {if this.contains("hitActor") {this.resultActor=this.hitActor;}this.resultHit=true;this.resultP=this.crossPoint;this.resultN=vec3(0.0,-1.0,0.0);return 2;}
        if h==25 {if this.expired==true {return -1;}
            this.resultHit=this.noFloor!=true;this.resultP=this.footSample;
            this.resultN=if this.steep==true {vec3(0.8,0.0,0.6)} else {vec3(0.0,0.0,1.0)};
            return 2;
        }
        this.resultHit=if h==21 {this.hit} else if h==23 {this.occluded} else {this.panel};
        this.resultP=if h==13 {this.wall} else {this.surface};
        this.resultN=this.normal;
        return this.status;
    }
    throw name;
}
fn play_air_clip(ped,d,c,speed,looping) {if ped!=1 {throw "wrong actor";}}
fn carrier_start(p) {""}
fn carrier_status() {""}
fn save_data(data) {true}
fn carrier_result() {82}
fn carrier_heading(v) {0.0}
fn carrier_remove() {}
fn native(name,args) {
    if name=="0x611B6219061182BE" {this.mockEye=args[1];return;}
    if name=="0x37B27ED0E86B4B03" && args[0]==1 {this.hidden=!args[1];return;}
    if ["0xF7D1A79123E63D77","0x9DB903CF05D701C5","0xD742B065B5269106","0x37B27ED0E86B4B03","0xF6BAC47309907DF6","0x294E68AB82610485","0x0121BBE16337CEB2"].contains(name) {return;}
    if name=="0x54F86920946442C7" {this.carriedMock=true;return;}
    if name=="0x4071352C9B321629" {this.carriedMock=false;return;}
    if name=="0x53E25C7ADC65CCAE" && args[0]==82 {if args[3] {throw "clear area";}this.mockRide=args[1];return;}
    if name=="0xCDE06B4B579D5D52" {this.requests+=1;return;}
    if name=="0x2BF15FF56800C95E" {this.stops+=1;return;}
    if name=="0xAC5CC2B9B89CEBAF" {this.releases+=1;return;}
    if name=="0xF206D80B2D261FB3" {this.lit=true;return;}
    if name=="0x5C72F0C5D2FA312C" {this.headHit=args[0];return;}
    if name=="0x0C1416C020317316" {this.poolHit=args[0];return;}
    if name=="0x6C024422F1CAC1EA" {this.angularRequest=args[1];return;}
    if name=="0x6256DACF8290A709" {this.blasts+=1;this.power=args[2];return;}
    if name=="0x389F90D37989AB34" {
        if args[4]!=this.gunId || this.online==true {throw "invalid swing shot";}
        this.shots+=1;this.shotStart=args[0];this.shotDir=unit(diff(args[1],args[0]));return;
    }
    if name=="0x0F1DF8CF8EFCEE52" {this.awake=true;return;}
    if name=="0x77262BD6D89991A6" {this.fovOut=args[1];return;}
    if name=="0xF52878E69C20597E" {this.mockRot=args[1];return;}
    if name=="0x1B6BD1B0CCD7EE98" {this.rendering=args[0];return;}
    if name=="0x2802AEBAB1981F49" || name=="0x611B6219061182BE" {return;}
    if name=="0x9D5FCC36F5C8DF0E" || name=="0xBA3B9AE430D463F9" {return;}
    if name=="0x53E25C7ADC65CCAE" {
        if this.street!=true || this.live.linked {throw "unexpected relocation";}
        this.pos=args[1];this.moves+=1;return;
    }
    if name=="0x46F179E0F2F92ADD" {this.damageAllowed=args[1];return;}
    if name=="0xF863094301664992" {if this.car {throw "blocked vehicle";} if args[1]==this.attack || args[1]==this.altAttack {this.fireBlocks+=1;}return;}
    if name=="0x903113263CD8863E" {
        if args[2]==1 {
            let fwd=vec3(-sin(this.heading),cos(this.heading),0.0);
            let side=vec3(fwd.y,-fwd.x,0.0);let a=args[4];
            args[4]=plus(this.pos,plus(plus(scale(fwd,a.y),scale(side,a.x)),vec3(0.0,0.0,a.z)));
        }
        if mag(diff(args[4],this.pos))>1.35 {throw "bad arm";}
        if this.cast!="IDLE" && this.cfg.solarShot && args[6]==35 {this.castSlot=args[1];this.castAim=args[4];return;}
        if args[1]!=this.lead {
            if args[1]+this.lead!=7 {throw "bad slot";}
            this.freeAim=args[4];return;
        }
        this.hand=args[1];this.aim=args[4];return;
    }
    if name=="0xA95AB1D54ED7C88F" {this.rag=args[1];this.braceChanges+=1;return;}
    if name=="0x5EF7C058F31248D7" {
        if this.gravityOn==args[1] {throw "gravity twice";}
        this.gravityOn=args[1];this.toggles+=1;return;
    }
    if name!="0x91692E90E3664484" {throw ["unexpected engine motion",name];}
    if this.writeAt==this.time {throw "two velocity writers";}
    if !finite(args[1]) {throw "bad velocity";}
    this.writeAt=this.time;this.writes+=1;this.hostV=args[1];
}
// An ordinary host advances once between callbacks. Gravity is owned by
// the game whenever detached. No movement, steering or update is injected
// by the harness inside a callback.
fn frame() {
    this.time+=this.dt;
    let g=if this.gravityOn && this.air {vec3(0.0,0.0,-9.81)} else {zero()};
    this.pos=ballistic(this.pos,this.hostV,g,this.dt);
    this.hostV=plus(this.hostV,scale(g,this.dt));
    this.tick();this.press=[];
}
let s=#{braceChanges:0,fireBlocks:0,pos:zero(),hostV:zero(),time:0.0,dt:0.025,writeAt: -1.0,gravityOn:true,toggles:0,writes:0,
  surface:vec3(0.0,108.0,81.0),normal:vec3(0.0,-1.0,0.0),angle:0.0,heading:0.0,
  missing:"",keys:[],press:[],air:false,car:false,hit:true,occluded:false,status:2,panel:false,wall:zero()};
s.start();s.frame();s.keys=["PAD_RB","PAD_LEFT"];s.frame();
s.keys=[];s.frame();if !s.enabled {throw "controller activation";}
