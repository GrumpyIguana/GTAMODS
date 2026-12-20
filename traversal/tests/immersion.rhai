s.allowOrbit=true;s.fpRetry=0.0;s.pan=0.0;s.angle=0.35;s.frame();
if s.fpId==0 || !s.vmOK || s.vmAt!=s.time {throw ["frame",s.vmAt,s.time,s.vmOK];}
for pair in [[0.0,0.0],[15.0,0.0],[25.0,2.0],[40.0,4.0],[60.0,7.0],[90.0,9.0]] {
 if lensRise(pair[0])!=pair[1] {throw "FOV";}
}
s.air=true;s.fpYaw=0.0;s.fpPitch=0.42;
for side in [1.0,-1.0] {
 s.keys=["PAD_RT","PAD_A"];
 for i in 0..9 {s.frame();}
 if !s.vmOK || !s.vmLine || !s.vmLinked || s.vmSide!=side || s.vmEffort<=0.0 {throw ["wrist",s.vmOK,s.vmLine,s.vmLinked,s.vmSide,s.vmEffort];}
 s.keys=[];s.frame();
 if s.vmLinked || s.vmDrop!=s.time || !s.vmOK {throw "release";}
}
s.cast="CHARGING";s.castArm=4;s.castAge=0.6;s.throwTime= -1.0;s.follow= -1.0;
s.handFrame(s.time);
s.cfg.webAudio=false;s.cfg.windAudio=false;s.cfg.firstPersonArms=false;s.cfg.enhancedWebRendering=false;
s.handFrame(s.time);
["P34",s.vmOK]
