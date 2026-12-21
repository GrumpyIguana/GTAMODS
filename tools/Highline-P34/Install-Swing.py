"""Install a matched Highline pair only when the local profile is idle."""
from pathlib import Path
import os, hashlib, ctypes, tempfile
from ctypes import wintypes as w
pkg=Path(__file__).resolve().parent
root=pkg.parents[2]/"mods"
pairs=[('RhaiHook.asi', '0d0d69fef5251ab7e9671864845dd5ad0ee37be1ce7234e92450bdbe9d095dc0', {'e3b6b30942679c8d0a51b7d56084a486848805830d309598e88e1a46438439f3', '5f91916cda17e9aa003cc4f3d8c0ed2153cfcb767b58a606f6c605419651c040', 'cd92297a3bb9b22f574baad3baae07a0bb79c072125b0f5e5e10481c9f7ea338'}), ('RhaiHook/scripts/highline.rhai', '3962b0fa12ecc33fd9a7385bb886aca6723fe9b8f73b1961170a9762b5e55053', {'394c898b5f99f30514139672b7ca5da1cc843f980254f4307370f9d0d27b2681', 'f1415378f6b8073d85545873382ea5c379574a83f66b980b7abb43e5f233218e', 'f0ee5e470a926e78a621edf9fe51b9bb22b4d600755b807202e13eee0a6029c6', '9ca04be8f0fef09bcbd5ef914786e5e5bc539e9235042e301d3213d3ac9b301d', 'd0531185acb0055122a643ac2e39012cb78f45e7eb2d41a3453f13c332c9f044', '6dc690a4f8a5443810e6b6a8dfd0d0061cdc5b3f394a9645a451d69c6bec55d6', 'f34e2eb05f797220733b5f0b7df48107a49e58d27c6718bbc82ef9df7901415c', '359a0a3836a9e09604a6c417ad976047602ed42f6bcf3aa08322d2ea136bab88'})]
def digest(p):
    return hashlib.sha256(p.read_bytes()).hexdigest()
def swap(src,dest,expected):
    with tempfile.NamedTemporaryFile(dir=pkg,delete=False) as f:
        f.write(src.read_bytes())
    tmp=Path(f.name)
    if digest(tmp)!=expected: raise RuntimeError("File verification failed")
    os.replace(tmp,dest)
k=ctypes.WinDLL('kernel32',use_last_error=True)
k.CreateFileW.argtypes=[w.LPCWSTR,w.DWORD,w.DWORD,w.LPVOID,w.DWORD,w.DWORD,w.HANDLE]
k.CreateFileW.restype=w.HANDLE
k.CloseHandle.argtypes=[w.HANDLE]
lock=k.CreateFileW(str(root/'RhaiHook/RhaiHook.log'),0x80000000,0,None,3,0,None)
if lock==w.HANDLE(-1).value:
    raise SystemExit("Close Swing first and wait for it to exit. The log is locked or unavailable.")
pending=[]
done=[]
try:
    for name,new,allowed in pairs:
        dst=root/name
        old=digest(dst)
        if old==new: continue
        src=pkg/(dst.name+('.p348' if dst.suffix=='.rhai' else '.p342'))
        if old not in allowed or digest(src)!=new: raise RuntimeError("Unrecognized build or damaged package")
        backup=pkg/(old+'.bak')
        if not backup.exists(): backup.write_bytes(dst.read_bytes())
        if digest(backup)!=old: raise RuntimeError("Backup mismatch")
        pending.append((dst,old,src,new,backup))
    for dst,old,src,new,backup in pending:
        if digest(dst)!=old: raise RuntimeError("Installation changed")
        swap(src,dst,new)
        done.append((dst,old,backup))
        if digest(dst)!=new: raise RuntimeError("Verification failed")
    print("Verified P34.8 airborne camera script and P34.2 hands",root)
except BaseException:
    for dst,old,backup in reversed(done): swap(backup,dst,old)
    raise
finally:
    k.CloseHandle(lock)
