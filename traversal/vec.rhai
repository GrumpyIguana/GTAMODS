fn limit(v, lo, hi) { if v < lo { lo } else if v > hi { hi } else { v } }
fn plus(a,b) { vec3(a.x+b.x, a.y+b.y, a.z+b.z) }
fn diff(a,b) { vec3(a.x-b.x, a.y-b.y, a.z-b.z) }
fn scale(a,s) { vec3(a.x*s, a.y*s, a.z*s) }
fn dot(a,b) { a.x*b.x + a.y*b.y + a.z*b.z }
fn mag(a) { sqrt(dot(a,a)) }
fn finite(a) { abs(a.x) < 50000.0 && abs(a.y) < 50000.0 && abs(a.z) < 50000.0 }
fn cap(v, top) {
    let speed = mag(v);
    if speed > top { return scale(v,top/speed); }
    v
}
fn cross(a,b) { vec3(a.y*b.z-a.z*b.y,a.z*b.x-a.x*b.z,a.x*b.y-a.y*b.x) }
fn plane(v,n) { diff(v,scale(n,dot(v,n))) }
fn horizontal(v) { vec3(v.x,v.y,0.0) }
fn unit(v) { scale(v,1.0/limit(mag(v),0.001,100000.0)) }
fn zero() { vec3(0.0,0.0,0.0) }
fn ease(t) { let x=limit(t,0.0,1.0); x*x*(3.0-2.0*x) }
