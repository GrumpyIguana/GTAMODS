#include <bit>
#define NOMINMAX
#define WIN32_LEAN_AND_MEAN
#include <windows.h>
#include <d3d11.h>
#include <d3dcompiler.h>
#include <dxgi1_3.h>
#include <dcomp.h>
#include <shellapi.h>
#include <wincodec.h>
#include <wrl/client.h>
#include <fstream>
#include <filesystem>
#include <cstdio>
#include <memory>
#include <chrono>
#include <vector>
#include <stdexcept>
#include <string>
#include <thread>
#include "rig.h"
#define CGLTF_IMPLEMENTATION
#include "cgltf.h"
using Microsoft::WRL::ComPtr;
namespace fs=std::filesystem;
using std::vector;
using std::string;
using std::wstring;
using Clock=std::chrono::steady_clock;
using Stamp=Clock::time_point;
double ms(Stamp a){return std::chrono::duration<double,std::milli>(Clock::now()-a).count();}
void require(bool ok,const char* msg){if(!ok)throw std::runtime_error(msg);}
void check(HRESULT hr,const char* what){if(FAILED(hr)){char s[240];sprintf_s(s,"%s (HRESULT %08x)",what,unsigned(hr));throw std::runtime_error(s);}}
#define DX(expr) check((expr),#expr)
struct Surface{UINT w=0,h=0;vector<unsigned char> data;};
struct Images{
 ComPtr<IWICImagingFactory> wic;
 Images(){DX(CoCreateInstance(CLSID_WICImagingFactory,nullptr,CLSCTX_INPROC_SERVER,IID_PPV_ARGS(&wic)));}
 Surface decode(const wchar_t* file,BYTE* bytes=nullptr,UINT size=0){
  ComPtr<IWICBitmapDecoder> dec;ComPtr<IWICStream> stream;
  if(file){DX(wic->CreateDecoderFromFilename(file,nullptr,GENERIC_READ,WICDecodeMetadataCacheOnLoad,&dec));}
  else{DX(wic->CreateStream(&stream));DX(stream->InitializeFromMemory(bytes,size));DX(wic->CreateDecoderFromStream(stream.Get(),nullptr,WICDecodeMetadataCacheOnLoad,&dec));}
  ComPtr<IWICBitmapFrameDecode> frame;DX(dec->GetFrame(0,&frame));
  ComPtr<IWICFormatConverter> cv;DX(wic->CreateFormatConverter(&cv));
  DX(cv->Initialize(frame.Get(),GUID_WICPixelFormat32bppRGBA,WICBitmapDitherTypeNone,nullptr,0,WICBitmapPaletteTypeCustom));
  Surface s;DX(cv->GetSize(&s.w,&s.h));require(s.w&&s.h&&s.w<=8192&&s.h<=8192,"Image too large");
  s.data.resize(s.w*s.h*4);DX(cv->CopyPixels(nullptr,s.w*4,(UINT)s.data.size(),s.data.data()));return s;
 }
 void png(wstring path,UINT width,UINT height,BYTE* data,UINT pitch){
  ComPtr<IWICStream> stream;DX(wic->CreateStream(&stream));DX(stream->InitializeFromFilename(path.c_str(),GENERIC_WRITE));
  ComPtr<IWICBitmapEncoder> encoder;DX(wic->CreateEncoder(GUID_ContainerFormatPng,nullptr,&encoder));
  DX(encoder->Initialize(stream.Get(),WICBitmapEncoderNoCache));ComPtr<IWICBitmapFrameEncode> frame;
  DX(encoder->CreateNewFrame(&frame,nullptr));DX(frame->Initialize(nullptr));DX(frame->SetSize(width,height));
  auto fmt=GUID_WICPixelFormat32bppBGRA;DX(frame->SetPixelFormat(&fmt));DX(frame->WritePixels(height,pitch,pitch*height,data));
  DX(frame->Commit());DX(encoder->Commit());
 }
};
struct Vertex{V p,n;Q tangent;XMFLOAT2 uv;unsigned joints[4];Q wt;float part;};
struct Assets {const BYTE* mesh;size_t bytes;const BYTE* tile;const BYTE* shader;size_t len;};
static thread_local Assets asset{};
struct Mesh{
 vector<Vertex> vertices;vector<unsigned> indices;Skeleton skel;Surface atlas;
 void load(Images& image){
  cgltf_options opt{};cgltf_data* d=nullptr;
  require(cgltf_parse(&opt,asset.mesh,asset.bytes,&d)==cgltf_result_success,"Missing arm.glb");
  std::unique_ptr<cgltf_data,decltype(&cgltf_free)> guard(d,cgltf_free);
  require(d->buffers_count==1&&!d->buffers[0].uri&&cgltf_load_buffers(&opt,d,"arm.glb")==cgltf_result_success&&cgltf_validate(d)==cgltf_result_success,"Invalid embedded GLB");
  require(d->meshes_count==1&&d->skins_count==1&&d->skins[0].joints_count==bones&&d->images_count==1&&d->images[0].buffer_view,"Unexpected arm schema");
  auto& prim=d->meshes[0].primitives[0];
  auto attr=[&](cgltf_attribute_type type){auto a=cgltf_find_accessor(&prim,type,0);require(a!=nullptr,"Missing attribute");return a;};
  auto pos=attr(cgltf_attribute_type_position),nor=attr(cgltf_attribute_type_normal),tan=attr(cgltf_attribute_type_tangent),uv=attr(cgltf_attribute_type_texcoord),j=attr(cgltf_attribute_type_joints),wt=attr(cgltf_attribute_type_weights);
  for(size_t i=0;i<pos->count;i++){
   Vertex v{};cgltf_accessor_read_float(pos,i,&v.p.x,3);v.p=xyz(vec(v.p)*1000.f);v.p.x*=1.f+.09f*ease((25-v.p.y)/65.f);
   cgltf_accessor_read_float(nor,i,&v.n.x,3);cgltf_accessor_read_float(tan,i,&v.tangent.x,4);
   cgltf_accessor_read_float(uv,i,&v.uv.x,2);cgltf_accessor_read_uint(j,i,v.joints,4);
   cgltf_accessor_read_float(wt,i,&v.wt.x,4);
   for(auto k:v.joints)require(k<bones,"Joint out of bounds");
   require(fabs(v.wt.x+v.wt.y+v.wt.z+v.wt.w-1)<.001,"Bad weights");
   vertices.push_back(v);
  }
  require(prim.indices!=nullptr,"Missing index data");
  for(size_t i=0;i<prim.indices->count;i+=3){
   unsigned a=(unsigned)cgltf_accessor_read_index(prim.indices,i),b=(unsigned)cgltf_accessor_read_index(prim.indices,i+1),c=(unsigned)cgltf_accessor_read_index(prim.indices,i+2);
   if(std::max({vertices[a].p.y,vertices[b].p.y,vertices[c].p.y})> -212.f)indices.insert(indices.end(),{a,b,c});
  }
  for(int i=0;i<bones;i++){
   auto n=d->skins[0].joints[i];float tr[16];cgltf_node_transform_world(n,tr);
   auto& b=skel.joint[i];b.head={1000*tr[12],1000*tr[13],1000*tr[14]};b.parent=-1;
   for(int k=0;k<i;k++)if(d->skins[0].joints[k]==n->parent)b.parent=k;
   const char* tip=n->extras.data?strchr(n->extras.data,'['):nullptr;
   require((i==0||b.parent>=0)&&tip&&sscanf_s(tip,"[%f,%f,%f",&b.tip.x,&b.tip.y,&b.tip.z)==3,"Bad GLB joint");
   b.tip=xyz(vec(b.tip)*1000.f);
  }
  auto& view=*d->images[0].buffer_view;
  atlas=image.decode(nullptr,const_cast<BYTE*>(cgltf_buffer_view_data(&view)),(UINT)view.size);
  gear();
 }
 // Only the fabric and emitter are accessory geometry. Arm and skin weights are from the GLB.
 void gear(){
  auto band=[&](float part,std::initializer_list<V> rings){
   int row=0;
   for(V r:rings){
    for(int u=0;u<=64;u++){
     float a=u*XM_2PI/64,c=cosf(a),s=sinf(a);
     float fold=part==1?1.f+.022f*sinf(7*a+.068f*r.y)+.03f*cosf(11*a-.018f*r.y):1;
     float cx=r.y*.084f;
     Vertex v{{cx+c*r.x*fold,r.y,s*r.z*fold+r.y*.044f},{c,0,s},{-s,0,c,1},{u*.022f,-r.y*.006f},{1,0,0,0},{1,0,0,0},part};
     if(part==1){v.joints[0]=0;v.joints[1]=1;v.wt.x=ease((-r.y-145)/95);v.wt.y=1-v.wt.x;}
     unsigned k=(unsigned)vertices.size();vertices.push_back(v);
     if(row&&u)indices.insert(indices.end(),{k-66,k-65,k,k-66,k,k-1});
    }row++;
   }
  };
  band(1,{{36,-166,31},{52,-171,47},{54,-177,49},{54,-188,49},{51,-191,47},{56,-195,51},{57,-215,53},{54,-218,49},{59,-228,56},{57,-246,54},{62,-260,58},{63,-312,58},{60,-340,62},{71,-385,65},{68,-445,63},{84,-600,80},{97,-800,96}});
  band(2,{{27,0,19},{30,-2,23},{33,-5,23.7f},{33,-22,24},{32,-25,23},{28,-26,20}});
  for(int k=0;k<3;k++){
   for(unsigned i=0;i<=48;i++){
    float a=XM_2PI*i/48;float r=k==0?10.f:k==1?7.f:4.f;
    unsigned idx=(unsigned)vertices.size();
    Vertex v{{r*cosf(a),-12+r*sinf(a),k==0?22.f:k==1?26.f:26.4f},{cosf(a)*.3f,sinf(a)*.3f,1},{1,0,0,1},{0,0},{1},{1,0,0,0},3.f};
    vertices.push_back(v);
    if(i&&k)indices.insert(indices.end(),{idx-50,idx-49,idx,idx-50,idx,idx-1});
    if(k==2&&i>1)indices.insert(indices.end(),{idx-i,idx-1,idx});
   }
  }
 }
};
struct Renderer{
 Images image;
 ComPtr<ID3D11Device> dev;ComPtr<ID3D11DeviceContext> ctx;
 ComPtr<IDXGIFactory2> factory;ComPtr<IDXGISwapChain1> chain;
 ComPtr<IDCompositionDevice> comp;ComPtr<IDCompositionTarget> target;ComPtr<IDCompositionVisual> visual;
 ComPtr<ID3D11Buffer> vb,ib,cb;ComPtr<ID3D11InputLayout> layout;
 ComPtr<ID3D11VertexShader> mesh,quad;
 ComPtr<ID3D11PixelShader> skin,bg,cues;ComPtr<ID3D11ShaderResourceView> tex[4];
 ComPtr<ID3D11SamplerState> wrap,clamp;ComPtr<ID3D11RasterizerState> rs;
 ComPtr<ID3D11BlendState> alpha;ComPtr<ID3D11DepthStencilState> noDepth;
 ComPtr<ID3D11Texture2D> msaa,resolved,readback;
 ComPtr<ID3D11RenderTargetView> rtv;ComPtr<ID3D11DepthStencilView> depth;
 static constexpr auto format=DXGI_FORMAT_B8G8R8A8_UNORM;
 Skeleton skel;UINT count{},w{},h{},aa=1;float imageAR=0;wstring device;
 void init(HWND window){
  D3D_FEATURE_LEVEL level;D3D_FEATURE_LEVEL levels[]={D3D_FEATURE_LEVEL_11_1,D3D_FEATURE_LEVEL_11_0};
  DX(D3D11CreateDevice(nullptr,D3D_DRIVER_TYPE_HARDWARE,nullptr,D3D11_CREATE_DEVICE_BGRA_SUPPORT,levels,2,D3D11_SDK_VERSION,&dev,&level,&ctx));
  ComPtr<IDXGIDevice1> dx;DX(dev.As(&dx));DX(dx->SetMaximumFrameLatency(1));
  ComPtr<IDXGIAdapter> adapter;DX(dx->GetAdapter(&adapter));DXGI_ADAPTER_DESC info{};DX(adapter->GetDesc(&info));device=info.Description;
  DX(adapter->GetParent(IID_PPV_ARGS(&factory)));
  if(window){
   DXGI_SWAP_CHAIN_DESC1 sd{};sd.Format=format;sd.Width=1280;sd.Height=720;sd.SampleDesc.Count=1;
   sd.BufferUsage=DXGI_USAGE_RENDER_TARGET_OUTPUT;sd.BufferCount=2;sd.SwapEffect=DXGI_SWAP_EFFECT_FLIP_SEQUENTIAL;
   sd.Scaling=DXGI_SCALING_STRETCH;sd.AlphaMode=DXGI_ALPHA_MODE_PREMULTIPLIED;
   DX(factory->CreateSwapChainForComposition(dev.Get(),&sd,nullptr,&chain));
   DX(DCompositionCreateDevice(dx.Get(),IID_PPV_ARGS(&comp)));
   DX(comp->CreateTargetForHwnd(window,TRUE,&target));DX(comp->CreateVisual(&visual));
   DX(visual->SetContent(chain.Get()));DX(target->SetRoot(visual.Get()));DX(comp->Commit());
  }
  UINT a=0,b=0;DX(dev->CheckMultisampleQualityLevels(format,4,&a));DX(dev->CheckMultisampleQualityLevels(DXGI_FORMAT_D24_UNORM_S8_UINT,4,&b));
  if(a&&b)aa=4;
  Mesh arm;arm.load(image);skel=arm.skel;count=(UINT)arm.indices.size();
  auto buffer=[&](UINT flags,const void* p,UINT size,ID3D11Buffer** out){
   D3D11_BUFFER_DESC bd{};bd.ByteWidth=size;bd.Usage=p?D3D11_USAGE_IMMUTABLE:D3D11_USAGE_DEFAULT;bd.BindFlags=flags;
   D3D11_SUBRESOURCE_DATA data{p,0,0};DX(dev->CreateBuffer(&bd,p?&data:nullptr,out));};
  buffer(D3D11_BIND_VERTEX_BUFFER,arm.vertices.data(),(UINT)(sizeof(Vertex)*arm.vertices.size()),&vb);
  buffer(D3D11_BIND_INDEX_BUFFER,arm.indices.data(),4*count,&ib);
  buffer(D3D11_BIND_CONSTANT_BUFFER,nullptr,sizeof(GpuFrame),&cb);
  upload(0,arm.atlas);
  auto bytes=asset.tile;
  for(int layer=0;layer<2;layer++){
   Surface s{256,256,vector<unsigned char>(256*256*4)};
   for(int j=0;j<65536;j++)for(int c=0;c<4;c++)s.data[4*j+c]=bytes[8*j+(layer?3+c:c==3?7:c)];
   upload(layer+1,s);
  }
  auto compile=[](const char* name,const char* type){
   ComPtr<ID3DBlob> code,error;auto hr=D3DCompile(asset.shader,asset.len,"hands.hlsl",nullptr,nullptr,name,type,D3DCOMPILE_OPTIMIZATION_LEVEL3,0,&code,&error);
   if(FAILED(hr))throw std::runtime_error(error?(char*)error->GetBufferPointer():"Missing hands.hlsl");
   return code;
  };
  auto vs=compile("mesh","vs_5_0");DX(dev->CreateVertexShader(vs->GetBufferPointer(),vs->GetBufferSize(),nullptr,&mesh));
  D3D11_INPUT_ELEMENT_DESC attrs[]={
   {"POSITION",0,DXGI_FORMAT_R32G32B32_FLOAT,0,0},{"NORMAL",0,DXGI_FORMAT_R32G32B32_FLOAT,0,12},
   {"TANGENT",0,DXGI_FORMAT_R32G32B32A32_FLOAT,0,24},{"TEXCOORD",0,DXGI_FORMAT_R32G32_FLOAT,0,40},
   {"BLENDINDICES",0,DXGI_FORMAT_R32G32B32A32_UINT,0,48},{"BLENDWEIGHT",0,DXGI_FORMAT_R32G32B32A32_FLOAT,0,64},
   {"TEXCOORD",1,DXGI_FORMAT_R32_FLOAT,0,80}};
  DX(dev->CreateInputLayout(attrs,7,vs->GetBufferPointer(),vs->GetBufferSize(),&layout));
  vs=compile("quad","vs_5_0");DX(dev->CreateVertexShader(vs->GetBufferPointer(),vs->GetBufferSize(),nullptr,&quad));
  auto ps=[&](const char* name,ID3D11PixelShader** shader){auto code=compile(name,"ps_5_0");DX(dev->CreatePixelShader(code->GetBufferPointer(),code->GetBufferSize(),nullptr,shader));};
  ps("shade",&skin);ps("background",&bg);ps("cues",&cues);
  D3D11_SAMPLER_DESC sd{};sd.Filter=D3D11_FILTER_ANISOTROPIC;sd.MaxAnisotropy=8;sd.MaxLOD=D3D11_FLOAT32_MAX;sd.ComparisonFunc=D3D11_COMPARISON_NEVER;
  sd.AddressU=sd.AddressV=sd.AddressW=D3D11_TEXTURE_ADDRESS_WRAP;DX(dev->CreateSamplerState(&sd,&wrap));
  sd.AddressU=sd.AddressV=sd.AddressW=D3D11_TEXTURE_ADDRESS_CLAMP;DX(dev->CreateSamplerState(&sd,&clamp));
  D3D11_RASTERIZER_DESC rd{};rd.FillMode=D3D11_FILL_SOLID;rd.CullMode=D3D11_CULL_NONE;rd.DepthClipEnable=TRUE;rd.MultisampleEnable=TRUE;
  DX(dev->CreateRasterizerState(&rd,&rs));
  D3D11_BLEND_DESC blend{};blend.RenderTarget[0]={TRUE,D3D11_BLEND_ONE,D3D11_BLEND_INV_SRC_ALPHA,D3D11_BLEND_OP_ADD,D3D11_BLEND_ONE,D3D11_BLEND_INV_SRC_ALPHA,D3D11_BLEND_OP_ADD,D3D11_COLOR_WRITE_ENABLE_ALL};
  DX(dev->CreateBlendState(&blend,&alpha));
  D3D11_DEPTH_STENCIL_DESC dd{};dd.DepthFunc=D3D11_COMPARISON_ALWAYS;DX(dev->CreateDepthStencilState(&dd,&noDepth));
 }
 void upload(int slot,Surface const& s){
  D3D11_TEXTURE2D_DESC d{};d.Width=s.w;d.Height=s.h;d.ArraySize=1;d.SampleDesc.Count=1;d.Format=DXGI_FORMAT_R8G8B8A8_UNORM;
  d.BindFlags=D3D11_BIND_SHADER_RESOURCE|D3D11_BIND_RENDER_TARGET;d.MiscFlags=D3D11_RESOURCE_MISC_GENERATE_MIPS;
  ComPtr<ID3D11Texture2D> t;DX(dev->CreateTexture2D(&d,nullptr,&t));
  ctx->UpdateSubresource(t.Get(),0,nullptr,s.data.data(),4*s.w,0);
  ComPtr<ID3D11ShaderResourceView> srv;DX(dev->CreateShaderResourceView(t.Get(),nullptr,&srv));ctx->GenerateMips(srv.Get());tex[slot]=srv;
  if(slot==3)imageAR=(float)s.w/s.h;
 }
 void resize(UINT width,UINT height){
  if(width==w&&height==h)return;
  ctx->ClearState();msaa.Reset();rtv.Reset();resolved.Reset();depth.Reset();readback.Reset();
  w=width;h=height;
  D3D11_TEXTURE2D_DESC d{};d.Width=w;d.Height=h;d.ArraySize=d.MipLevels=1;d.SampleDesc.Count=1;d.Format=format;d.BindFlags=D3D11_BIND_RENDER_TARGET;
  if(chain){DX(chain->ResizeBuffers(0,w,h,format,0));DX(chain->GetBuffer(0,IID_PPV_ARGS(&resolved)));}
  else DX(dev->CreateTexture2D(&d,nullptr,&resolved));
  d.SampleDesc.Count=aa;
  DX(dev->CreateTexture2D(&d,nullptr,&msaa));DX(dev->CreateRenderTargetView(msaa.Get(),nullptr,&rtv));
  d.Format=DXGI_FORMAT_D24_UNORM_S8_UINT;d.BindFlags=D3D11_BIND_DEPTH_STENCIL;
  ComPtr<ID3D11Texture2D> z;DX(dev->CreateTexture2D(&d,nullptr,&z));DX(dev->CreateDepthStencilView(z.Get(),nullptr,&depth));
 }
 void draw(Pose p,GpuFrame g,bool transparent=false,const Pose* second=nullptr){
  g.screen.x=(float)w;g.screen.y=(float)h;g.options.x=tex[3]?1.f:0.f;g.options.y=imageAR>0?float(w)/h/imageAR:1;
  skel.solve(p,g);
  D3D11_VIEWPORT vp{0,0,(float)w,(float)h,0,1};
  auto c=ctx.Get();c->RSSetViewports(1,&vp);c->RSSetState(rs.Get());
  c->OMSetRenderTargets(1,rtv.GetAddressOf(),depth.Get());
  float clear[4]={};c->ClearRenderTargetView(rtv.Get(),clear);c->ClearDepthStencilView(depth.Get(),D3D11_CLEAR_DEPTH,1,0);
  c->OMSetBlendState(nullptr,nullptr,~0u);c->IASetPrimitiveTopology(D3D11_PRIMITIVE_TOPOLOGY_TRIANGLELIST);
  c->VSSetConstantBuffers(0,1,cb.GetAddressOf());c->PSSetConstantBuffers(0,1,cb.GetAddressOf());
  ID3D11ShaderResourceView* views[]={tex[0].Get(),tex[1].Get(),tex[2].Get(),tex[3].Get()};
  ID3D11SamplerState* smp[]={wrap.Get(),clamp.Get()};c->PSSetShaderResources(0,4,views);c->PSSetSamplers(0,2,smp);
  c->UpdateSubresource(cb.Get(),0,nullptr,&g,0,0);
  auto fullscreen=[&](ID3D11PixelShader* ps){
   c->OMSetDepthStencilState(noDepth.Get(),0);c->IASetInputLayout(nullptr);c->VSSetShader(quad.Get(),nullptr,0);c->PSSetShader(ps,nullptr,0);c->Draw(3,0);};
  if(!transparent)fullscreen(bg.Get());
  UINT stride=sizeof(Vertex),offset=0;
  c->IASetVertexBuffers(0,1,vb.GetAddressOf(),&stride,&offset);c->IASetIndexBuffer(ib.Get(),DXGI_FORMAT_R32_UINT,0);
  c->IASetInputLayout(layout.Get());c->VSSetShader(mesh.Get(),nullptr,0);c->PSSetShader(skin.Get(),nullptr,0);c->OMSetDepthStencilState(nullptr,0);
  c->DrawIndexed(count,0,0);
  if(second){auto b=g;skel.solve(*second,b);c->UpdateSubresource(cb.Get(),0,nullptr,&b,0,0);c->DrawIndexed(count,0,0);c->UpdateSubresource(cb.Get(),0,nullptr,&g,0,0);}
  if(!transparent&&(p.silk>0||p.ball>0)){c->OMSetBlendState(alpha.Get(),nullptr,~0u);fullscreen(cues.Get());}
  c->OMSetRenderTargets(0,nullptr,nullptr);
  if(aa>1)c->ResolveSubresource(resolved.Get(),0,msaa.Get(),0,format);else c->CopyResource(resolved.Get(),msaa.Get());
 }
 };
