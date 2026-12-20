//! Original continuous stereo synthesis. No file or device I/O on the game thread.
use std::{sync::Mutex,time::{Duration,Instant}};
use windows_sys::Win32::Media::Audio::*;
type Frame=[f32;8]; // speed, load, motor, wind gain, events, pan, range, effects gain
static INPUT:Mutex<Option<(Frame,Instant)>>=Mutex::new(None);
pub fn send(mut f:Frame){
 if let Ok(mut slot)=INPUT.try_lock(){
  if let Some((old,t))=*slot {if t.elapsed()<Duration::from_millis(150){f[4]=((old[4] as u32)|(f[4] as u32)) as f32;}}
  *slot=Some((f,Instant::now()));
 }
}
fn read()->Frame{
 if let Ok(mut lock)=INPUT.lock(){
  if let Some((f,t))=lock.as_mut(){
   if t.elapsed()<Duration::from_millis(220){let copy=*f;f[4]=0.;return copy;}
  }
 }
 [0.;8]
}
#[derive(Default)]
struct Mix{seed:u32,speed:f32,load:f32,motor:f32,phase:f32,wind:f32,low:[f32;2],mid:[f32;2],env:[f32;5],pan:[f32;5],clock:f32}
impl Mix{
 fn render(&mut self,f:Frame,out:&mut [i16]){
  let [speed,load,motor,wind,bits,pan,range,gain]=f;
  for i in 0..5{
   if bits as u32 & (1<<i)!=0{
    self.env[i]=gain*if i==1 {1./(1.+range*0.018)}else{1.};
    self.pan[i]=pan.clamp(-1.,1.);
   }
  }
  for pair in out.chunks_exact_mut(2){
   self.speed+=(speed-self.speed)*0.00056;
   self.wind+=(wind-self.wind)*0.001;
   self.load+=(load-self.load)*0.001;
   self.motor+=(motor*gain-self.motor)*0.001;
   let ramp=|a:f32,b:f32|((self.speed-a)/(b-a)).clamp(0f32,1.);
   let air=0.02*ramp(0.,10.)+0.18*ramp(10.,25.)+0.34*ramp(25.,45.)+0.32*ramp(45.,70.)+0.14*ramp(70.,90.);
   self.clock=(self.clock+0.0034)%std::f32::consts::TAU;
   self.phase=(self.phase+0.033+0.056*self.motor)%std::f32::consts::TAU;
   let winch=self.motor*(0.033*self.phase.sin()+0.014*(self.phase*4.).sin());
   let flutter=1.+0.16*self.clock.sin()*ramp(45.,70.);
   let mut shared=0.;
   for (ch,sample) in pair.iter_mut().enumerate(){
    self.seed=self.seed.wrapping_mul(1664525).wrapping_add(1013904223);
    let raw=(self.seed>>8) as f32/8388608.-1.;
    if ch==0 {shared=raw;}
    let n=shared+(raw-shared)*(0.2+0.8*ramp(10.,45.));
    self.low[ch]+=(n-self.low[ch])*0.033;
    self.mid[ch]+=(n-self.mid[ch])*0.29;
    let lo=self.low[ch];let mid=self.mid[ch];
    let air_mix=(mid*0.28+lo*(0.35+0.95*ramp(25.,60.))+n*0.034*ramp(45.,80.))*flutter;
    let mut value=air_mix*air*self.wind*(1.+0.14*self.load)+winch;
    let sounds=[(n-mid)*0.23+mid*0.32,lo*1.35+mid*0.21,self.phase.sin()*0.041+mid*0.066,(n-mid)*0.15+lo*0.41,air_mix*0.39];
    for i in 0..5 {value+=sounds[i]*self.env[i]*(1.+(2.*ch as f32-1.)*0.43*self.pan[i]);}
    *sample=(value.clamp(-0.48,0.48)*32767.) as i16;
   }
   for (v,d) in self.env.iter_mut().zip([0.9986,0.9992,0.99965,0.998,0.99982]){*v*=d;}
  }
 }
}
pub fn start(){
 let _=std::thread::Builder::new().name("P34-air".into()).spawn(||{
  // Four fixed 10 ms blocks. Only reuse a header after WinMM returns it.
  let mut mix=Mix::default();
  loop{
   let mut f=read();
   if f[3]<=0. && f[7]<=0.{std::thread::sleep(Duration::from_millis(35));continue;}
   let fmt=WAVEFORMATEX{wFormatTag:1,nChannels:2,nSamplesPerSec:24000,nAvgBytesPerSec:96000,nBlockAlign:4,wBitsPerSample:16,cbSize:0};
   let mut dev=std::ptr::null_mut();
   unsafe{
    if waveOutOpen(&mut dev,WAVE_MAPPER,&fmt,0,0,0)!=0{std::thread::sleep(Duration::from_secs(3));continue;}
    let mut pcm=[[0i16;480];4];
    let mut headers=[WAVEHDR::default();4];
    let size=size_of::<WAVEHDR>() as u32;
    let mut index=0usize;let mut idle=0;
    while idle<100{
     let h=headers.as_mut_ptr().add(index);
     if !(*h).lpData.is_null() && waveOutUnprepareHeader(dev,h,size)!=0{
      std::thread::sleep(Duration::from_millis(2));continue;
     }
     let buf=&mut pcm[index];mix.render(f,buf);
     *h=WAVEHDR{lpData:buf.as_mut_ptr().cast(),dwBufferLength:960,..Default::default()};
     if waveOutPrepareHeader(dev,h,size)!=0 || waveOutWrite(dev,h,size)!=0{std::thread::sleep(Duration::from_millis(500));break;}
     index=(index+1)%4;
     f=read();idle=if f[3]==0. && f[7]==0.{idle+1}else{0};
    }
    waveOutReset(dev);
    for h in &mut headers{if !h.lpData.is_null(){waveOutUnprepareHeader(dev,h,size);}}
    waveOutClose(dev);
   }
  }
 });
}
#[cfg(test)]
mod tests{
 use super::*;
 #[test] fn p34_capped_and_fades(){
  let mut m=Mix::default();let mut b=[0;480];
  m.render([100.,1.,1.,1.,31.,1.,4.,1.],&mut b);
  assert!(b.iter().any(|x|*x!=0)&&b.iter().all(|x|x.abs()<16000));
  for _ in 0..300 {m.render([0.;8],&mut b);}
  assert!(b.iter().all(|x|x.abs()<2));
 }
}
