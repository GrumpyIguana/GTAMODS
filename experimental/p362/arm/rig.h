// P35: ten channels in the order supplied by Highline's draw_glove.
#pragma once
#include <DirectXMath.h>
#include <array>
#include <algorithm>
#include <cmath>
using namespace DirectX;
using V=XMFLOAT3;
using Q=XMFLOAT4;
using M=XMMATRIX;
inline XMVECTOR vec(V p){return XMLoadFloat3(&p);}
inline V xyz(FXMVECTOR p){V x;XMStoreFloat3(&x,p);return x;}
inline float sat(float t){return std::clamp(t,0.f,1.f);}
inline float ease(float t){t=sat(t);return t*t*(3-2*t);}
inline V lerp(V x,V y,float t){return xyz(XMVectorLerp(vec(x),vec(y),t));}
struct Pose {
 float x,y,side,curl,spread,effort,fire,tilt,scale,cast;
 // Preview-only channels: cable, ball, roll toward palm, pitch.
 float silk=0,ball=0,palm=0,pitch=0;
};
constexpr int bones=22;
struct GpuFrame {
 XMFLOAT4X4 skin[bones],view;
 Q centers[15];
 Q screen,anchor,env,key,fill,source,lightDir,fx,options;
};
static_assert(sizeof(GpuFrame)%16==0);
struct Joint {V head,tip;int parent;};
struct Skeleton {
 Joint joint[bones]{};
 static M aim(XMVECTOR src,XMVECTOR dst) {
  src=XMVector3Normalize(src);dst=XMVector3Normalize(dst);
  float d=std::clamp(XMVectorGetX(XMVector3Dot(src,dst)),-1.f,1.f);
  if(d>.999999f)return XMMatrixIdentity();
  auto axis=XMVector3Cross(src,dst);
  if(d<-.99999f)axis=XMVector3Orthogonal(src);
  return XMMatrixRotationQuaternion(XMQuaternionRotationAxis(axis,acosf(d)));
 }
 // Swing each phalanx in its rest frame and propagate the parent twist.
 void solve(Pose p,GpuFrame& g) const {
  M m[bones];const float grip=sat(p.curl),power=sat(p.effort);
  const float yaw=p.tilt+power*.065f-p.cast*.06f;
  const M wrist=XMMatrixRotationX(-.09f-grip*.115f-power*.10f+p.cast*.13f+p.pitch)
              *XMMatrixRotationZ(-.038f*p.cast+.035f*power);
  for(int i=0;i<bones;i++){
   auto j=joint[i];const auto a=vec(j.head),b=vec(j.tip);
   M parent=j.parent<0?XMMatrixIdentity():m[j.parent];
   auto h=XMVector3TransformCoord(a,parent);
   M rot=parent;rot.r[3]=XMVectorSet(0,0,0,1);
   if(i==2)rot=wrist;
   if(i>=3 && i<=6) rot=XMMatrixRotationY((i-4.3f)*.096f*grip)*wrist;
   if(i>=7){
    int finger=(i-7)/3,segment=(i-7)%3;
    float u=sat(grip+grip*(1-grip)*(.11f*(finger-2)));
    // Slight offset between fingers, but all reach their authored end stops.
    float cast=p.cast*(finger==2||finger==3?.96f:.015f);
    float f=sat(u+(1-u)*cast);
    XMVECTOR dir{};
    if(finger==0){
     // Opposition crosses the index at the front of the closed grip.
     static const V open[]={{-.64f,.55f,-.47f},{-.57f,.72f,-.37f},{-.32f,.90f,-.26f}};
     static const V shut[]={{-.55f,.58f,-.69f},{.24f,.43f,-.90f},{.89f,.43f,-.21f}};
     V v=lerp(open[segment],shut[segment],f);
     v.x-=.19f*p.spread+.31f*f*(1-f);v.z-=.09f*p.fire;
     dir=vec(v);
    }else{
     constexpr float flex[4][3]={{1.13f,2.73f,3.78f},{1.24f,2.84f,3.96f},{1.31f,2.96f,4.04f},{1.23f,2.88f,3.90f}};
     constexpr float rest[4][3]={{.06f,.12f,.18f},{.09f,.17f,.28f},{.14f,.27f,.39f},{.24f,.39f,.53f}};
     constexpr float splay[]={-.25f,-.055f,.125f,.34f};
     int k=finger-1;
     float t=rest[k][segment]*(1-p.cast*.84f)+p.fire*(.10f+.09f*segment);
     float angle=t+(flex[k][segment]+power*.038f-t)*f;
     float spread=splay[k]*(.27f+1.04f*p.spread+.38f*p.cast)*(1-f)+(.045f*(2-finger))*f;
     dir=XMVectorSet(sinf(spread)*cosf(angle),cosf(spread)*cosf(angle),-sinf(angle),0);
    }
    auto goal=XMVector3TransformNormal(dir,wrist);
    rot=rot*aim(XMVector3TransformNormal(b-a,rot),goal);
   }
   m[i]=XMMatrixTranslationFromVector(-a)*rot*XMMatrixTranslationFromVector(h);
   XMStoreFloat4x4(&g.skin[i],m[i]);
   if(i>=7){
    auto middle=xyz(XMVector3TransformCoord(XMVectorLerp(a,b,.5f),m[i]));
    g.centers[i-7]={middle.x,middle.y,middle.z,(i<10?12.f:i>=19?8.8f:10.3f)};
   }
  }
  // The virtual camera is centered on the emitter, independent of the ped.
  M world=XMMatrixTranslation(0,12,-26)*XMMatrixRotationY(-.10f-grip*.24f-2.84f*p.palm)
     *XMMatrixRotationX(-.31f-.09f*p.cast+.12f*grip)
     *XMMatrixRotationZ(yaw)*XMMatrixScaling(p.side,1,1);
  XMStoreFloat4x4(&g.view,world);
  g.anchor={p.x,p.y,594.f/p.scale,p.side};
  g.fx={p.silk,p.ball,p.effort,p.fire};
  auto fire=xyz(XMVector3TransformCoord(XMVectorSet(0,102,-62,1),world));
  g.source={fire.x,fire.y,fire.z,1};
 }
};

