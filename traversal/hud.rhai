// Endpoints are in world coordinates. RhaiHook exposes rectangles and
// text, so project, clip and rasterize the diagnostic arrows here.
fn d1(x) { ((x*10.0).round()/10.0).to_string() }
fn xyz(v) { d1(v.x)+"   "+d1(v.y)+"   "+d1(v.z) }
fn caption(t,x,y,color) {draw_text(t,x,y,#{size:15,color:color,shadow:true});}
fn pixel(pt,c,s) {
    draw_rect(pt[0]-s,pt[1]-s*1.77,2.0*s,3.54*s,c);
}
fn glyph(base,delta,color,label) {
    if mag(delta)<0.00001 {return;}
    let a=screen(base);if a==() {return;}
    let tip=screen(plus(base,delta));
    if tip==() {
        let lo=0.0;let hi=1.0;tip=a;
        for k in 0..8 {
            let mid=(lo+hi)*0.5;
            let pt=screen(plus(base,scale(delta,mid)));
            if pt==() {hi=mid;} else {lo=mid;tip=pt;}
        }
    }
    let dx=tip[0]-a[0];let dy=(tip[1]-a[1])/1.77778;
    let len=sqrt(dx*dx+dy*dy);
    if len<0.001 {return;}
    let steps=limit(len*360.0,3.0,42.0).to_int();
    for i in 0..steps {
        let f=i.to_float()/steps.to_float();
        pixel([a[0]+dx*f,a[1]+1.77778*dy*f],color,0.00145);
    }
    for sign in [-1.0,1.0] {
        for j in 1..5 {
            let t=0.002*j.to_float()/len;
            pixel([tip[0]-t*(dx+sign*dy*0.52),tip[1]-1.77778*t*(dy-sign*dx*0.52)],color,0.0016);
        }
    }
    caption(label,limit(tip[0]+0.006,0.01,0.93),limit(tip[1],0.01,0.88),color);
}
fn showPhysics(b,at,view,stick,dive,want,now,planes) {
    let live=b.linked;let c=this.cfg;
    let green="#53F689";let red="#FF5454";let blue="#509BFF";let yellow="#FFDA36";
    let white="#FFFFFF";let mint="#67EADA";
    let r=if live {diff(b.anchor,b.p)} else {zero()};
    let state=if !live {"FREE"} else if b.taut {"TAUT"} else {"SLACK"};
    let count=0;
    if !live {
        for hit in this.options {
            if eligibleHit(at,b.v,view,stick,hit,now)>0.0 {count+=1;}
        }
    }
    if this.project {
        if live {
            glyph(at,diff(b.anchor,at),white,"WEB");
            glyph(at,scale(unit(r),b.tension*c.forceScale),yellow,"T");
            glyph(at,scale(b.pull,b.mass*c.forceScale),red,"PULL");
            if now>=this.forecastAt {
                this.forecast=[];this.forecastAt=now+0.15;
                let copy=b;
                for k in 0..24 {
                    copy.advance(c,stick,dive,planes,0.025);
                    if k%2==1 {this.forecast.push([copy.p,ballistic(b.p,b.v,b.g,0.025*(k+1).to_float())]);}
                }
            }
            for pair in this.forecast {
                let s=screen(pair[0]);if s!=() {pixel(s,mint,0.0015);}
                let f=screen(pair[1]);if f!=() {pixel(f,"#FFAF70",0.0015);}
            }
        }
        glyph(at,scale(b.g,b.mass*c.forceScale),blue,"G");
        glyph(at,scale(b.v,c.velocityScale),green,"V");
    }
    let motor=if want {"DOWN"} else {"UP"};
    let name=if live {xyz(b.anchor)} else {"--"};
    let x=0.028;let y=0.099;
    draw_rect(0.018,y-0.015,0.335,0.394,"#091524DB");
    draw_rect(0.018,y-0.015,0.002,0.394,mint);
    caption("HIGHLINE   /   "+state+"     A "+motor+"     "+c.hz.to_int()+" Hz",x,y,mint);
    caption("Speed   "+d1(mag(b.v))+" m/s    "+d1(mag(b.v)*2.23693629)+" mph",x,y+0.028,green);
    caption("Velocity XYZ    "+xyz(b.v)+" m/s",x,y+0.054,green);
    caption("Radial    "+d1(radialSpeed(b))+" m/s     "+xyz(b.radial),x,y+0.080,white);
    caption("Tangent    "+d1(mag(b.tangent))+" m/s     "+xyz(b.tangent),x,y+0.106,white);
    caption("Pull    "+xyz(b.pull)+" m/s^2     "+d1(mag(b.pull)*b.mass)+" N",x,y+0.132,red);
    caption("Gravity    "+xyz(b.g)+" m/s^2",x,y+0.158,blue);
    caption("Passive tension    "+d1(b.tension)+" N",x,y+0.184,yellow);
    caption("Length    "+d1(b.length)+" m      Distance    "+d1(mag(r))+" m",x,y+0.210,white);
    caption("Anchor    "+name,x,y+0.236,white);
    caption("Net accel    "+xyz(b.a)+" m/s^2",x,y+0.262,white);
    caption("KE    "+d1(kinetic(b))+" J     PE    "+d1(potential(b))+" J",x,y+0.288,white);
    caption("Hits    "+count+"     Contacts    "+b.contacts+"     Error    "+d1(this.error)+" m",x,y+0.314,white);
    caption("0.6 s    Swing",x,y+0.344,mint);
    caption("Release",x+0.08,y+0.344,"#FFAF70");
}
