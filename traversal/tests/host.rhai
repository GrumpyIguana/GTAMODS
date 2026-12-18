fn vec3(x,y,z) {#{x:x,y:y,z:z}}
fn entity(x) {x}
fn player() {1}
fn valid_actor() {true}
fn joaat(t) {if t=="INPUT_MOVE_LR" {return 3;} if t=="INPUT_MOVE_UD" {return 4;} if t=="INPUT_JUMP" {return 5;} if t=="INPUT_ATTACK" {1} else {2}}
fn out() {#{}}
fn floatout() {0.5}
fn draw_text(s,x,y) {}
fn draw_text(s,x,y,o) {}
fn draw_rect(x,y,w,h,c) {}
fn draw_silk(v) {if v.len()!=9 {throw "silk";}}
fn hide() {}
fn notify(msg) {}
fn log(msg) {}
fn seconds() {this.time+=this.dt;this.time}
fn native_exists(name) {if name=="0x53E25C7ADC65CCAE" {return false;}name!=this.missing}
fn key_down(k) {this.keys.contains(k)}
fn key_pressed(k) {this.press.contains(k)}
fn in_vehicle() {this.car}
fn native_float(name,args) {
    if name=="0x5ACC207E04945AEF" {return mag(this.hostV);}
    if name=="0xEB31C3C7A18DFDD6" {return this.dt;}
    if name=="0x91D0AAF83DCF226A" {return this.heading;}
    if name=="0xACD84A9C13C36472" {return 0.0;}
    throw name;
}
fn native_vec3(name,args) {
    if name=="GET_ENTITY_COORDS" {return this.pos;}
    if name=="0x13D4BE90ACAD1FDA" {return plus(this.pos,vec3(0.0,-3.0,2.0));}
    if name=="0x7A22D9359FD97A42" {return vec3(0.42,0.0,this.angle);}
    if name=="0xBF1794B1E83F8039" {return plus(this.pos,vec3(0.16,0.55,0.47));}
    throw name;
}
fn native_bool(name,args) {
    if ["0xFF5F4068312543A6","0xD464F8E521B3E7B4"].contains(name) {return false;}
    if ["0x4D5F4AE35AED4C0E","0x4C80A64DFE011982","0x1070FE7F53D6DAC1"].contains(name) {return true;}
    if name=="0x0E3B205C046D5EFD" {return false;}
    if name=="0x38B06F0020E78AE1" {return false;}
    if name=="0xE890D75D3AD79003" {return this.running==true;}
    if name=="0xD3F03E97A81BA832" {return this.sprinting==true;}
    if name=="0x0430B50DC8065BD9" || name=="0xD1F0E9882BD42914" {return true;}
    if name=="0xB68DFF497791C813" {return this.air;}
    if name=="0xA7E3A4AAB81B1688" || name=="0x18AFB44582A4E077" {return false;}
    throw name;
}
fn native_int(name,args) {
    if name=="0x030EFF3E882056A7" {return (this.time/this.dt).round().to_int();}
    if name=="0x582C0998B0981713" {return (this.time*1000.0).round().to_int();}
    if name=="0xC22B06F181160A27" {
        if args[0]==this.pos && abs(args[1].z-this.pos.z+1.28)<0.00001 {
            this.footSample=diff(this.pos,vec3(0.0,0.0,1.0));return 25;
        }
        if mag(diff(args[0],this.pos))>2.0 {return 21;}
        return 23;
    }
    if name=="0x7075537FD7A862E4" {return 13;}
    if name=="0xAEF704E212175383" {
        let h=args[0];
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
fn native(name,args) {
    if name=="0x53E25C7ADC65CCAE" {
        if this.panel || mag(diff(args[1],this.pos))>0.270001 || !this.live.linked {throw "unsafe step";}
        this.steps+=1;this.pos=args[1];return;
    }
    if name=="0xF863094301664992" {if this.car {throw "blocked vehicle";}return;}
    if name=="0x903113263CD8863E" {
        if args[2]==1 {
            let fwd=vec3(-sin(this.heading),cos(this.heading),0.0);
            let side=vec3(fwd.y,-fwd.x,0.0);let a=args[4];
            args[4]=plus(this.pos,plus(plus(scale(fwd,a.y),scale(side,a.x)),vec3(0.0,0.0,a.z)));
        }
        if args[1]!=this.lead || mag(diff(args[4],this.pos))>1.35 {throw "bad arm";}
        this.hand=args[1];this.aim=args[4];return;
    }
    if name=="0xA95AB1D54ED7C88F" {this.rag=args[1];return;}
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
    let g=if this.gravityOn && this.air {vec3(0.0,0.0,-9.81)} else {zero()};
    this.pos=ballistic(this.pos,this.hostV,g,this.dt);
    this.hostV=plus(this.hostV,scale(g,this.dt));
    this.tick();this.press=[];
}
let s=#{steps:0,pos:zero(),hostV:zero(),time:0.0,dt:0.025,writeAt: -1.0,gravityOn:true,toggles:0,writes:0,
  surface:vec3(0.0,108.0,81.0),normal:vec3(0.0,-1.0,0.0),angle:0.0,heading:0.0,
  missing:"",keys:[],press:[],air:false,car:false,hit:true,occluded:false,status:2,panel:false,wall:zero()};
s.start();s.frame();s.keys=["PAD_RB","PAD_LEFT"];s.frame();
s.keys=[];s.frame();if !s.enabled {throw "controller activation";}
