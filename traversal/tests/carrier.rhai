// Synthetic adapter contract only. No game process or physics engine.
s.street=true;s.press=["F2"];s.rideTick(1,1.0);
if s.rideStage!="ready" {throw ["missing object",s.rideStage];}
s.press=[];s.dir=vec3(0.0,1.0,0.0);s.actualRag=false;
s.live=bodyState(s.pos,vec3(0.0,8.0,4.0),s.cfg);
if !s.rideTake(1) || !s.riding {throw "carrier missing";}
s.rideCoast(1,0.025,1.025);
if s.mockRide.y<0.19 || s.mockRide.z<=0.0 {throw "lost momentum";}
s.retireRide("stop");
if s.carriedMock || s.rideMode || s.riding {throw "cleanup failed";}
["carrier",s.mockRide.y,s.mockRide.z]
