// Direct UI lifecycle with synthetic phase samples. No engine tasks.
s.requests=0;s.stops=0;s.releases=0;
s.press=["F11"];s.previewTick(1.0);
if !s.previewOpen || s.clipRequested {throw "preview opened incorrectly";}
s.press=["ENTER"];s.previewTick(1.1);
if s.requests!=1 || s.clipSent {throw "dictionary not awaited";}
s.loadedAnim=true;s.press=[];s.previewTick(1.2);
if !s.clipSent || s.clipGround {throw "false positive";}
for i in 0..4 {s.mockPhase=0.04*i.to_float();s.previewTick(1.3+0.1*i.to_float());}
if !s.clipGround || s.clipAir {throw ["wrong state",s.clipStatus];}
s.press=["PAGEDOWN"];s.previewTick(2.0);
if s.pick!=1 || s.requests!=2 || s.releases!=1 || s.stops!=1 {throw "change";}
s.press=["F11"];s.previewTick(2.1);
if s.previewOpen || s.releases!=2 || s.stops!=2 {throw "cleanup";}
["P30 selector",s.requests,s.stops,s.releases]
