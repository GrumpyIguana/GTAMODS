// Isolated rendering dispatch with a synthetic camera. No character simulation.
fn draw_hellfire(data) {data.len()==10}
s.initHellfire();
if !s.hellfireOn() {throw "texture binding";}
s.noImpact=true;s.project=true;
let pos=vec3(0.0,6.0,1.0);
s.flameBudget=310;
s.plasma(pos,zero(),0.50,1.0,1.94,false,0.0);
if s.flameBudget!=310 || s.lit!=true {throw "charging fallback";}
s.plasma(pos,vec3(0.0,45.0,0.0),0.18,0.0,0.08,true,0.45);
if s.flameBudget!=310 {throw "flight fallback";}
s.cfg.hellfire=false;
s.plasma(pos,zero(),0.50,1.0,1.94,false,0.0);
if s.flameBudget>=310 {throw "fallback missing";}
["hellfire",s.flameBudget]
