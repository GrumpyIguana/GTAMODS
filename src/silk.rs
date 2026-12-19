// Original Highline silk rendering, 2026-12-17. Coordinates in viewport pixels.
// No outside assets. One item per cast, tessellated on the overlay thread.
use std::f32::consts::{PI,TAU};
#[derive(Clone,Copy,Debug,Default)]
pub struct P(pub f32,pub f32);
impl P {
 fn add(self,b:P)->P { P(self.0+b.0,self.1+b.1) }
 fn sub(self,b:P)->P { P(self.0-b.0,self.1-b.1) }
 fn mul(self,m:f32)->P { P(self.0*m,self.1*m) }
 fn len(self)->f32 { self.0.hypot(self.1) }
 fn normal(self)->P { P(-self.1,self.0) }
 fn mix(self,b:P,t:f32)->P { self.add(b.sub(self).mul(t)) }
}
pub struct Stroke(pub P,pub P,pub f32,pub usize);
// Cool silver RGBA. Keep the dark edge legible against bright sky.
pub const PALETTE:[u32;8]=[0x19232e66,0x626d787e,0xacb4bbcf,0xc5cbd0db,0xd6dbe0e2,0xbac2c89a,0xb6bec45b,0x39444f70];
// Warm red fibers over two translucent layers of scattered red light.
// Keep geometry, cast timing and the number of strand passes identical.
pub const NIGHT:[u32;8]=[0xff071725,0xff0b1848,0xff2435f0,0xff4551f2,0xff8485fa,0xff253ad0,0xff495d91,0x78041992];
pub fn is_night(hour:i64)->bool { matches!(hour,0..=5 | 20..=23) }
pub fn glow(strokes:&mut [Stroke],height:f32) {
 let k=height/1080.;
 for Stroke(_,_,width,index) in strokes {
  match *index {
   0=>*width=(*width*2.65).clamp(3.*k,12.*k),
   1=>*width=(*width*1.85).clamp(2.*k,7.*k),
   _=>{}
  }
 }
}
fn step(t:f32)->f32 {let a=t.clamp(0.,1.);a*a*(3.-2.*a)}
fn bez(a:P,b:P,c:P,t:f32)->P { a.mix(b,t).mix(b.mix(c,t),t) }
fn curve(out:&mut Vec<Stroke>,a:P,b:P,c:P,w:f32,col:usize) {
 let mut last=a;
 for i in 1..=6 {
  let t=i as f32/6.;let next=bez(a,b,c,t);
  out.push(Stroke(last,next,w*(1.1-0.43*t),col)); last=next;
 }
}
// Irregular strands split at the contact point, with concave bridges and
// forked ends. Rotate from the world-point seed, not the camera direction.
fn rosette(out:&mut Vec<Stroke>,c:P,r:f32,k:f32,seed:f32) {
 if r<1. {return}
 let mut spokes=[P::default();11];
 for (i,s) in spokes.iter_mut().enumerate() {
  let j=i as f32;
  let a=j*TAU/11.+seed+0.14*(j*7.91+seed).sin();
  let amp=0.76+0.23*(j*4.73+0.5).sin()+0.09*(j*2.33).cos();
  *s=P(a.cos(),a.sin()*0.85).mul(r*amp);
 }
 for i in 0..11 {
  let v=spokes[i]; let next=spokes[(i+1)%11];
  let ctrl=c.add(v.mul(0.44)).add(v.normal().mul(0.085*(i as f32*3.9).sin()));
  let end=c.add(v);
  curve(out,c,ctrl,end,2.45*k,0);
  curve(out,c,ctrl,end,1.42*k,3);
  if i%2==0 {
   let fork=c.add(v.mul(0.88)).add(v.normal().mul(0.22));
   curve(out,bez(c,ctrl,end,0.57),c.add(v.mul(0.74)),fork,0.84*k,5);
  }
  for lane in 0..2 {
   if lane==1 && i%2==0 {continue}
   let u=[0.28,0.67][lane];
   let left=bez(c,ctrl,end,u);
   let right=c.add(next.mul(u));
   let mid=c.add(v.add(next).mul(u*(0.20+0.045*(i as f32*7.).cos())));
   curve(out,left,mid,right,k*(1.6-0.28*lane as f32),if lane==1 {6}else{5});
  }
 }
}
pub fn weave(data:&[f32;9],w:f32,h:f32)->Vec<Stroke> {
 let mut out=Vec::with_capacity(1500);
 if data.iter().any(|v|!v.is_finite()) {return out;}
 let [x,y,bx,by,age,dist,taut,visible,seed]=*data;
 let start=P(x*w,y*h);let end=P(bx*w,by*h);
 let path=end.sub(start);let len=path.len();
 let k=h/1080.; let time=age.max(0.);
 if len<3.*k || len>w.hypot(h)*1.05 {return out;}
 let n=path.normal().mul(1./len);
 let tension=taut.clamp(0.,1.);
 let reach=0.102+0.00046*dist.min(130.);
 let progress=(time/reach).clamp(0.,1.);
 let lead=1.-(1.-progress).powf(1.35);
 let settle=(-12.5*(time-reach).max(0.)).exp();
 let span=(len/(320.*k)).clamp(0.42,1.4);
 let size=k*(0.91+0.19*span);
 // A short secondary grip joins the primary bundle without a second rosette.
 if visible< -0.5 {
  let tip=start.mix(end,step(time/0.09));
  let mid=start.mix(tip,0.53).add(P(0.,(len*0.052).min(7.*k)*(1.-0.61*tension)));
  curve(&mut out,start,mid,tip,3.9*k,0);
  curve(&mut out,start,mid,tip,2.05*k,2);
  curve(&mut out,start,mid.add(n.mul(2.7*k)),tip,1.1*k,3);
  curve(&mut out,start,mid.sub(n.mul(3.8*k)),tip,0.8*k,5);
  return out
 }
 let wave=|t:f32| {
  let envelope=(PI*t).sin();
  let pulse=(-((t-1.+(time-reach).max(0.)*3.7)*7.).powi(2)).exp();
  let snap=settle*((t*15.5-time*32.).sin()+0.44*(t*24.-time*21.).sin())*8.2
      +(1.-settle)*pulse*(28.*t-time*38.).sin()*6.1;
  let drift=(t*6.5-time*2.9+seed).sin()*(0.7+3.4*(1.-tension));
  let bow=P(0.,envelope*(10.2-8.7*tension)*span*k);
  start.add(path.mul(t)).add(n.mul((drift+snap)*size*envelope)).add(bow)
 };
 let width=|t:f32| size*(1.44-0.77*t)*(1.+0.15*(51.*t+seed).sin()+0.08*(113.*t).cos());
 let loops=3.2+span*2.15;
 let strand=|t:f32,j:usize| {
  let phase=(t*loops*PI+0.76*(22.*t+seed).sin()+0.55*t).sin();
  let open=(t*PI).sin().max(0.).powf(0.45);
  let slack=(0.23+0.22*(1.-tension)+0.70*settle)*(len/(147.*k)).clamp(0.12,1.);
  let outer=(8.2+14.0*(1.-t))*(0.67+0.28*(19.7*t+seed).cos()+0.19*(28.3*t+seed*2.).sin())*open*slack*size;
  let twist=TAU*(t*(loops+1.4))+seed+0.23*(t*16.+time*1.9).cos();
  let shift=match j {
   0=>phase*outer,
   1=>-phase*outer*(0.77+0.28*(31.*t).sin()),
   3=>width(t)*1.32*twist.sin()*open,
   _=>width(t)*1.14*(twist+2.8).sin()*open,
  };
  wave(t).add(n.mul(shift))
 };
 let samples=((len*lead/(4.0*k)) as usize).clamp(20,212);
 for (j,thick,col) in [(0,1.85,0),(1,1.8,0),(0,0.91,3),(1,0.86,5),(3,3.05,0),(4,2.65,1),(3,1.46,2),(4,1.08,4)] {
  let mut prev=strand(0.,j);
  for i in 1..=samples {
   let t=lead*(i as f32/samples as f32);
   let pt=strand(t,j);
   let pinch=0.96+0.19*(TAU*t*loops*2.+seed).cos();
   let shine=if col==2 && (t*44.-time*3.1).sin()>0.6 {4} else {col};
   out.push(Stroke(prev,pt,(width(t)*thick*pinch).max(0.57*k),shine));prev=pt;
  }
 }
 // Wisps bridge split fibers at uneven intervals.
 for i in 1..=11 {
  let t=(i as f32+0.22*(i as f32*2.5).sin())/12.;
  if t+0.024>=lead {continue}
  let a=strand(t,i%2);let b=strand(t+0.024,1-i%2);
  curve(&mut out,a,wave(t+0.023),b,0.73*size,6);
  if i%3==1 && t+0.055<lead {
   let loose=strand(t+0.055,i%2);
   let mid=wave(t+0.021).add(n.mul(size*(0.32+0.68*settle)*if i%2==1 {12.}else{-9.}));
   curve(&mut out,a,mid,loose,0.99*size,5);
  }
 }
 if progress<1. {
  let tip=wave(lead);
  for i in 0..5 {
   let offset=(i as f32-2.)*3.7*size;
   let mid=wave((lead-0.023).max(0.)).add(n.mul(offset));
   curve(&mut out,wave((lead-0.052).max(0.)),mid,tip,1.55*size,3);
  }
 } else if visible>0.5 {
  let bloom=step((time-reach)/0.095);
  let radius=(47./(1.+dist/31.)+8.)*k*bloom;
  rosette(&mut out,end,radius.min(len*0.30),k,seed);
  for i in -1..=1 {
   let attach=end.add(n.mul(i as f32*radius*0.40));
   let mid=wave(0.982).add(n.mul(i as f32*radius*0.045));
   curve(&mut out,wave(0.86),mid,attach,1.25*k,3);
  }
 }
 out
}
#[cfg(test)]
mod silk_grip {
 use super::*;
 fn web(age:f32,load:f32,tip:f32)->Vec<Stroke>{
  weave(&[0.25,0.5,0.75,0.5,age,30.,load,tip,0.32],1920.,1080.)
 }
 #[test] fn cast_starts_in_hand_and_travels() {
  let shot=web(0.05,0.,0.);
  assert!(!shot.is_empty());
  assert!((shot[0].0.0-480.).abs()<0.05 && (shot[0].0.1-540.).abs()<0.05);
  let x=shot.iter().map(|s|s.1.0).fold(0.,f32::max);
  assert!(x>750. && x<1360.);
  assert!(web(0.06,0.,1.).len()==web(0.06,0.,0.).len());
 }
 #[test] fn second_grip_has_no_rosette() {
  let g=web(0.5,1.,-1.);
  assert_eq!(g.len(),24);
  assert!((g[23].1.0-1440.).abs()<0.01);
 }
 #[test] fn firm_grip_tightens_braid() {
  let spread=|age,load|web(age,load,0.).iter().map(|s|(s.1.1-540.).abs()).fold(0.,f32::max);
  assert!(spread(0.10,0.)>spread(1.,1.)*2.0);
  assert!(spread(1.,1.)<9.0 && spread(1.,1.)>0.5);
  assert!(web(0.75,1.,1.).len()>web(0.75,1.,0.).len());
 }
 #[test] fn night_edges_and_halo() {
  for h in [-1,6,12,19,24] {assert!(!is_night(h));}
  for h in [20,23,0,5] {assert!(is_night(h));}
  let day=web(1.,1.,1.);let mut night=web(1.,1.,1.);
  glow(&mut night,1080.);
  assert!(night[0].2>day[0].2);
  for (a,b) in night.iter().zip(&day) {
   assert_eq!((a.0.0,a.0.1,a.1.0,a.1.1,a.3),(b.0.0,b.0.1,b.1.0,b.1.1,b.3));
   assert!(NIGHT[a.3]>>24 > (NIGHT[a.3]>>16)&255);
   if a.3>1 {assert_eq!(a.2,b.2);}
  }
 }
 #[test] fn silver_braid_budget() {
  assert!(web(1.,1.,0.).len()<1800);
  assert!(PALETTE.iter().all(|color| (color >> 24)<=214 && ((color >> 8)&255)<=224));
 }
 #[test] fn no_nan_or_dangling_strokes() {
  assert!(web(f32::NAN,0.,1.).is_empty());
  for i in 0..80 {
   for Stroke(a,b,w,c) in web(i as f32/90.,0.6,1.) {
    assert!(a.len().is_finite() && b.len().is_finite() && w>0. && c<PALETTE.len());
   }
  }
 }
}
