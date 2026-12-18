let q=s;q.cfg=playSettings();q.pos=vec3(0.0,0.0,5.0);q.dir=vec3(0.0,1.0,0.0);
q.hook=vec3(1.0,2.0,6.0);
for i in 0..20 {
 let age=i.to_float()*0.02;
 if i==8 {q.hook=vec3(-1.0,-2.0,4.0);}
 let w=q.sampleGrip(1,q.pos,age,false);
 let before=q.aimAxis;
 q.aimGrip(1,q.pos,w,age,false);
 if !finite(q.aim) || q.aimAxis==() || abs(mag(q.aimAxis)-1.0)>0.00001 {throw "bad pose";}
 if before!=() && dot(before,q.aimAxis)<cos(0.18)-0.00001 {throw "turn";}
}
"PASS pose"
