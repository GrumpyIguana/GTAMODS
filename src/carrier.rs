//! One offline carrier. Only the async result belongs to us, never a nearby prop.
use crate::{api::{Entity,Vec3},image,natives,tick};
use std::sync::Mutex;
const CREATE:u64=0xB5D931480F975EE7;
const MODEL:u64=0x602e40d7731842cb; // prop_am_orn_clown_01b, MM3 x64-128 low
#[repr(C)]
#[derive(Default)]
struct Holder { handle:[u64;4], owner:usize, slot:u32, reason:u32 }
unsafe extern "C" {
    fn flight_token(base:usize,size:usize,h:*mut Holder)->u32;
    fn flight_pin(base:usize,h:*mut Holder,task:u64)->i32;
    fn flight_poll(base:usize,size:usize,h:*mut Holder,result:*mut u64)->i32;
}
#[derive(Default)]
struct Spawn {
    holder:Holder, pending:bool, wanted:bool, failed:bool, object:[u64;2], status:String,
}
static SPAWN:Mutex<Option<Box<Spawn>>>=Mutex::new(None);
fn call(id:u64,args:&[u64])->Option<u64>{
    if !tick::in_tick(){return None;}
    // SAFETY: only called from the elected script tick. Arguments are values
    // or the address of a local entity pair that survives the synchronous call.
    unsafe {natives::call(id,args).ok().map(|r|r[0])}
}
impl Spawn {
    fn service(&mut self) {
        if self.pending && !self.failed {
            // SAFETY: the boxed holder stays at a fixed address until completion.
            match unsafe {flight_poll(image::base(),image::size(),&mut self.holder,self.object.as_mut_ptr())} {
                0=>{self.status.clear();return;},
                2=>{if self.status.is_empty(){self.status="waiting for original collector".into();}return;},
                1=>{self.pending=false;self.status.clear();},
                n=>{
                    self.failed=n != -1 && n != -4;
                    self.pending=self.failed;
                    self.wanted=false;
                    self.status=match n {
                        -1=>"engine returned object task error",
                        -3=>"build changed during task",
                        -4=>"completed task returned null entity",
                        _=>"task handle resolution fault; restart required",
                    }.into();
                    crate::log!("P32 {}",self.status);return;
                }
            }
        }
        if !self.wanted && self.object[0]!=0 {
            let mut handle=self.object;
            match call(0xD1F0E9882BD42914,&handle) {
                Some(0)=>self.object=[0;2],
                Some(_)=>{
                    let ptr=handle.as_mut_ptr() as u64;
                    if call(0x42E65B68B32C7387,&[ptr]).is_some() && call(0xD1F0E9882BD42914,&self.object)==Some(0) {self.object=[0;2];}
                    else if self.status.is_empty(){self.status="cleanup pending".into();crate::log!("P32 cleanup pending");}
                }
                _=>{}
            }
        }
    }
    fn start(&mut self,pos:Vec3)->Result<(),String> {
        if self.failed {return Err(self.status.clone());}
        if self.pending {return Err("previous task still draining".into());}
        if self.object[0]!=0 {return Err("previous object still owned".into());}
        if !(pos.x.abs()<32768. && pos.y.abs()<32768. && pos.z.abs()<2700.) {
            return Err("invalid spawn coordinates".into());
        }
        self.status.clear();
        self.holder=Holder::default();
        let base=image::base();
        // SAFETY: C validates the build, both helpers and current program.
        let token=unsafe {flight_token(base,image::size(),&mut self.holder)};
        if token==0 {
            return Err(match self.holder.reason {
                1=>"unsupported game build",2=>"pin signature mismatch",3=>"release signature mismatch",
                4=>"no active game TLS context",5=>"invalid collector or handle stride",
                6=>"script program unavailable",7=>"invalid program type table",
                8=>"object task absent in current program",9=>"program metadata read fault",
                _=>"build verification fault",
            }.into());
        }
        let [x,y]=pos.slots();
        // SAFETY: checked script tick, packed scalar arguments and program-local token.
        let raw=unsafe {natives::call(CREATE,&[MODEL,x,y,0,1,0,0,0,0,0,token as u64])}
            .map_err(|e| format!("CREATE_OBJECT {e:?}"))?[0];
        if raw==0{return Err("CREATE_OBJECT returned null task".into());}
        // SAFETY: pin before yielding. Only flight_poll releases a completed task.
        if unsafe {flight_pin(base,&mut self.holder,raw)}==0 {
            self.failed=true;self.status="task pin failed; restart required".into();return Err(self.status.clone());
        }
        crate::log!("P32 object requested via validated TLS slot {}",self.holder.slot);
        self.pending=true;self.wanted=true;Ok(())
    }
}
pub fn service(){
    if !tick::in_tick(){return;}
    if let Some(s)=SPAWN.lock().unwrap_or_else(|e|e.into_inner()).as_mut(){s.service();}
}
pub fn register(engine:&mut rhai::Engine){
    engine.register_fn("carrier_start",|p:Vec3|->String{
        if !tick::in_tick(){return "outside script tick".into();}
        SPAWN.lock().unwrap_or_else(|e|e.into_inner()).get_or_insert_with(Box::default).start(p)
            .err().unwrap_or_default()
    });
    engine.register_fn("carrier_status",||->String{
        SPAWN.lock().unwrap_or_else(|e|e.into_inner()).as_ref().map_or_else(String::new,|s|s.status.clone())
    });
    engine.register_fn("carrier_result",||->Entity{
        let s=SPAWN.lock().unwrap_or_else(|e|e.into_inner());
        Entity(s.as_ref().filter(|s|s.wanted && !s.failed && !s.pending).map_or([0;2],|s|s.object))
    });
    engine.register_fn("carrier_remove",||{
        if !tick::in_tick(){return;}
        if let Some(s)=SPAWN.lock().unwrap_or_else(|e|e.into_inner()).as_mut(){
            s.wanted=false;s.service();
        }
    });
    engine.register_fn("carrier_heading",|v:Vec3|(-v.x).atan2(v.y));
}
