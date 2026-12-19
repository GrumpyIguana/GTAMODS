// Convert the actual surface hit to the vehicle's frame once. Reconstruct
// from that point every tick, including rotation about the vehicle origin.
fn vehiclePin(actor,p) {
    if !actor.valid || !native_exists("0xA03313B33C26950B") ||
        !native_bool("0xD1F0E9882BD42914",[actor]) ||
        !native_bool("0xA03313B33C26950B",[actor]) {return ();}
    if !native_exists("0x4F1ED7B7E7660CD7") || !native_exists("0xD3651963B68394E5") ||
        !native_exists("0x6DEF2C9A2589560C") {return false;}
    let offset=native_vec3("0xD3651963B68394E5",[actor,p]);
    if !finite(offset) || mag(offset)>25.0 {return false;}
    let test=native_vec3("0x4F1ED7B7E7660CD7",[actor,offset]);
    if !finite(test) || mag(diff(test,p))>0.15 {return false;}
    #{car:actor,offset:offset,model:native_int("0x6DEF2C9A2589560C",[actor])}
}
fn pinPosition(pin) {
    if !native_bool("0xD1F0E9882BD42914",[pin.car]) ||
       !native_bool("0xA03313B33C26950B",[pin.car]) ||
       native_int("0x6DEF2C9A2589560C",[pin.car])!=pin.model {return ();}
    let point=native_vec3("0x4F1ED7B7E7660CD7",[pin.car,pin.offset]);
    if finite(point) {point} else {()}
}
fn updatePin(dt) {
    let point=this.pinPosition(this.pin);
    if point==() {return false;}
    let delta=diff(point,this.hook);
    if mag(delta)>0.5+110.0*dt {return false;}
    this.pinVelocity=cap(scale(delta,1.0/dt),110.0);
    this.hook=point;this.live.anchor=point;
    true
}

// Match the pin's outward travel only when tension can tow the player.
// Powered closing speed is relative to the car, never a cap on world speed.
fn towDrive(ped,pos,b,cmd,want,stopped,now) {
    let span=diff(b.anchor,pos);let distance=mag(span);
    let gap=distance-this.paid;
    if stopped || gap< -0.06 || distance<0.1 {
        this.towActive=false;return zero();
    }
    let onRoad=this.supported || (!native_bool("0xB68DFF497791C813",[ped]) &&
        !native_bool("0x0E3B205C046D5EFD",[ped]) && !native_bool("0xA7E3A4AAB81B1688",[ped]) &&
        native_exists("0x4C80A64DFE011982") && native_bool("0x4C80A64DFE011982",[ped]));
    let up=if this.supported {this.foot.normal} else {vec3(0.0,0.0,1.0)};
    let axis=if onRoad {plane(span,up)} else {span};
    if mag(axis)<0.3 {return zero();}
    let toward=unit(axis);
    let away=dot(this.pinVelocity,toward);
    let recovery=limit(gap*4.0,0.0,12.0);
    let wind=if want && distance>this.cfg.minLength+0.1 {b.reelSpeed} else {0.0};
    let target=away+wind+recovery;
    let pulling=target>0.5 && (away>0.5 || wind>0.0 || gap>0.12);
    let add=zero();
    if pulling {
        // Correct only a shortfall. Never double the solver's tow or remove coasting.
        add=scale(toward,limit(target-dot(cmd,toward),0.0,60.0));
        if onRoad && this.towStart<0.0 {
            this.towStart=now;
            if native_exists("0x0F1DF8CF8EFCEE52") {native("0x0F1DF8CF8EFCEE52",[ped]);}
        }
    }
    if onRoad {
        // Low bumpers should not drive the player down into the pavement.
        let lift=if pulling && now-this.towStart<0.30 {limit(target*0.50,1.5,6.5)} else {0.0};
        add=plus(add,scale(up,limit(lift-dot(cmd,up),0.0,90.0)));
    }
    if now>=this.towTrace || pulling!=this.towActive {
        log("Vehicle tow "+pulling+" A "+want+" car "+away+" reel "+wind+" gap "+gap+" closing "+this.achieved+" road "+onRoad);
        this.towTrace=now+0.75;
    }
    this.towActive=pulling;
    add
}
