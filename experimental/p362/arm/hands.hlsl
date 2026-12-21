// Linear-light forward pass. The composition target expects premultiplied BGRA.
cbuffer Frame : register(b0){
 row_major float4x4 skin[22];
 row_major float4x4 view;
 float4 centers[15];
 float4 screen,anchor,env,key,fill,source,lightDir,fx,options;
};
Texture2D albedo:register(t0);
Texture2D pores:register(t1);
Texture2D normalMap:register(t2);
Texture2D backdrop:register(t3);
SamplerState linearWrap:register(s0);
SamplerState linearClamp:register(s1);
struct Vertex{
 float3 p:POSITION;float3 n:NORMAL;float4 t:TANGENT;float2 uv:TEXCOORD0;
 uint4 joint:BLENDINDICES;float4 weight:BLENDWEIGHT;float part:TEXCOORD1;
};
struct Out{
 float4 pos:SV_Position;float3 n:NORMAL;float4 t:TANGENT;float2 uv:TEXCOORD0;
 float3 local:TEXCOORD1;float3 world:TEXCOORD2;float ao:TEXCOORD3;float part:TEXCOORD4;
};
float3 srgb(float3 x){return pow(max(0,x),1./2.2);}
float3 film(float3 x){return srgb(saturate((x*(2.51*x+.03))/(x*(2.43*x+.59)+.14)));}
Out mesh(Vertex i){
 Out o;
 float4x4 m=skin[i.joint.x]*i.weight.x+skin[i.joint.y]*i.weight.y+skin[i.joint.z]*i.weight.z+skin[i.joint.w]*i.weight.w;
 float3 w=mul(float4(i.p,1),m).xyz;
 float3 n=normalize(mul(i.n,(float3x3)m));
 // Nearby digit pads reduce skylight on the inward-facing side.
 float occlusion=0;
 [unroll]for(int j=0;j<15;++j){
  float3 d=centers[j].xyz-w;
  float inv=rsqrt(dot(d,d)+1);
  float alignment=saturate(dot(n,d)*inv);
  occlusion+=alignment*saturate(centers[j].w*inv-.16)*.42;
 }
 o.ao=1-min(.56,occlusion);
 float tighten=fx.z*smoothstep(0,80,-i.p.y)*(1-smoothstep(145,225,-i.p.y));
 w+=n*1.85*tighten*(i.part==0);
 float3 pos=mul(float4(w,1),view).xyz;
 float z=anchor.z-pos.z;
 float2 off=float2(anchor.x*2-1,1-2*anchor.y);
 o.pos=float4(off*z+pos.xy*float2(screen.y/screen.x,1)*screen.z,1.02*z-41,z);
 o.n=mul(n,(float3x3)view);
 o.t=float4(mul(mul(i.t.xyz,(float3x3)m),(float3x3)view),i.t.w*anchor.w);
 o.uv=i.uv;o.local=i.p;o.world=pos;o.part=i.part;
 return o;
}
float3 reflectance(float3 n,float3 l,float3 v,float3 F0,float rough){
 float3 h=normalize(l+v);
 float nv=saturate(dot(n,v)),nl=saturate(dot(n,l)),nh=saturate(dot(n,h));
 float a2=rough*rough*rough*rough;
 float den=nh*nh*(a2-1)+1;
 float D=a2/max(.0001,3.14159*den*den);
 float k=(rough+1)*(rough+1)/8;
 float visibility=.25/max(.002,(nv*(1-k)+k)*(nl*(1-k)+k));
 float3 F=F0+(1-F0)*pow(1-saturate(dot(v,h)),5);
 return D*visibility*F*nl;
}
float3 lamp(float3 n,float3 l,float3 v,float3 base,float soft,float rough,float3 f0){
 float d=dot(n,l);
 float3 wrap=saturate((d+soft*float3(.39,.23,.16))/(1+soft*float3(.39,.23,.16)));
 float3 sss=soft*float3(.15,.024,.009)*pow(saturate(dot(-l,v)),3)*saturate(1-d);
 return base*(wrap+sss)+reflectance(n,l,v,f0,rough);
}
float4 shade(Out i,bool front:SV_IsFrontFace):SV_Target{
 float3 N=normalize(i.n);float3 T=normalize(i.t.xyz-N*dot(i.t.xyz,N));float3 B=cross(N,T)*i.t.w;
 float3 v=normalize(float3(0,0,anchor.z)-i.world);
 float3 F0=.028;float rough=.62,soft=0,occ=i.ao;
 float3 base;
 if(i.part<.5){
  float4 alb=albedo.Sample(linearClamp,i.uv);
  float nail=smoothstep(.13,.85,alb.a);
  float2 uv=i.uv*float2(7.5,4.375);
  float4 fine=pores.Sample(linearWrap,uv);float4 nm=normalMap.Sample(linearWrap,uv);
  float2 slope=(nm.xy-.498)*4.25*(1-.86*nail);
  N=normalize(N+T*slope.x+B*slope.y);
  float3 variation=clamp(fine.rgb/float3(.78,.602,.48),.55,1.5);
  base=pow(alb.rgb*float3(.89,.82,.78),2.2)*lerp(1,variation,.65);
  float tip=smoothstep(124,194,i.local.y);
  float knuckles=exp(-pow(abs(i.local.y-105)/18,2))*smoothstep(-9,12,i.local.z);
  base*=lerp(1,float3(1.04,.84,.79),max(tip,knuckles)*.78);
  float edge=4*nail*(1-nail);
  base*=1.-.21*edge;
  base=lerp(base,float3(.68,.38,.302)*(.77+.27*alb.g),nail);
  // Fine extensor relief runs along the original metacarpals in bind space.
  float y=i.local.y;
  float u=saturate((y-12)/95);
  float dors=smoothstep(1,14,i.local.z)*smoothstep(4,27,y)*(1-smoothstep(91,116,y));
  float ridge=0;
  [unroll] for(int k=0;k<4;k++){
    float dx=i.local.x-lerp(-11.+k*8.5,-29.+k*24.,u);
    ridge+=dx*.17*exp(-.046*dx*dx);
  }
  N=normalize(N+mul(float3(1,0,0),(float3x3)view)*ridge*dors*(.35+.42*fx.z));
  float vein=i.local.x+.05*y+sin(.042*y)*3;
  float vessel=exp(-pow(abs(vein-12+4*sin(.062*y))*.33,2))+exp(-pow(abs(vein+9+sin(.081*y))*.40,2));
  base*=1.-float3(.10,.025,.034)*vessel*smoothstep(4,20,i.local.z)*(1-smoothstep(-50,33,y));
  base*=lerp(.84,1.,smoothstep(-7,23,i.local.z)*.55+.45);
  
  rough=lerp(clamp(nm.z*.83,.45,.85),.37,nail)-env.y*.085;
  F0=lerp(.027,.043,nail)+env.y*.009;soft=1-.48*nail;occ*=nm.w;
  // Cuff and band contact.
  occ*=1-.49*exp(-abs(i.local.y+12)*.098);
  occ*=1-.63*smoothstep(154,179,-i.local.y);
 }else{
  float weave=pores.Sample(linearWrap,i.uv).a;
  base=i.part<1.5?float3(.021,.026,.037):i.part<2.5?float3(.009,.012,.016):float3(.047,.054,.06);
  base*=.23+weave*1.55;
  if(i.part<1.5){
    float y=i.local.y;
    float a=atan2(i.local.z,i.local.x);
    float folds=.68+.17*cos(y*.148+1.5*sin(a*4))+.12*sin(a*17+y*.088);
    float seam=exp(-abs(y+191)*.45)+exp(-abs(y+217)*.38);
    base*=folds*(1-.65*seam);
    N=normalize(N+T*(.12*sin(a*17+y*.088))+B*(.19*cos(y*.148)));
  }
  if(i.part>1.5 && i.part<2.5){
    float hem=min(abs(i.local.y+4),abs(i.local.y+21));
    float stitch=(1-smoothstep(.34,.94,hem))*smoothstep(.10,.32,frac(i.uv.x*34));
    base+=float3(.042,.044,.045)*stitch;
  }
  if(i.part>2.5){
   float radius=length(i.local.xy-float2(0,-12));
   base*=.54+.48*smoothstep(5,7,radius);
   if(i.local.z>26.21)base*=.035;
  }
  rough=i.part>2.5?.46:.82;
  if(i.part>3.5)base*=.08;
 }
 float3 l=normalize(lightDir.xyz);
 float3 R=reflect(-v,N);
 float3 sky=fill.rgb*lerp(float3(.64,.53,.49),float3(1.,1.04,1.22),N.y*.5+.5);
 float3 radiance=sky;
 if(options.x>0){
  float2 uv=anchor.xy+float2(R.x*.29,-R.y*.29);
  radiance=lerp(radiance,pow(backdrop.SampleLevel(linearClamp,uv,6+rough*3).rgb,2.2),.48);
  sky=lerp(sky,pow(backdrop.SampleLevel(linearClamp,anchor.xy,9).rgb,2.2),.27);
 }
 float3 color=base*sky*occ+lamp(N,l,v,base,soft,rough,F0)*key.rgb*lerp(1,occ,.65);
 float3 fresnel=F0+(max(1-rough,F0)-F0)*pow(1-saturate(dot(N,v)),5);
 color+=radiance*fresnel*occ;
 float3 d=source.xyz-i.world;
 float heat=max(fx.w,env.z);
 color+=lamp(N,normalize(d),v,base,soft,rough,F0)*float3(5.8,1.36,.19)*heat/(1+dot(d,d)*.00011);
 color+=float3(.44,.073,.014)*base*heat*exp(-length(d)*.006);
 return float4(film(color*.74),1);
}
struct Quad{float4 pos:SV_Position;float2 uv:TEXCOORD0;};
Quad quad(uint id:SV_VertexID){
 Quad o;float2 uv=float2((id<<1)&2,id&2);o.pos=float4(uv*float2(2,-2)+float2(-1,1),0,1);o.uv=uv;return o;
}
float4 background(Quad i):SV_Target{
 if(options.z>.5){
   float2 q=i.uv-float2(.89,.02);
   float sun=exp(-5*dot(q,q))*.46;
   return float4(float3(.055,.09,.14)+float3(.13,.17,.28)*(1-i.uv.y)+sun*float3(1,.63,.38),1);
 }
 if(options.x>0){
  float2 scale=min(1,float2(options.y,1/options.y));
  return float4(backdrop.Sample(linearClamp,(i.uv-.5)*scale+.5).rgb,1);
 }
 float3 bg=lerp(float3(.035,.048,.073),float3(.22,.30,.42),saturate(1.2-i.uv.y*1.25));
 bg+=float3(.28,.155,.08)*pow(saturate(1-length((i.uv-float2(.84,.25))*1.22)),3);
 return float4(srgb(bg*(.22+env.x*.78)),1);
}
// Preview-only cues. The mod retains its own full web and Hellfire effects.
float4 cues(Quad i):SV_Target{
 float2 d=(i.uv-anchor.xy)*screen.xy;
 float2 b=(float2(options.z>.5?options.w:.505,.01)-anchor.xy)*screen.xy;
 float t=saturate(dot(d,b)/dot(b,b));float width=lerp(1.9,.58,t)*screen.y/1080;
 float dist=length(d-t*b);
 float a=fx.x*(1-smoothstep(width*.26,width+1,dist));
 float3 rgb=lerp(float3(.61,.70,.75),float3(1,1,1),.5+.5*sin(t*302))*a;
 if(fx.y>.001){
  float2 p=(d-float2(source.x,-source.y)*screen.z*.5*screen.y/(anchor.z-source.z))/(fx.y*screen.y*.063);
  float r=length(p);
  float wave=sin(8*p.x+4*sin(6*p.y-screen.w*4)+screen.w*3)*sin(9*p.y+2*cos(7*p.x+screen.w*4));
  wave+=.37*sin(21*p.x+11*p.y+screen.w*11+wave*3);
  
  float glow=saturate(exp(-2.45*r*r)*1.5+.15*exp(-r));
  float orb=1-smoothstep(.79,.99,r+.05*wave);
  float3 col=lerp(float3(1,.28,.025),float3(1,.97,.65),saturate(1.18-r+.47*wave));
  rgb+=col*orb+float3(.82,.21,.012)*glow;a+=orb+glow*.45;
 }
 return float4(saturate(rgb),saturate(a));
}
