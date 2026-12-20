// Highline startup order for the local Swing profile. No game changes.
// The LarpCity mods loader calls us at startup. Leave the graphics and
// input subsystems alone through early startup. Frame reports can be absent.
#define WIN32_LEAN_AND_MEAN
#include <windows.h>
#include <stdio.h>
#include <string.h>
#include <wchar.h>
static const wchar_t base[] = LR"(D:\Games\GTA 6 MODS\LarpCity Penthouse\Swing\)";
static bool framesStarted(const wchar_t *name, bool delayed=false) {
    HANDLE h=CreateFileW(name,GENERIC_READ,FILE_SHARE_READ|FILE_SHARE_WRITE|FILE_SHARE_DELETE,
                         nullptr,OPEN_EXISTING,FILE_ATTRIBUTE_NORMAL,nullptr);
    if(h==INVALID_HANDLE_VALUE) return false;
    char b[16384+64]={}; DWORD n; size_t kept=0;
    bool ok=false;
    while(ReadFile(h,b+kept,16384,&n,nullptr) && n) {
        b[kept+n]=0;
        if(strstr(b,"times between presents over ")!=nullptr ||
           (delayed && strstr(b,"the title's own values: resolution=")!=nullptr)) {ok=true;break;}
        size_t total=n+kept;
        kept=total>63?63:total;
        memmove(b,b+total-kept,kept);
    }
    CloseHandle(h);
    return ok;
}
#ifdef TEST_READER
int wmain(int argc,wchar_t** argv) {
    for(int i=1;i<argc;i++) {
        bool started=framesStarted(argv[i],i==4);
        printf("case %d: %s\n",i,started?"ready":"wait");
        if(started!=(i>=3)) return 1;
    }
    return 0;
}
#else
static DWORD WINAPI startSwing(void*) {
    wchar_t exe[MAX_PATH]={}, expected[MAX_PATH]={}, logFile[MAX_PATH]={}, hook[MAX_PATH]={};
    wcscpy_s(expected,base);wcscat_s(expected,L"DisplayFirst\\bin\\larp.exe");
    if (!GetModuleFileNameW(nullptr,exe,MAX_PATH) || _wcsicmp(exe,expected)!=0) return 0;
    wcscpy_s(logFile,base);wcscat_s(logFile,L"play-swing-display.log");
    wcscpy_s(hook,base);wcscat_s(hook,L"mods\\RhaiHook.asi");
    for(int i=0;i<480;i++) {
        Sleep(250);
        // Some hosts display gameplay without emitting the periodic FPS report.
        // After 25 s accept the title's initial graphics settings instead.
        if(!framesStarted(logFile,i>=99)) continue;
        Sleep(1000);
        HMODULE m=LoadLibraryExW(hook,nullptr,LOAD_LIBRARY_SEARCH_DLL_LOAD_DIR | LOAD_LIBRARY_SEARCH_SYSTEM32);
        if(!m) fprintf(stderr,"Highline: RhaiHook failed to load, Windows error %lu\n",GetLastError());
        else fprintf(stderr,"Highline: display started, RhaiHook loaded\n");
        fflush(stderr);
        return 0;
    }
    fprintf(stderr,"Highline: no frame report within two minutes. Continuing without Swing.\n");
    fflush(stderr);
    return 0;
}
BOOL WINAPI DllMain(HINSTANCE,DWORD reason,LPVOID) {
    if(reason==DLL_PROCESS_ATTACH && !QueueUserWorkItem(startSwing,nullptr,WT_EXECUTELONGFUNCTION)) return FALSE;
    return TRUE;
}
#endif
