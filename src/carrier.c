// Build-specific task ABI per ViceHook (MIT, see NOTICE.md). Called on the
// elected game script thread only. No borrowed task pointers persist over GC.
#include <windows.h>
#include <intrin.h>
#include <stdint.h>
#include <string.h>
typedef unsigned char byte_t;
typedef struct { uint64_t h[4]; byte_t *collector; } FlightTask;
#define PTR(p,n) (*(byte_t **)((p)+(n)))
#define U32(p,n) (*(uint32_t *)((p)+(n)))
#define U64(p,n) (*(uint64_t *)((p)+(n)))
#define PIN 0x381a110
#define DROP 0x205d410
#define OBJTYPE 0x5a67ca801eb43ec7ULL
static byte_t *game_tls(byte_t *base, size_t size) {
    static const byte_t pin[] = {0x41,0x57,0x41,0x56,0x41,0x54,0x56,0x57,0x53,0x48,0x83,0xec,0x38,0x48,0x89,0xd7,0x8b,0x05};
    static const byte_t drop[] = {0x41,0x57,0x41,0x56,0x41,0x54,0x56,0x57,0x53,0x48,0x83,0xec,0x28,0x83,0x39,0x00,0x48,0x89,0xce};
    if (!base || size<PIN+32 || U32(base,U32(base,60)+8)!=1794606036u ||
        memcmp(base+PIN,pin,sizeof pin) || memcmp(base+DROP,drop,sizeof drop)) return NULL;
    // Derive the loader's TLS index from the verified pin helper's RIP-relative load.
    int64_t offset=PIN+22+(int64_t)*(int32_t *)(base+PIN+18);
    if (offset<0 || (size_t)offset>size-4) return NULL;
    uint32_t slot=U32(base,offset);
    if (slot>4095) return NULL;
    return ((byte_t **)__readgsqword(0x58))[slot];
}
uint32_t flight_token(byte_t *base,size_t size,FlightTask *out) {
    __try {
        byte_t *tls=game_tls(base,size);
        if (!tls || !PTR(tls,0x1470)) return 0;
        byte_t *ctx=PTR(tls,0x1478);
        if (!ctx) return 0;
        byte_t *vt=PTR(ctx,0);
        if(vt<base || vt>base+size-40) return 0;
        byte_t *get=PTR(vt,32);
        if(get<base || get>=base+size) return 0;
        byte_t *prog=((byte_t *(*)(void *))get)(ctx);
        if(!prog) return 0;
        uint32_t count=U32(prog,0x144);
        byte_t *rows=PTR(prog,0x148);
        if(!rows || count>256) return 0;
        for(uint32_t i=0;i<count;i++){
            byte_t *row=rows+i*24;
            uint32_t lo=U32(row,16),hi=U32(row,20);
            if(!PTR(row,0) || hi<=lo || hi-lo>200000) continue;
            byte_t *table=PTR(PTR(row,0),0x30);
            if (!table) continue;
            for(uint32_t j=0;j<hi-lo;j++){
                if(U64(table,j*136+16)==OBJTYPE){
                    out->collector=PTR(tls,0x1470);
                    return lo+j;
                }
            }
        }
    } __except(EXCEPTION_EXECUTE_HANDLER){return 0;}
    return 0;
}
int flight_pin(byte_t *base,FlightTask *out,void *task){
    __try {
        if((uintptr_t)task<65536 || !out->collector) return 0;
        ((void(*)(void*,void*))(base+PIN))(out->h,task);
        return (uint32_t)out->h[0]!=0;
    } __except(EXCEPTION_EXECUTE_HANDLER){return 0;}
}
// 0 pending, 1 returned owned entity, -1 completed with error, -2 fault.
int flight_poll(byte_t *base,size_t size,FlightTask *task,uint64_t *entity){
    __try {
        byte_t *tls=game_tls(base,size);
        byte_t *gc=task->collector;
        if(!tls || !gc || PTR(tls,0x1470)!=gc) return 0;
        size_t stride=U32(gc,0x161c);
        if(stride<8 || stride>256) return -2;
        uint32_t slot=((uint32_t)task->h[0]>>4)&0xffffff;
        byte_t *at=(byte_t *)(U64(PTR(gc,0x1610),stride*slot)&0x00ffffffffffffffULL);
        if(!at || at[0x12]!=5) return 0;
        int ok=U64(at,0x20)==0 && U64(at,0x28)!=0;
        if(ok) memcpy(entity,at+0x28,16);
        ((void(*)(void*))(base+DROP))(task->h);
        return ok ? 1 : -1;
    } __except(EXCEPTION_EXECUTE_HANDLER){return -2;}
}
