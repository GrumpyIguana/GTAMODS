if s.guard_on {throw "normal damage expected";}
if chipAllowed(1,200,1) || chipAllowed(190,200,200) || !chipAllowed(200,200,200) {throw "chip floor";}
s.wallCover(1,1.0);
if s.damageAllowed!=false {throw "wall shield";}
s.clearWall();
if s.damageAllowed!=true {throw "shield cleanup";}
s.damageAllowed=false;s.wallCover(1,2.0);s.clearWall();
if s.damageAllowed!=false {throw "foreign protection";}
s.damageAllowed=true;
let fast=vec3(90.0,0.0,0.0);
if !hardHit(fast,zero(),true) || hardHit(fast,zero(),false) ||
   hardHit(vec3(89.4,0.0,0.0),zero(),true) || hardHit(fast,scale(fast,0.9),true) ||
   hardHit(scale(fast,4.0),zero(),true) {throw "impact threshold";}
s.panel=false;s.checkWall(1,zero(),fast,3.0);
s.checkWall(1,zero(),fast,3.02);s.clearWall();
s.checkWall(1,zero(),fast,3.04);
if !s.damageAllowed {throw "open air must permit police damage";}
s.panel=true;s.checkWall(1,zero(),fast,3.06);
if s.damageAllowed {throw "wall prediction";}
s.clearWall();
"impact ok"
