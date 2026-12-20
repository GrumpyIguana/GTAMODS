//! Original articulated viewmodel. Local +Z faces the eye, -Y points up the hand.
//! Project the rig into a small depth tile, then composite behind silk and HUD.
use super::Bounds;
use std::{cell::RefCell,ops::{Add,Sub,Mul},f32::consts::TAU};

pub(super) struct Hand(pub [f32;10],pub f32,pub f32);
#[derive(Clone,Copy,Default)]
struct V(f32,f32,f32);
impl Add for V{type Output=V;fn add(self,b:V)->V{V(self.0+b.0,self.1+b.1,self.2+b.2)}}
impl Sub for V{type Output=V;fn sub(self,b:V)->V{V(self.0-b.0,self.1-b.1,self.2-b.2)}}
impl Mul<f32> for V{type Output=V;fn mul(self,t:f32)->V{V(self.0*t,self.1*t,self.2*t)}}
impl V {
 fn dot(self,v:V)->f32{self.0*v.0+self.1*v.1+self.2*v.2}
 fn unit(self)->V{self*(1./self.dot(self).max(0.00001).sqrt())}
 fn mix(self,v:V,t:f32)->V{self+(v-self)*t}
}
const SKIN:V=V(188.,125.,94.);
const PINK:V=V(198.,119.,94.);
const NAIL:V=V(227.,164.,146.);
const CLOTH:V=V(33.,39.,48.);
const STRAP:V=V(21.,23.,26.);
#[derive(Clone,Copy,Default)]
struct Vertex{p:V,c:V}
#[derive(Default)]
struct Tile{w:usize,h:usize,pixels:Vec<Vertex>}
thread_local!{static TILE:RefCell<Tile>=RefCell::new(Tile::default());}
impl Tile {
 fn triangle(&mut self,a:Vertex,b:Vertex,c:Vertex){
  let e=b.p-a.p;let f=c.p-a.p;
  let det=e.0*f.1-e.1*f.0;
  if det.abs()<0.001{return;}
  let (x,y)=(a.p.0,a.p.1);
  let left=x.min(b.p.0).min(c.p.0).max(0.) as usize;
  let top=y.min(b.p.1).min(c.p.1).max(0.) as usize;
  let right=(x.max(b.p.0).max(c.p.0).ceil() as usize).min(self.w);
  let bottom=(y.max(b.p.1).max(c.p.1).ceil() as usize).min(self.h);
  let du=f.1/det;let dv= -e.1/det;
  for j in top..bottom {
   let dy=j as f32+0.5-y;
   let mut u=(left as f32+0.5-x)*du-dy*f.0/det;
   let mut v=(left as f32+0.5-x)*dv+dy*e.0/det;
   for i in left..right {
    if u>=-0.0001 && v>=-0.0001 && u+v<=1.0001 {
     let z=a.p.2+u*e.2+v*f.2;
     let pix=&mut self.pixels[j*self.w+i];
     if z>pix.p.2 {
      pix.p.2=z;
      pix.c=a.c+(b.c-a.c)*u+(c.c-a.c)*v;
     }
    }
    u+=du;v+=dv;
   }
  }
 }
}
struct Rig<'a>{tile:&'a mut Tile,origin:V,k:f32,side:f32,s:f32,c:f32,heat:f32}
const N:usize=24;
type Ring=[Vertex;N];
impl Rig<'_>{
 fn vertex(&self,p:V,n:V,tint:V)->Vertex{
  let k=self.k*620./(620.-p.2.clamp(-250.,190.));
  let screen=V(self.origin.0+self.side*k*(p.0*self.c+p.1*self.s),
               self.origin.1+k*(p.1*self.c-p.0*self.s),p.2);
  let n=n.unit();
  let light=n.dot(V(-0.52,-0.46,0.72)).max(0.);
  let rim=(1.-n.2.abs()).powi(3);
  let sheen=n.dot(V(-0.28,-0.24,0.93)).max(0.).powi(24);
  let fire=self.heat*((120.-p.1)/180.).clamp(0.,1.)*(1.-0.45*n.1);
  let rgb=tint*(0.51+0.62*light)+V(9.,13.,19.)*(rim+0.35)
       +V(24.,22.,20.)*sheen+V(121.,47.,8.)*fire;
  Vertex{p:screen,c:rgb}
 }
 fn bridge(&mut self,a:&Ring,b:&Ring){
  for j in 0..N {
   let next=(j+1)%N;
   self.tile.triangle(a[j],a[next],b[j]);
   self.tile.triangle(b[j],a[next],b[next]);
  }
 }
 // A skin cross-section in a bone's local frame.
 fn section(&self,p:V,u:V,v:V,rx:f32,rz:f32,col:V)->Ring{
  std::array::from_fn(|j|{
   let (s,c)=(TAU*j as f32/N as f32).sin_cos();
   self.vertex(p+u*(rx*c)+v*(rz*s),u*(c*rz)+v*(s*rx),col)
  })
 }
 fn limb(&mut self,rows:&[(f32,f32,f32,f32,f32,V)]){
  let mut prev=None;
  for &(x,y,z,w,d,tint) in rows {
   let r=self.section(V(x,y,z),V(1.,0.,0.),V(0.,0.,1.),w,d,tint);
   if let Some(a)=prev {self.bridge(&a,&r);}
   prev=Some(r);
  }
 }
 // Thin tapered surface details. The same depth test hides occluded creases.
 fn line(&mut self,a:V,b:V,width:f32,col:V){
  let e=b-a;let w=V(-e.1,e.0,0.).unit()*width;
  let p=|v|self.vertex(v,V(0.,0.,1.),col);
  let (l,r,t)=(p(a-w),p(a+w),p(b));
  self.tile.triangle(l,r,t);
 }
 fn finger(&mut self,base:V,yaw:f32,angles:[f32;3],lengths:[f32;3],radius:f32,palm:bool){
  let (s,c)=yaw.sin_cos();
  let u=V(c,s,0.);
  let mut origin=base;
  let mut prev=None;
  // The skin at each joint follows both neighboring phalanges.
  for joint in 0..3 {
   let angle=angles[joint];
   let (a,b)=angle.sin_cos();
   let axis=V(s*b,-c*b,-a);
   let dorsal=V(s*(-a),c*a,b);
   let len=lengths[joint];
   let radius=radius*[1.,0.89,0.79][joint];
   for (t,scale,tone) in [(0.,1.06,0.96),(0.11,1.045,1.03),(0.19,0.992,0.95),
                        (0.24,0.98,1.),(0.52,0.94,1.),(0.83,0.95,0.98),(1.,0.99,0.96)] {
    let bend=if joint>0 && t<0.24 {(angles[joint-1]-angle)*(0.5f32-t*2.).max(0.)}else{0.};
    let normal=dorsal*bend.cos()-axis*bend.sin();
    let ring=self.section(origin+axis*(t*len),u,normal,radius*scale,radius*scale*0.91,
                            SKIN.mix(PINK,if t<0.24 {0.72}else{0.23})*tone);
    if let Some(old)=prev {self.bridge(&old,&ring);}
    prev=Some(ring);
   }
   if joint>0 {
    for t in [0.11,0.20]{
     let center=origin+axis*(t*len)+dorsal*(radius*0.965);
     self.line(center-u*radius*0.62,center+u*radius*0.55,0.48,V(153.,89.,73.));
    }
   }
   if joint==2 {
    let end=origin+axis*len;
    for t in [0.38f32,0.69,0.91,1.] {
     let r=radius*(1.-t*t).sqrt();
     let ring=self.section(end+axis*(radius*0.83*t),u,dorsal,r,r*0.91,PINK);
     self.bridge(&prev.unwrap(),&ring);prev=Some(ring);
    }
    if !palm {
     let mut last=None;
     for (t,w,tone) in [(0.31,0.31,0.88),(0.39,0.57,1.03),(0.49,0.65,0.97),
                         (0.95,0.63,1.0),(1.06,0.60,1.11),(1.12,0.46,1.12),(1.14,0.02,1.08)] {
      let ring=self.section(origin+axis*(t*len)+dorsal*(radius*0.78),u,dorsal,w*radius,0.18*radius,NAIL*tone);
      if let Some(r)=last {self.bridge(&r,&ring);}
      last=Some(ring);
     }
    }
   }
   origin=origin+axis*len;
  }
 }
 fn model(&mut self,params:[f32;10]){
  let [_,_,_,curl,spread,effort,_,_,_,cast]=params;
  let flex=effort*4.+curl*2.;
  let skin=SKIN;let cuff=CLOTH;
  // Rolled canvas cuff and forearm profile, with the radius flaring at the wrist.
  self.limb(&[
   (0.,-4.,0.,34.,22.,skin),(0.,15.,0.,36.,24.,skin),(1.,32.,1.,34.,23.,skin),
   (1.,56.,2.,36.,24.,skin),(2.,93.,4.,42.+flex*0.32,28.,skin),
   (3.,147.,6.,52.+flex*0.7,36.+flex,skin),(3.,198.,9.,60.+flex,41.+flex,skin*0.93),
   (3.,211.,10.,62.+flex,43.+flex,skin*0.67),(3.,213.,10.,69.+flex,51.+flex,cuff*0.57),
   (2.,219.,10.,73.+flex,56.+flex,cuff*1.44),(1.,235.,12.,74.+flex,57.+flex,cuff),
   (2.,241.,12.,71.+flex,51.+flex,cuff*0.46),(1.,244.,12.,76.+flex,56.+flex,cuff*1.28),
   (0.,257.,13.,78.+flex,60.+flex,cuff),(0.,277.,14.,73.,54.,cuff*0.55),
   (0.,292.,15.,77.,57.,cuff),(0.,325.,18.,83.,65.,cuff*1.23),
   (0.,352.,18.,81.,62.,cuff*0.64),(0.,386.,22.,89.,71.,cuff),
   (0.,1000.,40.,119.,97.,cuff*0.51)]);
  // Palm, metacarpal arch and thenar eminence.
  // Sculpt the knuckles and tendons into one continuous dorsal surface.
  // Neighboring samples give smooth normals even as the knuckles rise.
  let mut grid=[[V::default();41];23];
  let mut tone=[[SKIN;41];23];
  for row in 0..23{
   let t=row as f32/22.;
   let width=34.+13.*(1.-(t*1.57).cos().powi(4));
   for j in 0..41{
    let q=j as f32*0.05-1.;
    let x=q*width-3.*(t*3.14).sin();
    let scallop=(q*6.28+0.18).cos();
    let y=15.-t*(108.-9.*q*q-4.*q)+t.powi(5)*scallop*4.5;
    let edge=(1.-q*q).max(0.).sqrt();
    let mut z=(23.+2.*(t*3.14).sin()-8.*t.powi(4))*edge;
    let mut warm=0.;
    for n in 0..4{
     let center=[-34.,-10.,13.,34.][n];
     let dx=x-center*(0.3+0.7*(t*1.22).min(1.));
     let dy=y+ [79.,85.,80.,70.][n];
     let bump=(-dx*dx/105.-dy*dy/134.).exp();
     z+=bump*(3.5+curl*4.8)+(0.9+effort*1.3)*(-dx*dx/18.-(y+48.).powi(2)/820.).exp();
     warm+=bump;
    }
    z-=((t-0.89).max(0.)*9.).powi(2)*10.;
    grid[row][j]=V(x,y,z);
    tone[row][j]=skin.mix(PINK,warm*0.91);
   }
  }
  let mut prev=None::<[Vertex;41]>;
  for row in 0..23{
   let line:[Vertex;41]=std::array::from_fn(|j|{
    let u=grid[row][(j+1).min(40)]-grid[row][j.saturating_sub(1)];
    let v=grid[(row+1).min(22)][j]-grid[row.saturating_sub(1)][j];
    let normal=V(v.1*u.2-v.2*u.1,v.2*u.0-v.0*u.2,v.0*u.1-v.1*u.0);
    self.vertex(grid[row][j],normal,tone[row][j])
   });
   if let Some(old)=prev{
    for j in 0..40{
     self.tile.triangle(old[j],old[j+1],line[j]);
     self.tile.triangle(line[j],old[j+1],line[j+1]);
    }
   }
   prev=Some(line);
  }
  for i in 0..4{
   let x=[-34.,-10.,13.,34.][i];let y=[-83.,-89.,-84.,-74.][i];
   let curl=curl*curl*(3.-2.*curl);
   let f=(curl*[0.91,1.,1.12,1.23][i]+cast*[0.04,0.86,0.95,0.06][i]).clamp(0.,1.);
   let relaxed=[0.06,0.11,0.18,0.25][i];
   let yaw=[-0.17,-0.044,0.076,0.23][i]*(0.32+spread*1.35)*(1.-f*0.82);
   let b=V(x,y,[4.,6.,5.,2.][i]);
   let l=[1.,1.09,1.01,0.81][i];
   let r=[12.1,12.,11.3,10.1][i];
   let angle=relaxed+f*0.93+effort*0.08;
   self.finger(b,yaw,[angle,angle+0.14+f*1.52,angle+0.22+f*2.43],
      [41.*l,26.*l,17.*l],r,false);
  }
  let opposition=curl*0.71+cast*0.14;
  self.limb(&[(-23.,-2.,0.,9.,10.,skin),(-33.,-20.,0.,16.,17.,skin),
   (-41.,-35.,-1.,17.,16.,skin),(-49.,-45.,-2.,13.,14.,skin),(-49.,-53.,-3.,8.,8.,skin)]);
  self.finger(V(-45.,-35.,-2.),-0.66-spread*0.30+opposition*0.26,
              [0.17+opposition,0.43+opposition*1.6,0.52+opposition*2.35],[24.,24.,18.],14.8,false);
  for y in [-5.,-2.,27.,32.] {
   self.line(V(-14.,y,22.),V(19.,y+2.,23.6),0.79,V(147.,85.,61.));
  }
  // Surface landmarks along the forearm, in its rest-space coordinates.
  let surface=|x:f32,y:f32|{
   let t=(y-32.)/166.;
   let w=34.+t*(26.+flex);
   V(x,y,2.7+t*(26.+flex)+(23.+t*(18.+flex))*((1.-((x-2.)/w).powi(2)).max(0.).sqrt()-1.)+22.)
  };
  for j in 0..3 {
   let mut last=None;
   for i in 0..19 {
    let y=36.+i as f32*8.;
    let x= -19.+j as f32*17.+(y*0.044+j as f32*2.7).sin()*4.5+(j as f32-1.)*y*0.05;
    let p=surface(x,y);
    if let Some(a)=last {
     self.line(a,p,1.22+effort*0.55,V(164.,118.,92.));
     self.line(a+V(-1.,0.,0.),p+V(-1.,0.,0.),0.79,skin*1.03);
    }
    last=Some(p);
   }
  }
  for i in 0..116 {
   let seed=(i as u32).wrapping_mul(0x91e10da5);
   let y=58.+(seed%149) as f32;
   let x=(((seed>>16)%100) as f32-50.)*(0.52+0.0025*y);
   let p=surface(x,y);
   self.line(p,p+V(1.8+x*0.04,3.+((seed>>8)%7) as f32,1.),0.62,V(160.,106.,81.));
  }
  // Narrow woven elastic, sewn edges and a flush black port at local zero.
  self.limb(&[(0.,-7.,0.,36.,24.,STRAP),(0.,-5.,0.,38.,25.,STRAP*1.6),
    (0.,-3.,0.,38.,25.5,STRAP),(0.,14.,0.,39.,26.,STRAP),
    (0.,16.,0.,39.,26.,STRAP*1.6),(0.,18.,0.,37.,25.,STRAP)]);
  for i in -9..10 {
   let x=i as f32*3.5;
   let z=26.*(1.-(x/39.).powi(2)).sqrt()+0.45;
   self.line(V(x,12.,z),V(x+2.,12.,z),0.86,V(71.,66.,59.));
  }
  self.limb(&[(0.,-8.,25.,5.,2.,STRAP),(0.,-5.,25.,9.,4.,STRAP*1.8),
   (0.,8.,25.,9.,4.,STRAP),(0.,12.,25.,6.,3.,STRAP*0.6)]);
  self.limb(&[(0.,-4.,29.,2.,1.,CLOTH),(0.,0.,29.,4.,2.,V(4.,4.,5.)),(0.,4.,29.,2.,1.,STRAP)]);
 }
}
impl Hand {
 fn geometry(&self)->(f32,f32,f32){
  (self.0[0]*self.1,self.0[1]*self.2,self.2/1080.*self.0[8].clamp(0.55,1.35))
 }
 pub fn bounds(&self)->Bounds{
  let (x,y,k)=self.geometry();
  let edge=x+self.0[2]*((self.2-y).max(0.)*self.0[7].clamp(0.,0.9).tan());
  Bounds{left:x.min(edge)-if self.0[2]>0. {220.*k}else{158.*k},top:y-226.*k,right:x.max(edge)+if self.0[2]>0. {158.*k}else{220.*k},bottom:self.2}
 }
 pub fn paint(&self,buffer:&mut [u8],stride:i32,w:i32,h:i32,ox:f32,oy:f32){
  let (x,y,k)=self.geometry();
  let b=self.bounds();
  let l=(b.left-ox).max(0.) as usize;
  let t=(b.top-oy).max(0.) as usize;
  let r=((b.right-ox).ceil() as usize).min(w as usize);
  if l>=r || t>=h as usize{return;}
  TILE.with(|cell|{
   let tile=&mut *cell.borrow_mut();
   tile.w=r-l;tile.h=h as usize-t;
   let size=tile.w*tile.h;
   if tile.pixels.len()<size {tile.pixels.resize(size,Vertex::default());}
   tile.pixels[..size].fill(Vertex{p:V(0.,0.,-999.),c:V::default()});
   let (sin,cos)=(self.0[7]+0.075*self.0[5]-0.05*self.0[9]).sin_cos();
   let origin=V(x-ox-l as f32,y-oy-t as f32,0.);
   Rig{tile,origin,k,side:self.0[2],s:sin,c:cos,heat:self.0[6]}.model(self.0);
   for (j,row) in tile.pixels[..size].chunks_exact(tile.w).enumerate(){
    let start=((t+j)*stride as usize+l)*4;
    for (i,p) in row.iter().enumerate(){
     if p.p.2< -998.{continue;}
     let dst=&mut buffer[start+i*4..start+i*4+4];
     let alpha=1.-dst[3] as f32/255.;
     let u=(i as f32-origin.0) as i32 as u32;
     let v=(j as f32-origin.1) as i32 as u32;
     let hash=(u.wrapping_mul(73856093)^v.wrapping_mul(19349663)).wrapping_mul(0x85ebca6b);
     let grain=((hash>>24) as f32-128.)*0.029;
     for (channel,color) in dst.iter_mut().zip([p.c.2,p.c.1,p.c.0]){
      *channel=(*channel as f32+alpha*(color+grain)) as u8;
     }
     dst[3]=255;
    }
   }
  });
 }
}
