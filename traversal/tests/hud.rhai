fn screen(p) {[0.5+p.x*0.021+0.003*p.y,0.5-0.025*p.z]}
fn draw_rect(x,y,w,h,c) {if w<=0.0 || h<=0.0 {throw "bad marker";}}
fn draw_text(t,x,y,o) {if t.len()==0 || y>0.9 {throw "bad label";}}
let c=swingSettings();
let q=bodyState(vec3(0.0,0.0,0.0),vec3(4.0,8.0,0.0),c);
q.bindLine(vec3(0.0,0.0,10.0));q.setMotor(true,c);
let s=#{cfg:c,options:[],project:true,error:0.0,forecastAt:-1.0};
let live=q;
s.showPhysics(q,q.p,zero(),zero(),false,true,0.1,[]);
if q.p!=live.p || q.v!=live.v || s.forecast.len()!=12 || q.count!=0 {throw "preview wrote body";}
let pair=s.forecast[11];if abs(pair[1].z+1.7658)>0.000001 {throw "forecast";}
q.unhook();s.showPhysics(q,q.p,zero(),zero(),false,false,0.2,[]);
["HUD",s.forecast.len()]
