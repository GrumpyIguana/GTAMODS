// Visual-only adapter. The old plugin can run this bundle via the S1 fallback.
fn initHellfire() {
    this.flash=();this.textured=false;
    try {this.textured=draw_hellfire([-1,0,0,0,0,0,0,0,0,0]);}
    catch {this.textured=false;}
}
fn hellfireOn() {this.cfg.hellfire && this.textured}
fn fireVisible(eye,p,tolerance) {
    if mag(diff(p,eye))<=tolerance {return true;}
    let ray=native_int("0x5CE1AA79C886F927",[eye,p,17,this.actor,0]);
    let hit=readShape(ray);
    hit[0]==0 || (hit[0]==2 && mag(diff(hit[1],p))<=tolerance)
}
// Return true when handled, including geometry-hidden effects. Project the tail
// separately and shorten it at occlusion boundaries instead of bridging a wall.
fn fireImage(mode,p,v,h,q,t,spin) {
    if !this.hellfireOn() {return false;}
    if !this.project {return true;}
    let xy=screen(p);if xy==() {return true;}
    let eye=native_vec3("0x13D4BE90ACAD1FDA",[]);
    if !finite(eye) || !this.fireVisible(eye,p,0.09) {return true;}
    let dx=0.0;let dy=0.0;
    if mode==1 || mode==2 {
        let len=if mode==1 {-limit(t*mag(v),0.0,5.0+3.0*q)} else {1.5};
        let tail=plus(p,scale(unit(v),len));
        let uv=screen(tail);
        if uv!=() && this.fireVisible(eye,tail,0.09) {
            dx=limit(uv[0]-xy[0],-4.8*h,4.8*h);dy=limit(uv[1]-xy[1],-7.0*h,7.0*h);
        }
    }
    let rot=native_vec3("0x7A22D9359FD97A42",[2]);
    try {
        if draw_hellfire([mode,xy[0],xy[1],h,q,t,dx,dy,rot.z+spin*0.87,rot.x]) {return true;}
    } catch {this.textured=false;}
    false
}
fn launchFlare(dt) {
    if this.flash==() {return;}
    let f=this.flash;
    if f.age>=0.34 || !this.hellfireOn() {this.flash=();return;}
    let eye=native_vec3("0x13D4BE90ACAD1FDA",[]);
    let r=limit(f.r/limit(mag(diff(eye,f.p)),1.0,500.0),0.008,0.095);
    this.fireImage(2,f.p,f.v,r,f.q,f.age,0.0);
    this.flash.age+=dt;
}
