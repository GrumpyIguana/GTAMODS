let p=zero();let v=vec3(13.0,0.0,0.0);let view=vec3(0.0,1.0,0.0);let command=unit(v);
let A=#{p:vec3(16.0,27.0,22.0),n:vec3(-1.0,0.0,0.0),direct:false,source:p,visible:true,checked:1.0,ray:view,view:view};
let B=A;B.p.x= -16.0;B.n.x=1.0;
let C=A;C.p=vec3(0.0,28.0,20.0);C.n=scale(view,-1.0);C.visible=false;C.direct=true;
if rankHits(p,v,view,command,[B,A,C],1.03)!=A {throw "velocity and intent";}
if rankHits(p,scale(v,-1.0),view,scale(command,-1.0),[B,A,C],1.03)!=B {throw "left";}
if rankHits(p,v,view,command,[C],1.05)!=() || rankHits(p,v,view,command,[],1.0)!=() {throw "occlusion";}
C.visible=true;if rankHits(p,v,view,command,[A,C],1.03)!=C {throw "aim";}
if rankHits(p,v,view,command,[C],1.3)!=() || rankHits(p,v,scale(view,-1.0),command,[C],1.1)!=() {throw "stale";}
if searchFan(view,view,false).len()!=1 || searchFan(view,view,true).len()!=7 {throw "rays";}
if scoreHit(p,v,view,command,A.p,scale(A.n,-1.0),false)>=0.0 {throw "back face";}
if scoreHit(p,v,view,command,vec3(0.0,25.0,22.0),vec3(0.0,0.0,-1.0),false)<0.0 {throw "bridge";}
["targeting","pass"]
