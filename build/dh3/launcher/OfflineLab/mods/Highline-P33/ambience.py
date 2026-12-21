"""Run the normal Swing launcher and a separate, session-scoped music player."""
import ctypes as ct
from ctypes import wintypes as w
import os
from pathlib import Path
import shutil
import subprocess as sp
import time

def audio_job():
    # Windows x64 JOB_OBJECT_LIMIT_KILL_ON_JOB_CLOSE. Only ffplay joins.
    k=ct.WinDLL("kernel32",use_last_error=True)
    k.CreateJobObjectW.restype=w.HANDLE
    k.SetInformationJobObject.argtypes=[w.HANDLE, w.DWORD, w.LPVOID, w.DWORD]
    k.AssignProcessToJobObject.argtypes=[w.HANDLE,w.HANDLE]
    handle=k.CreateJobObjectW(None,None)
    limits=ct.create_string_buffer(144)
    w.DWORD.from_buffer(limits,16).value=0x2000
    if not handle or not k.SetInformationJobObject(handle,9,limits,len(limits)):
        raise ct.WinError(ct.get_last_error())
    return k,handle

def follow(game,root,pkg,pos):
    song,exe=(pkg/"Music.txt").read_text(encoding="utf8").splitlines()
    exe=exe if Path(exe).is_file() else shutil.which("ffplay")
    if not exe or not Path(song).is_file():
        print("Music unavailable. Check Music.txt.")
        return
    k,job=audio_job()
    path=root/"mods/RhaiHook/RhaiHook.log"
    partial=b""
    playing=False
    retry=0
    active=None
    try:
        while game.poll() is None:
            now=time.monotonic()
            try:
                with path.open("rb") as stream:
                    end=stream.seek(0,2)
                    if end<pos:
                        pos=0
                        partial=b""
                    stream.seek(pos)
                    data=stream.read()
                    pos=stream.tell()
            except OSError:
                data=b""
            if data:
                *lines,partial=(partial+data).split(b"\n")
                for line in lines:
                    if b"[highline.rhai] HLmusic " in line:
                        if line.rstrip().endswith(b"HLmusic police"):
                            playing=False
                        elif line.rstrip().endswith(b"HLmusic calm"):
                            playing=True
            if active and (not playing or active.poll() is not None):
                if active.poll() is None:
                    active.terminate()
                active.wait()
                active=None
                retry=now+5 if playing else 0
            if active is None and playing and retry<=now:
                # Fresh decoder each time. No seek/resume or system volume changes.
                active=sp.Popen([exe,"-nodisp","-nostats","-loglevel","error","-volume","30",
                                 "-loop","0","-autoexit",song],stdin=sp.DEVNULL,creationflags=sp.CREATE_NO_WINDOW)
                if not k.AssignProcessToJobObject(job,int(active._handle)):
                    raise ct.WinError(ct.get_last_error())
            time.sleep(.15)
    finally:
        if active and active.poll() is None:
            active.terminate()
            active.wait()
        k.CloseHandle(w.HANDLE(job))

if __name__=="__main__":
    pkg=Path(__file__).resolve().parent
    root=pkg.parents[2]
    log=root/"mods/RhaiHook/RhaiHook.log"
    old=log.stat().st_size if log.exists() else 0
    game=sp.Popen([os.environ["COMSPEC"],"/d","/c","call","Play Penthouse Swing Mod.cmd"],cwd=root)
    try:
        follow(game,root,pkg,old)
    except Exception as exc:
        print("Ambient music unavailable:",exc)
    raise SystemExit(game.wait())