struct Light{Q key,fill,dir,env;};
const Light preset[]={
 {{1.01f,.95f,.86f,0},{.23f,.29f,.39f,0},{-.85f,.65f,.36f,0},{1,0,0,0}},
 {{.08f,.095f,.13f,0},{.31f,.40f,.54f,0},{-.56f,.71f,.58f,0},{.48f,0,0,0}},
 {{.42f,.45f,.50f,0},{.53f,.59f,.66f,0},{.38f,.85f,.44f,0},{.76f,.52f,0,0}},
 {{1.38f,.57f,.23f,0},{.35f,.32f,.44f,0},{-.84f,.18f,.23f,0},{.55f,0,0,0}},
 {{.105f,.17f,.31f,0},{.085f,.115f,.205f,0},{.61f,.54f,.42f,0},{.045f,.16f,0,0}},
 {{.08f,.14f,.27f,0},{.094f,.12f,.20f,0},{.61f,.54f,.42f,0},{.08f,.18f,1,0}}
};
Light mixLight(Light a,Light b,float u){
 auto A=std::bit_cast<std::array<float,16>>(a),B=std::bit_cast<std::array<float,16>>(b);
 for(int i=0;i<16;i++)A[i]+=(B[i]-A[i])*u;
 return std::bit_cast<Light>(A);
}
GpuFrame frame(Light l,float fov,float t){
 GpuFrame g{};g.screen={0,0,1/tanf(fov*XM_PI/360),t};g.key=l.key;g.fill=l.fill;g.lightDir=l.dir;g.env=l.env;return g;
}
// One offscreen D3D11 surface on the overlay thread. Never change the game's device.
// Resolve and blend into the existing overlay so hands and silk use one presentation.
struct Apartment {
 HRESULT hr=CoInitializeEx(nullptr,COINIT_MULTITHREADED);
 ~Apartment(){if(SUCCEEDED(hr))CoUninitialize();}
};
struct LiveRig {
 Apartment com;
 Renderer renderer;
 LiveRig(){renderer.init(nullptr);renderer.aa=1;}
 void paint(const float* data,int count,int width,int height,float day,float rain,
            BYTE* dest,int stride,int left,int top,int w,int h) {
  auto& r=renderer;
  r.resize(width,height);
  auto light=mixLight(preset[4],preset[0],sat(day));
  light=mixLight(light,preset[2],sat(rain)*.35f);
  light.env.y=rain;
  Pose hands[2]{};
  static_assert(offsetof(Pose,silk)==10*sizeof(float));
  for(int i=0;i<count;i++){
   auto& p=hands[i];
   memcpy(&p,data+10*i,10*sizeof(float));
   p.scale=std::clamp(p.scale,.55f,1.35f);
   p.palm=.36f*p.fire;
   p.pitch=-.08f*p.effort;
  }
  auto g=frame(light,75.f,GetTickCount64()*.001f);
  r.draw(hands[0],g,true,count==2?&hands[1]:nullptr);
  if(!r.readback){
   D3D11_TEXTURE2D_DESC d{};r.resolved->GetDesc(&d);
   d.Usage=D3D11_USAGE_STAGING;d.BindFlags=0;d.CPUAccessFlags=D3D11_CPU_ACCESS_READ;
   DX(r.dev->CreateTexture2D(&d,nullptr,&r.readback));
  }
  D3D11_BOX region{UINT(left),UINT(top),0,UINT(left+w),UINT(top+h),1};
  r.ctx->CopySubresourceRegion(r.readback.Get(),0,0,0,0,r.resolved.Get(),0,&region);
  D3D11_MAPPED_SUBRESOURCE m{};
  DX(r.ctx->Map(r.readback.Get(),0,D3D11_MAP_READ,0,&m));
  for(int y=0;y<h;y++){
   auto src=(const BYTE*)m.pData+y*m.RowPitch;
   auto dst=dest+y*stride*4;
   for(int x=0;x<w;x++,src+=4,dst+=4){
    if(!src[3])continue;
    if(!dst[3]){memcpy(dst,src,4);continue;}
    int inv=255-dst[3];
    for(int k=0;k<4;k++)dst[k]=BYTE(std::min(255,int(dst[k])+(int(src[k])*inv+127)/255));
   }
  }
  r.ctx->Unmap(r.readback.Get(),0);
 }
};
extern "C" void hybridClose(LiveRig* rig) noexcept {delete rig;}
extern "C" int hybridPaint(LiveRig** slot,const float* data,int count,int width,int height,float day,float rain,
 BYTE* dest,int stride,int left,int top,int w,int h,const BYTE* model,size_t modelSize,
 const BYTE* tile,const BYTE* shader,size_t shaderSize) noexcept {
 LiveRig*& rig=*slot;
 try {
  if(!rig){
   asset={model,modelSize,tile,shader,shaderSize};
   rig=new LiveRig();
  }
  rig->paint(data,count,width,height,day,rain,dest,stride,left,top,w,h);
  return 1;
 } catch(...) {delete rig;rig=nullptr;return 0;}
}