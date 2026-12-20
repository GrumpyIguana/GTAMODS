// Presentation only. Use the same measured velocity as the stabilized eye.
fn lensRise(v) {
    if v<=15.0 {0.0} else if v<25.0 {(v-15.0)*0.2}
    else if v<40.0 {2.0+(v-25.0)/7.5} else if v<60.0 {4.0+(v-40.0)*0.15}
    else {min(9.0,7.0+(v-60.0)*0.1)}
}
fn initHands() {
    this.vmOK=true;this.vmAt= -10.0;this.vmCast= -10.0;this.vmDrop= -10.0;this.vmLand= -10.0;
    this.vmNext=1.0;this.vmSide=1.0;this.vmHeld=false;this.vmLinked=false;this.vmAir=false;
    this.vmEffort=0.0;this.vmLoad=0.0;this.vmSpeed=0.0;this.vmInertia=0.0;
    this.vmRush=false;this.vmTight=false;this.vmLine=false;
    this.vmX=0.74;this.vmY=1.14;this.vmEndX=0.5;this.vmEndY=0.5;this.vmTilt=0.4;
    this.vmDepth=1.0;this.vmRange=0.0;this.vmPan=0.0;this.vmUp=0.0;
}
fn handFrame(now) {
    if !this.enabled || this.fpId==0 || this.fpLast!=now {return;}
    let c=this.cfg;let link=this.live.linked;let v=this.fpVelocity;let speed=mag(v);
    let dt=limit(now-this.vmAt,0.001,0.08);
    if now-this.vmAt>0.25 {this.vmSpeed=speed;this.vmAir=this.actualAir;this.vmHeld=false;this.vmLinked=false;this.vmDrop= -10.0;this.vmCast= -10.0;}
    this.vmAt=now;
    let event=0;
    let shot=this.webInput && !this.vmHeld;
    if shot || (link && !this.vmLinked && now-this.vmCast>0.32) {
        this.vmSide=this.vmNext;
        if this.cast!="IDLE" && c.firstPersonHellfire {this.vmSide=if this.castArm==4 {-1.0}else{1.0};}
        this.vmLine=false;this.vmCast=now;this.vmX=0.5+this.vmSide*0.31;this.vmY=1.12;
        this.vmPan=0.0;this.vmDepth=1.0;this.vmUp=0.0;
        if shot {event+=1;}
    }
    if link && !this.vmLinked {this.vmNext= -this.vmSide;event+=2;}
    if !link && this.vmLinked {this.vmDrop=now;event+=8;}
    if this.actualAir!=true && this.vmAir==true {this.vmLand=now;}
    this.vmAir=this.actualAir==true;this.vmHeld=this.webInput;this.vmLinked=link;
    let side=this.vmSide;
    if link {
        let d=diff(this.live.anchor,this.fpEye);this.vmRange=mag(d);
        let dir=unit(d);this.vmDepth=dot(dir,this.fpForward);this.vmPan=dot(dir,this.fpRight);this.vmUp=dot(dir,this.fpUp);
    }
    let load=if link && this.live.taut {0.25+0.75*ease(this.live.tension/3500.0)} else {0.0};
    let motor=if link && this.live.motor {ease(this.live.reelSpeed/8.0)*(0.55+0.45*this.pressure)} else {0.0};
    this.vmLoad+=(load-this.vmLoad)*blendGain(dt,0.075);
    this.vmEffort+=(motor-this.vmEffort)*blendGain(dt,0.105);
    if !this.vmTight && load>0.2 {event+=4;this.vmTight=true;}
    if !link || this.vmLoad<0.08 {this.vmTight=false;}
    if !this.vmRush && speed>44.0 && link {event+=16;this.vmRush=true;}
    if speed<32.0 {this.vmRush=false;}
    if c.windAudio || c.webAudio {
        air_sound([speed,if c.accelerationEffects {this.vmLoad}else{0.0},motor,
            if c.windAudio {limit(c.windVolume,0.0,1.0)}else{0.0},event,this.vmPan,this.vmRange,if c.webAudio {0.68}else{0.0}]);
    }
    let inertia=if c.accelerationEffects {limit((speed-this.vmSpeed)/(dt*80.0),-1.0,1.0)}else{0.0};
    this.vmInertia+=(inertia-this.vmInertia)*blendGain(dt,0.13);this.vmSpeed=speed;
    let age=now-this.vmCast;let drop=now-this.vmDrop;
    let miss=!link && this.vmDrop<this.vmCast;
    let reach=if c.webCastAnimation {ease(age/0.08)}else{1.0};
    let extend=if c.webCastAnimation {ease((age-0.08)/0.07)}else{1.0};
    let kick=if c.webCastAnimation {extend*(1.0-ease((age-0.15)/0.10))}else{0.0};
    let follow=if link {0.0}else if miss {ease((age-0.16)/0.18)}else{ease(drop/0.22)};
    let grip=if link {ease((age-0.12)/0.13)}else if miss {0.0}else{1.0-ease(drop/0.09)};
    let off=ease((-this.vmDepth-0.02)/0.45);
    let effort=this.vmEffort;
    let wx=0.5+side*(0.24-0.067*extend+0.06*effort+0.5*off)+0.095*this.vmPan;
    let wy=0.735-0.29*this.vmUp+0.145*effort+0.035*kick+0.032*this.vmInertia-0.022*this.vmLoad;
    let gain=if age<0.08 || !c.webCastAnimation {1.0}else{blendGain(dt,0.048)};
    this.vmX+=(wx-this.vmX)*gain;
    this.vmY+=(wy+(1.16-wy)*max(1.0-reach,follow)-this.vmY)*gain;
    this.vmTilt+=(limit(0.46-side*this.vmPan*0.55-this.vmUp*0.31, -0.18,0.88)-this.vmTilt)*gain;
    let fire=c.firstPersonArms && c.firstPersonHellfire && this.cast!="IDLE";
    let fs=if this.castArm==4 {1.0}else{-1.0};
    let active=link || (miss && age<0.41 && c.webCastAnimation) || (!miss && drop<0.29);
    if c.firstPersonArms {
        if active && off<0.99 && (!fire || fs!=side || link) {
            draw_glove([this.vmX,this.vmY,side,grip,0.42*(1.0-grip),effort,0.0,this.vmTilt,
                0.91+effort*0.18-0.04*extend+0.04*this.vmLoad,if c.webCastAnimation {reach*(1.0-extend)}else{0.0}]);
        }
        let brace=1.0-ease((now-this.vmLand)/0.24);
        if (!link && this.vmAir) || brace>0.0 {
            let rise=limit(v.z/36.0,-1.0,1.0);let travel=limit(dot(v,this.fpRight)/45.0,-1.0,1.0);
            for hand in [-1.0,1.0] {
                if (active && hand==side) || (fire && hand==fs) {continue;}
                let y=1.075-0.105*rise-0.18*brace+0.026*this.vmInertia+0.085*sin(now*1.65+hand);
                draw_glove([0.5+hand*(0.414-0.06*brace)-travel*0.033,y,hand,0.1,0.93,0.0,0.0,0.37,0.88,0.0]);
            }
        }
        if fire && (!link || fs!=side) {
            let thrust=ease(this.throwTime/0.15);
            let back=if this.cast=="RECOVERY" {ease(this.follow/0.25)}else{0.0};
            let a=this.fpFov*0.00872664626;let focal=0.5*cos(a)/max(0.05,sin(a));
            let x=0.5+fs*0.53*focal*0.5625;
            let y=0.5+0.46*focal+0.115+0.28*(1.0-ease(this.castAge/0.15)+back)-0.075*thrust;
            draw_glove([x,y,fs,0.08,0.78,0.0,(1.0-back)*ease(this.castAge/0.34),0.22,1.04-0.17*thrust,0.0]);
        }
    }
    if link && this.project && (off<0.99 || !c.firstPersonArms) {
        this.eyeWeb(this.fpEye,this.live.anchor,now-this.struck,if this.live.taut {1.0}else{0.06},this.seed);
    } else if !link && !miss && drop<0.12 && c.enhancedWebRendering && this.vmLine {
        let t=ease(drop/0.12);let x=if c.firstPersonArms {this.vmX}else{0.74};let y=if c.firstPersonArms {this.vmY}else{0.83};
        draw_silk([x,y,this.vmEndX+(x-this.vmEndX)*t,this.vmEndY+(y-this.vmEndY)*t,0.5,this.vmRange,0.1,0.0,this.seed]);
    }
}
