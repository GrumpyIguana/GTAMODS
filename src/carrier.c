// Build-specific task ABI per ViceHook (MIT, see NOTICE.md). Called on the
// elected game script thread only. No borrowed task pointers persist over GC.
#include <windows.h>
#include <intrin.h>
#include <stdint.h>
#include <string.h>
typedef unsigned char byte_t;
typedef struct { uint64_t h[4]; byte_t *collector; uint32_t slot,reason; } FlightTask;
#define PTR(p,n) (*(byte_t **)((p)+(n)))
#define U32(p,n) (*(uint32_t *)((p)+(n)))
#define U64(p,n) (*(uint64_t *)((p)+(n)))
#define PIN 0x381a110
#define DROP 0x205d410
#define OBJTYPE 0x5a67ca801eb43ec7ULL
static int compatible(byte_t *base, size_t size) {
    static const byte_t pin[] = {0x41,0x57,0x41,0x56,0x41,0x54,0x56,0x57,0x53,0x48,0x83,0xec,0x38,0x48,0x89,0xd7,0x8b,0x05};
    static const byte_t drop[] = {0x41,0x57,0x41,0x56,0x41,0x54,0x56,0x57,0x53,0x48,0x83,0xec,0x28,0x83,0x39,0x00,0x48,0x89,0xce};
    if (!base || size<PIN+32 || U32(base,U32(base,60)+8)!=1794606036u) return 1;
    if (memcmp(base+PIN,pin,sizeof pin)) return 2;
    if (memcmp(base+DROP,drop,sizeof drop)) return 3;
    return 0;
}
// A compatibility layer can redirect game TLS. Resolve the active program
// on this thread, never assume the PE's original TLS index is the host slot.
static byte_t *block(uint32_t slot) {
    return ((byte_t **)__readgsqword(0x58))[slot];
}
static uint32_t lookup(byte_t *base,size_t size,FlightTask *out,uint32_t slot) {
    __try {
        byte_t *tls=block(slot);
        if(!tls) return 0;
        byte_t *ctx=PTR(tls,0x1478);
        if(!ctx) return 0;
        byte_t *vt=PTR(ctx,0);
        if((uintptr_t)(vt-base)>size-40) return 0;
        byte_t *get=PTR(vt,32);
        if((uintptr_t)(get-base)>=size) return 0;
        out->reason=5;
        byte_t *gc=PTR(tls,0x1470);
        if(!gc || !PTR(gc,0x1610) || U32(gc,0x161c)<8 || U32(gc,0x161c)>256) return 0;
        out->reason=6;
        byte_t *prog=((byte_t *(*)(void *))get)(ctx);
        if(!prog) return 0;
        uint32_t count=U32(prog,0x144);
        byte_t *rows=PTR(prog,0x148);
        out->reason=7;
        if(!rows || !count || count>256) return 0;
        out->reason=8;
        for(uint32_t i=0;i<count;i++){
            byte_t *row=rows+i*24;
            uint32_t lo=U32(row,16),hi=U32(row,20);
            if(!PTR(row,0) || hi<=lo || hi-lo>200000) continue;
            byte_t *table=PTR(PTR(row,0),0x30);
            if(!table) continue;
            for(uint32_t j=0;j<hi-lo;j++){
                if(U64(table,j*136+16)==OBJTYPE && lo+j!=0){
                    out->collector=gc;out->slot=slot;out->reason=0;
                    return lo+j;
                }
            }
        }
    } __except(EXCEPTION_EXECUTE_HANDLER){if(out->reason>4) out->reason=9;}
    return 0;
}
uint32_t flight_token(byte_t *base,size_t size,FlightTask *out) {
    __try {
        out->reason=compatible(base,size);
        if(out->reason) return 0;
        out->reason=4;
        for(uint32_t i=0;i<128;i++){
            uint32_t token=lookup(base,size,out,i);
            if(token) return token;
        }
    } __except(EXCEPTION_EXECUTE_HANDLER){out->reason=10;}
    return 0;
}
int flight_pin(byte_t *base,FlightTask *out,void *task){
    __try {
        if((uintptr_t)task<65536 || !out->collector || PTR(block(out->slot),0x1470)!=out->collector) return 0;
        volatile byte_t probe=((byte_t*)task)[0x3f]; (void)probe;
        ((void(*)(void*,void*))(base+PIN))(out->h,task);
        return (uint32_t)out->h[0]!=0;
    } __except(EXCEPTION_EXECUTE_HANDLER){return 0;}
}
// 0 pending, 1 returned owned entity, -1 completed with error, -2 fault.
int flight_poll(byte_t *base,size_t size,FlightTask *task,uint64_t *entity){
    __try {
        if(compatible(base,size) || task->slot>=128) return -3;
        byte_t *tls=block(task->slot);
        byte_t *gc=task->collector;
        if(!tls || !gc || PTR(tls,0x1470)!=gc) return 2;
        size_t stride=U32(gc,0x161c);
        if(stride<8 || stride>256) return -2;
        uint32_t slot=((uint32_t)task->h[0]>>4)&0xffffff;
        byte_t *at=(byte_t *)(U64(PTR(gc,0x1610),stride*slot)&0x00ffffffffffffffULL);
        if(!at || at[0x12]!=5) return 0;
        int ok=U64(at,0x20)!=0 ? -1 : (U64(at,0x28)!=0 ? 1 : -4);
        uint64_t pair[2];
        if(ok==1) memcpy(pair,at+0x28,16);
        ((void(*)(void*))(base+DROP))(task->h);
        if(ok==1) memcpy(entity,pair,16);
        return ok;
    } __except(EXCEPTION_EXECUTE_HANDLER){return -2;}
}
