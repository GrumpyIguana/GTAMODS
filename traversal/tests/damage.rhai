if s.guard_on {throw "normal damage expected";}
let fast=vec3(90.0,0.0,0.0);
if !hardHit(fast,zero(),true) || hardHit(fast,zero(),false) ||
   hardHit(vec3(89.4,0.0,0.0),zero(),true) || hardHit(fast,scale(fast,0.9),true) ||
   hardHit(scale(fast,4.0),zero(),true) {throw "impact threshold";}
