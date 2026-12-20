// Transient lights and procedural overlay geometry. No persistent handles or textures.
fn sunLight(p,r,strength) {
    if this.fireLighting {native("0xF206D80B2D261FB3",[p,255,114,32,r,strength]);}
}
fn sunSparks(p,age,amount,outward) {
    this.sunLight(p,2.6,amount*0.9);
    if !this.project || this.flameBudget<16 {return;}
    let xy=screen(p);if xy==() {return;}
    if this.hellfireOn() && !this.fireVisible(native_vec3("0x13D4BE90ACAD1FDA",[]),p,0.09) {return;}
    this.flameBudget-=16;
    for i in 0..16 {
        let f=i.to_float();let a=f*2.4+age*13.0;
        let d=(0.016+0.017*sin(f*3.1+age*4.0))*(if outward {1.0-amount} else {amount});
        let size=amount*(0.001+0.001*abs(sin(a)));
        draw_rect(xy[0]+0.56*d*cos(a),xy[1]+d*sin(a)-age*0.03,size,size*2.5,if i%3==0 {"#fffac0ee"} else {"#ff8125dc"});
    }
}
fn plasma(p,v,r,q,age,flying,spin) {
    let phase=age*13.0;
    let pulse=0.6*sin(phase*3.1)+0.4*sin(phase*4.7);
    let strength=limit(r/0.18,0.0,1.0)*(1.9+3.8*q+0.29*pulse);
    this.sunLight(p,4.2+6.8*q,strength);
    if !this.project || this.flameBudget<12 {return;}
    let xy=screen(p);if xy==() {return;}
    let x=xy[0];let y=xy[1];
    let eye=native_vec3("0x13D4BE90ACAD1FDA",[]);
    let range=mag(diff(p,eye));
    // Project a camera-facing world radius, including zoom. Clamp the HUD footprint.
    let rim=screen(plus(p,scale(unit(cross(diff(p,eye),vec3(0.0,0.0,1.0))),r)));
    let radius=r/limit(range,1.0,500.0);
    if rim!=() && abs(rim[0]-x)>0.00001 {radius=abs(rim[0]-x)*1.778;}
    let h=limit(radius,if flying {0.008+0.005*q} else {0.001},0.065+0.038*q)*(1.0+0.042*pulse);
    if this.fireImage(if flying {1} else {0},p,v,h,q,age,spin) {return;}
    if this.flameBudget<80 {
        this.flameBudget-=12;
        emberDisc(x,y,h,"#ff6305e0",7);emberDisc(x,y,h*0.55,"#fff8abff",5);return;
    }
    let k=if this.flameBudget>=160 && range<55.0 {2} else {1};
    this.flameBudget-=80*k;
    let dx=0.0;let dy=0.0;
    if flying {
        let tail=screen(diff(p,scale(unit(v),limit(age*mag(v),0.0,4.0+3.0*q))));
        if tail!=() {dx=limit(tail[0]-x,-4.0*h,4.0*h);dy=limit(tail[1]-y,-6.0*h,6.0*h);}
    }
    emberDisc(x,y,h*1.94,"#ff37051e",8*k);
    emberDisc(x,y,h*1.37,"#ff690842",8*k);
    // Two interleaving streamers taper toward the previous flight path.
    for j in 0..(6*k) {
        let t=(j.to_float()+1.0)/(6.0*k.to_float());
        let a=phase*2.1-t*8.0+j.to_float()*3.14;
        let u=x+t*dx+0.28*h*sin(a);
        let w=y+t*dy+h*(0.42*cos(a)-t*(if flying {1.65} else {0.78}));
        emberDisc(u,w,h*(0.68-0.59*t),if j%2==0 {"#ff48057d"} else {"#ff960781"},3);
        draw_rect(u+h*t*0.43*sin(a*4.2),w-h*t*0.91,h*0.045,h*0.115,"#ffd477ed");
    }
    // Vary each latitude and rotate filaments over the visible hemisphere.
    let n=12*k;let step=2.0/n.to_float();
    for i in 0..n {
        let t=(i.to_float()+0.5)*step-1.0;
        let arc=sqrt(1.0-t*t);let flow=phase+4.0*t+0.48*sin(t*9.0-phase);
        let width=h*0.5625*arc*(1.0+0.065*sin(flow*3.0)+0.04*cos(t*17.0-phase));
        let mid=x+0.06*h*sin(t*7.0+phase);
        let top=y+h*(t-step*0.5);
        draw_rect(mid-width,top,2.0*width,step*h,if sin(flow*2.0)>0.0 {"#ff8107fd"} else {"#f84302fc"});
        draw_rect(mid+width*(0.81*sin(flow)-0.095),top,width*0.19,step*h,if cos(flow)>0.0 {"#fff692ff"} else {"#ffb619d0"});
    }
    emberDisc(x+h*0.044*sin(phase),y,h*0.67,"#ffbd14ce",9*k);
    emberDisc(x,y+h*0.04*pulse,h*(0.41+0.06*pulse),"#fffac4ff",7*k);
}
fn sunBursts(dt) {
    let alive=[];
    for b in this.bursts {
        let t=b.age;b.age+=dt;
        if t>0.80 {continue;}
        alive.push(b);
        let q=b.q;let fade=1.0-ease(t/0.52);
        if fade>0.0 {this.sunLight(b.p,9.0+7.0*q,fade*(6.0+6.0*q));}
        if !this.project || this.flameBudget<42 {continue;}
        let xy=screen(b.p);if xy==() {continue;}

        let eye=native_vec3("0x13D4BE90ACAD1FDA",[]);
        let r=limit((1.1+1.9*q)/(3.0+mag(diff(b.p,eye))),0.012,0.16);
        if this.fireImage(3,b.p,zero(),r,q,t,0.0) {continue;}
        this.flameBudget-=42;
        let x=xy[0];let y=xy[1];let wave=r*(0.20+0.8*ease(t/0.22));
        if t<0.33 {
            emberDisc(x,y,wave,if t<0.17 {"#ff5a078c"} else {"#ff380431"},12);
            emberDisc(x,y,wave*fade*0.74,if t<0.08 {"#fffdebfa"} else {"#ffb82196"},10);
        } else {
            emberDisc(x+r*0.13*sin(t*6.0),y-r*t*1.45,r*(0.36+t),if t<0.56 {"#43332c4a"} else {"#574b421b"},12);
        }
        for i in 0..20 {
            let a=i.to_float()*2.4;let d=r*(0.48+0.55*abs(sin(a*5.1)))*(0.1+2.1*ease(t/0.72));
            draw_rect(x+0.56*d*cos(a),y+d*sin(a)+r*t*t,r*0.026,r*0.053,if t<0.35 {"#ffdf73fa"} else {"#ff590770"});
        }
    }
    this.bursts=alive;
}
