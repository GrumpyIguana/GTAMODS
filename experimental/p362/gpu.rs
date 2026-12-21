use super::Prim;
use std::cell::Cell;
thread_local! { static STATE:Cell<i32>=const{Cell::new(0)}; }
unsafe extern "C" {
    fn hybridClose(rig:*mut std::ffi::c_void);
    fn hybridPaint(rig:*mut *mut std::ffi::c_void,data:*const f32,count:i32,width:i32,height:i32,day:f32,rain:f32,
        dest:*mut u8,stride:i32,left:i32,top:i32,w:i32,h:i32,model:*const u8,model_size:usize,
        tile:*const u8,shader:*const u8,shader_size:usize)->i32;
}
pub(super) struct Rig(pub *mut std::ffi::c_void);
impl Drop for Rig {
    fn drop(&mut self) {
        // SAFETY: This painter exclusively owns its renderer, disposed before thread teardown.
        unsafe {hybridClose(self.0);}
    }
}
pub(super) fn paint(rig:&mut Rig,prims:&[Prim],bytes:&mut[u8],stride:i32,x:i32,y:i32,w:i32,h:i32)->bool {
    let mut buf=[[0f32;10];2];
    let (mut width,mut height,mut count,mut weather)=(0,0,0,[0.,0.]);
    for p in prims {
        if let Prim::Glove(hand)=p {
            if count==2{return false;}
            buf[count]=hand.0;count+=1;
            width=hand.1 as i32;height=hand.2 as i32;weather=hand.3;
        }
    }
    if count==0 || x<0 || y<0 || w<=0 || h<=0 || w>stride || x+w>width || y+h>height ||
       width>8192 || height>8192 || bytes.len()<stride as usize*h as usize*4 {return false;}
    STATE.with(|state|{
        if state.get()==0 && std::env::var_os("HIGHLINE_CPU_HANDS").is_some(){
            state.set(-1);crate::log!("HL362 arms P34.8 manual");
        }
        if state.get()<0 {return false;}
        let model=include_bytes!("../arm/arm.glb");
        let shader=include_bytes!("../arm/hands.hlsl");
        let tile:&[u8;524288]=include_bytes!("../assets/skin002/skin.tile");
        // SAFETY: Packed ten-float records, checked DIB stride and extent, static
        // assets. The C++ side only borrows the DIB and poses during this call.
        let ok=unsafe{hybridPaint(&mut rig.0,buf.as_ptr().cast(),count as i32,width,height,weather[0],weather[1],
            bytes.as_mut_ptr(),stride,x,y,w,h,model.as_ptr(),model.len(),tile.as_ptr(),shader.as_ptr(),shader.len())}==1;
        if !ok {state.set(-1);crate::log!("HL362 arms P34.8 fallback after D3D11 error");}
        else if state.get()==0 {state.set(1);crate::log!("HL362 arms P35 D3D11");}
        ok
    })
}
#[cfg(test)]
pub(super) fn active()->bool{STATE.with(|s|s.get()>0)}
