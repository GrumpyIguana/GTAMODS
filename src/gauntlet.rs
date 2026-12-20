// Original screen-space articulated glove. Local origin is the cable nozzle.
// All dimensions scale with viewport height. No ped or camera transforms.
use super::*;
use windows::Win32::Graphics::Direct2D::D2D1_ELLIPSE;
pub(super) struct Hand(pub [f32;10],pub f32,pub f32);
impl Hand {
 fn geometry(&self)->(f32,f32,f32){
  (self.0[0]*self.1,self.0[1]*self.2,self.2/1080.*self.0[8].clamp(0.55,1.35))
 }
 pub fn bounds(&self)->Bounds{
  let (x,y,k)=self.geometry();
  let edge=x+self.0[2]*260.*k;
  Bounds{left:x.min(edge)-215.*k,right:x.max(edge)+215.*k,top:y-224.*k,bottom:self.2}
 }
 pub fn paint(&self,target:&ID2D1DCRenderTarget,ox:f32,oy:f32)->windows::core::Result<()>{
  let (x,y,k)=self.geometry();
  let [_,_,side,curl,spread,effort,heat,tilt,_,cast]=self.0;
  let (s,c)=tilt.sin_cos();
  let at=|a:f32,b:f32| Vector2{X:x-ox+side*k*(a*c+b*s),Y:y-oy+k*(b*c-a*s)};
  // One mutable brush per hand. Rounded links share endpoints at each joint.
  unsafe {
   let brush=target.CreateSolidColorBrush(&rgba(0xffffffff,1.),None)?;
   let link=|a:Vector2,b:Vector2,r:f32,col:u32|{
    let mut color=rgba(col,1.);
    color.r+=(1.-color.r)*heat*0.67;
    color.g+=(1.-color.g)*heat*0.19;
    brush.SetColor(&color);
    let radius=r*k;
    target.DrawLine(a,b,&brush,2.*radius,None);
    for point in [a,b]{target.FillEllipse(&D2D1_ELLIPSE{point,radiusX:radius,radiusY:radius},&brush);}
   };
   let line=|u,v,l,m,r,col|link(at(u,v),at(l,m),r,col);
   let ink=0x090c11ff;let seam=0x49515aff;let cloth=0x202631ff;let pad=0x151a21ff;
   // Taper from the elbow to the gauntlet, with a raised stitched panel.
   let end=Vector2{X:x-ox+side*k*(225.+35.*effort),Y:self.2-oy+110.*k};
   let start=at(0.,26.);
   let mut last=end;
   for j in (0..=24).rev(){
    let t=j as f32/24.;
    let p=Vector2{X:start.X+(end.X-start.X)*t,Y:start.Y+(end.Y-start.Y)*t};
    let r=46.+(48.+9.*effort)*t;
    let shift=|a:f32|Vector2{X:p.X+side*a*k*r,Y:p.Y};
    link(last,p,r,ink);last=p;
    link(shift(-0.09),shift(-0.09),r*0.91,pad);
    link(shift(-0.36),shift(-0.36),r*0.56,if j%4==0 {0x252c35ff}else{cloth});
   }
   link(at(-32.,39.),Vector2{X:end.X-side*68.*k,..end},1.7,seam);
   line(-22.,-31.,22.,-31.,32.,ink);
   line(-24.,-44.,22.,-44.,26.,cloth);
   // Three links per finger. Staggered curl, splay and foreshortening.
   for i in (0..4).rev(){
    let u=(i as f32-1.5)*23.;
    let len=[37.,41.,37.,30.][i];
    let flex=(curl+cast*if i==1||i==2 {0.85}else{0.}).min(1.);
    let mut a=at(u,-57.+(i as f32-1.).abs()*4.);
    let mut dx=u;let mut dy= -60.;
    for j in 0..3{
     let ang=u*(0.003+spread*0.009)+flex*[0.47,1.67,2.54][j];
     let l=len*[1.,0.76,0.58][j];
     dx+=ang.sin()*l;dy-=ang.cos()*l;
     let b=at(dx,dy);
     let r=12.6-j as f32*1.45-if i==3 {1.4}else{0.};
     link(a,b,r,ink);link(a,b,r-2.,if j==0{cloth}else{pad});
     link(a,Vector2{X:a.X+(b.X-a.X)*0.65,Y:a.Y+(b.Y-a.Y)*0.65},r*0.54,0x353d47ff);
     link(a,a,2.2,seam);a=b;
    }
    line(u,-54.,u*0.8,-41.,10.6,ink);
    line(u,-55.,u*0.8,-46.,8.1,0x343c46ff);
    line(u-4.,-58.,u+3.,-58.,1.2,0x77828dff);
    line(u*0.78,-34.,u*0.61,-16.,1.,seam);
   }
   let thumb= -64.-spread*13.+23.*curl;
   line(-31.,-20.,thumb,-39.,16.,ink);line(-31.,-21.,thumb,-40.,12.,cloth);
   line(thumb,-39.,thumb+28.*curl,-68.+curl*8.,13.,pad);
   line(thumb,-42.,thumb+28.*curl,-64.+curl*8.,7.,seam);
   line(-40.,14.,40.,14.,22.,ink);line(-39.,14.,39.,14.,17.,cloth);
   for i in -6..=6 {let t=i as f32*7.;line(t,4.,t+3.,23.,1.,seam);}
   line(0.,2.,0.,35.,23.,ink);line(0.,2.,0.,33.,19.,0x67727eff);
   line(0.,3.,0.,34.,16.,0x29313aff);line(-12.,3.,-12.,32.,1.7,0xb1bcc4ff);
   for u in [-9.,9.] {line(u,28.,u,28.,2.1,0xaab5beff);}
   line(-4.,19.,4.,19.,1.7,0x86dceaff);
   line(0.,0.,0.,0.,11.,0xabb7c1ff);line(0.,0.,0.,0.,8.,ink);
   line(0.,0.,0.,0.,3.5,0xb4dcefff);
  }
  Ok(())
 }
}
