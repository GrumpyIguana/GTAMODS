//! Embedded linear frame blocks. The host is a premultiplied BGRA layered window.
//! Shade only the projected footprint; no GPU readback or runtime image decoder.
use crate::overlay::Bounds;
use std::f32::consts::{PI,TAU};
static ROCK:&[u8;512*512*4]=include_bytes!(concat!(env!("OUT_DIR"),"/lava.bin"));
static FIRE:&[u8;64*200*200*3]=include_bytes!(concat!(env!("OUT_DIR"),"/charge.bin"));
static BLAST:&[u8;64*128*128*4]=include_bytes!(concat!(env!("OUT_DIR"),"/burst.bin"));
type Color=[f32;4];
fn sat(x:f32)->f32{x.clamp(0.,1.)}
#[inline]
fn tex<const N:usize,const C:usize>(src:&[u8],frame:usize,u:f32,v:f32)->Color{
    // Texel centers within an isolated frame; taps never cross an atlas seam.
    let x=sat(u)*(N-1) as f32;
    let y=sat(v)*(N-1) as f32;
    let ix=(x as usize).min(N-2);
    let iy=(y as usize).min(N-2);
    let i=((frame%64*N+iy)*N+ix)*C;
    let (fx,fy)=(x-ix as f32,y-iy as f32);
    let mut out=[0.;4];
    for c in 0..C{
        let a=i+c;let b=a+N*C;
        let lerp=|j:usize|src[j] as f32*(1.-fx)+src[j+C] as f32*fx;
        out[c]=(lerp(a)*(1.-fy)+lerp(b)*fy)/255.;
    }
    out
}
pub struct Canvas<'a>{buf:&'a mut [u8],stride:usize,w:i32,h:i32,ox:f32,oy:f32}
impl<'a> Canvas<'a>{
    pub fn new(buf:&'a mut [u8],stride:i32,w:i32,h:i32,ox:f32,oy:f32)->Self{
        Self{buf,stride:stride as usize,w,h,ox,oy}
    }
    // Rotated quad rasterization in local [-1,1] space. Inputs are premultiplied.
    fn quad(&mut self,p:(f32,f32),rx:f32,ry:f32,a:f32,step:usize,mut shader:impl FnMut(f32,f32)->Color){
        if rx<0.25 || ry<0.25{return;}
        let (s,c)=a.sin_cos();
        let (x,y)=(p.0-self.ox,p.1-self.oy);
        let (w,h)=(rx*c.abs()+ry*s.abs(),rx*s.abs()+ry*c.abs());
        for j in (((y-h) as i32).max(0)..((y+h).ceil() as i32).min(self.h)).step_by(step){
            let dy=j as f32+0.5-y;
            for i in (((x-w) as i32).max(0)..((x+w).ceil() as i32).min(self.w)).step_by(step){
                let dx=i as f32+0.5-x;
                let (u,v)=((dx*c+dy*s)/rx,(dy*c-dx*s)/ry);
                if u.abs()>1. || v.abs()>1. {continue;}
                let [r,g,b,a]=shader(u,v);
                if a<=0. {continue;}
                for row in j..(j+step as i32).min(self.h) {
                for col in i..(i+step as i32).min(self.w) {
                let k=(row as usize*self.stride+col as usize)*4;
                let pixel=&mut self.buf[k..k+4];
                // Preserve additive contributions inside the overlay without invalid
                // RGB > alpha at the Windows compositor boundary.
                let inv=1.-sat(a);
                let mut alpha=255.*sat(a)+pixel[3] as f32*inv;
                for (ch,val) in pixel[..3].iter_mut().zip([b,g,r]){
                    *ch=(val*255.+*ch as f32*inv) as u8;
                    alpha=alpha.max(*ch as f32);
                }
                pixel[3]=alpha as u8;
                }}
            }
        }
    }
    fn glow(&mut self,p:(f32,f32),radius:f32,col:Color){
        self.quad(p,radius,radius,0.,if radius>96. {2} else {1},|x,y|{
            let f=(1.-x*x-y*y).max(0.).powi(2);
            col.map(|c|c*f)
        });
    }
    fn flame(&mut self,p:(f32,f32),w:f32,h:f32,angle:f32,frame:usize,gain:f32){
        self.quad(p,w,h,angle,if w>48. {2} else {1},|x,y|{
            // The useful region of each 200px tile is a narrow rising plume.
            let curl=(y*y-0.18)*0.27;
            let [r,g,b,_]=tex::<200,3>(FIRE,frame,0.49+0.178*(x+curl),0.5+0.5*y);
            let k=sat((r-0.042)*6.)*gain*sat((1.-x.abs())*6.)*sat((1.-y.abs())*9.);
            [r*k,(g*0.56+r*r*0.32)*k,b*k*0.26,k*r*0.42]
        });
    }
    fn burst(&mut self,p:(f32,f32),size:f32,angle:f32,age:f32,gain:f32){
        if !(0.0..1.).contains(&age){return;}
        let frame=(age*64.) as usize;
        self.quad(p,size,size*1.3,angle,if size>105. {2} else {1},|x,y|{
            let [r,g,b,a]=tex::<128,4>(BLAST,frame,x*0.5+0.5,y*0.5+0.5);
            let k=gain*sat((1.-x*x-y*y)*4.);
            [k*r,k*g*0.89,k*b*0.70,k*a*0.68]
        });
    }
}
pub struct Effect{mode:u8,p:(f32,f32),r:f32,q:f32,t:f32,d:(f32,f32),yaw:f32,pitch:f32}
impl Effect{
    pub fn new([mode,x,y,r,q,t,dx,dy,yaw,pitch]:[f32;10],w:f32,h:f32)->Self{
        Self{mode:mode as u8,p:(x.clamp(-1.,2.)*w,y.clamp(-1.,2.)*h),
            r:(r*h).clamp(0.5,if mode==3. {200.} else {128.}),q:sat(q),t:t.clamp(0.,3600.),
            d:((dx*w).clamp(-560.,560.),(dy*h).clamp(-560.,560.)),yaw,pitch}
    }
    pub fn bounds(&self)->Bounds{
        let margin=self.r*3.6+6.;
        Bounds{left:self.p.0+self.d.0.min(0.)-margin,top:self.p.1+self.d.1.min(0.)-margin,
            right:self.p.0+self.d.0.max(0.)+margin,bottom:self.p.1+self.d.1.max(0.)+margin}
    }
    fn sphere(&self,dst:&mut Canvas){
        let (sp,cp)=self.pitch.sin_cos();
        let spin=(self.yaw+self.t*0.87)/TAU;
        let flicker=1.+0.07*(self.t*17.).sin()+0.035*(self.t*29.).cos();
        let hot=(1.05+0.50*self.q)*flicker;
        dst.quad(self.p,self.r,self.r,0.,1,|x,y|{
            let rr=x*x+y*y;
            if rr>=1. {return [0.;4];}
            let z=(1.-rr).sqrt();
            let u=(x.atan2(z*cp+y*sp)/TAU+spin).rem_euclid(1.);
            let v=0.5-(z*sp-y*cp).clamp(-1.,1.).asin()/PI;
            let [r,g,b,e]=tex::<512,4>(ROCK,0,u,v);
            let e=e*0.74+0.26*tex::<512,4>(ROCK,0,u+0.003,v+0.004)[3];
            let shade=0.32+0.58*sat(0.84*z-0.38*y+0.31*x);
            let rim=(1.-z).powi(3);
            let lava=sat((e-0.025)*3.55*hot);
            let white=sat((e*hot-0.34)*2.8);
            let a=sat((1.-rr)*self.r*0.6);
            [sat(r*shade+lava+rim*0.92)*a,sat(g*shade+lava*lava*0.37+white*0.67+rim*0.32)*a,
             sat(b*shade*0.74+white*white*0.64+rim*0.045)*a,a]
        });
    }
    pub fn paint(&self,dst:&mut Canvas){
        let (x,y)=self.p;let (r,t,q)=(self.r,self.t,self.q);
        let (dx,dy)=self.d;
        let flight=self.mode==1;
        let impact=self.mode==3;
        let angle=if dx.abs()+dy.abs()>1. {dy.atan2(dx)+PI*0.5} else {0.};
        let frame=(t*35.) as usize;
        let near=r>13.;
        let wind=|i:f32|(t*9.+i*2.4).sin();
        if self.mode==2 {
            dst.burst((x+0.32*dx,y+0.32*dy),r*1.65,angle,t/0.34,1.24);
            return;
        }
        if impact {
            let f=sat(t/0.8);
            for n in 0..3 {
                let a=n as f32;
                let s=f*(1.-f)*0.70;
                dst.glow((x+r*(a-1.)*0.47,y-r*(f*1.48+a*0.14)),r*(0.38+f),[0.13*s,0.09*s,0.07*s,s]);
            }
            dst.burst(self.p,r*1.56,t*0.4,t/0.64,1.43);
            dst.burst(self.p,r*1.15,PI-0.6,t/0.48,1.15);
            let flash=sat(1.-t/0.115);
            dst.glow(self.p,r*(0.38+0.57*flash),[flash,flash*0.93,flash*0.76,flash]);
        } else {
            if near {
                let drift=(0.47*t).fract();
                let smoke=0.14*(drift*PI).sin();
                dst.glow((x+dx*0.62,y+dy*0.62-r*(0.68+drift)),r*1.32,[0.14*smoke,0.10*smoke,0.08*smoke,smoke]);
            }
            dst.glow(self.p,1.9*r,[0.38,0.079,0.015,0.23]);
            if flight {
                let length=dx.hypot(dy);
                let n=if near {7} else {3};
                for j in (1..=n).rev(){
                    let a=j as f32/n as f32;
                    let wobble=r*a*0.37*wind(a*2.);
                    let p=(x+a*dx+wobble*angle.cos(),y+a*dy+wobble*angle.sin());
                    let f=1.-a*0.78;
                    dst.glow(p,r*f*1.42,[0.46*f,0.095*f,0.01,0.21*f]);
                    dst.flame(p,r*f*1.38,r*f*1.96+0.24*length,angle+0.13*wind(a*3.),frame+j*13,1.06*f);
                }
            }
            let layers=if near {13} else {5};
            for i in 0..layers {
                let f=i as f32;
                let a=if flight {angle+(f/(layers-1) as f32-0.5)*4.4} else {TAU*f/layers as f32+t*0.55};
                let a=a+0.14*wind(f);
                let p=(x+a.sin()*r*0.85,y-a.cos()*r*0.85);
                let sweep=if flight {0.59*angle+0.41*a} else {a+0.9+0.28*wind(f+0.3)};
                let h=r*(0.94+0.17*q+0.43*wind(f+0.5));
                dst.flame(p,r*(0.82+0.15*wind(f)),h,sweep,frame+i*17,0.75+0.23*q);
            }
            self.sphere(dst);
            if near {
                for i in 0..7{
                    let a=t*1.54+i as f32*TAU/7.;
                    dst.flame((x+r*0.97*a.sin(),y-r*0.97*a.cos()),r*0.43,r*1.03,a+1.42,frame+21*i,0.73);
                }
            }
        }
        for i in 0..if near {28} else {8}{
            let seed=i as f32*0.618034;
            let rand=(seed*seed*193.34).fract();
            let life=if impact {t/(0.28+0.52*rand)} else {(t*(1.1+seed.fract())+seed).fract()};
            if life>=1. {continue;}
            let a=seed*TAU+life*if impact {0.24} else {2.35};
            let dist=r*if impact {0.24+(1.0+1.6*(seed*23.31).fract())*life} else if flight {0.84+0.63*life} else {2.1-life};
            let p=(x+dx*life+dist*a.cos(),y+dy*life+dist*a.sin()+if impact {r*life*life*0.9} else {-life*r*0.42});
            let f=sat(5.*life)*sat(2.4*(1.-life));
            let size=(r*if impact {0.031+rand*0.038} else {0.011+rand*0.039}).clamp(1.1,5.);
            if impact && i%3==0 {
                dst.quad(p,size*1.7,size*0.84,a+t*5.,1,|x,y|{
                    let edge=sat((1.-x*x-y*y)*6.);
                    [edge*f,edge*f*0.36,edge*f*0.05,edge*f]
                });
            }
            dst.glow(p,size,[f,0.53*f,0.10*f,f]);
        }
    }
}
#[cfg(test)]
mod tests{
    use super::*;
    #[test]
    fn hellfire_dispatch(){
        let engine=crate::api::engine();
        let bundle=std::fs::read_to_string("traversal/highline.rhai").unwrap();
        let _=engine.compile(bundle).expect("installed engine must parse the bundle");
        assert!(engine.eval::<bool>("draw_hellfire([-1,0,0,0,0,0,0,0,0,0])").unwrap());
        assert!(!engine.eval::<bool>("draw_hellfire([0])").unwrap());
    }
    #[test]
    fn hellfire_render(){
        let mut items=Vec::new();
        for (mode,x,y,r,q,t,dx) in [(0.,0.16,0.24,0.059,0.,0.44,0.),(0.,0.47,0.24,0.10,1.,1.81,0.),
          (2.,0.81,0.24,0.085,1.,0.21,0.06),(1.,0.41,0.74,0.079,0.95,0.27,-0.26),(3.,0.775,0.74,0.118,1.,0.36,0.)]{
            items.push(crate::overlay::Item::Hellfire([mode,x,y,r,q,t,dx,0.,0.3,0.21]));
        }
        if let Ok(file)=std::env::var("HF_RENDER"){crate::overlay::tests::render_png(&items,&[],std::path::Path::new(&file));}
        let mut pix=vec![0;320*240*4];
        for frame in 0..64{
            let mut dst=Canvas::new(&mut pix,320,320,240,0.,0.);
            let fx=Effect::new([1.,0.5,0.5,0.14,0.9,frame as f32/35.,-0.3,0.,0.4,0.3],320.,240.);
            fx.paint(&mut dst);
            dst.burst((25.,14.),18.,0.3,frame as f32/64.,1.);
        }
        assert!(pix.chunks_exact(4).all(|p|p[..3].iter().all(|c|*c<=p[3])));
        assert!(pix.chunks_exact(4).filter(|p|p[2]>120).count()>1000);
    }
}
