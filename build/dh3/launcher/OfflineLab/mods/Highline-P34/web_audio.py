"""Play the user's local thwip once per Highline cast. No audio in the repo."""
from pathlib import Path
import subprocess, sys, time, winsound

pkg=Path(__file__).resolve().parent
log=pkg.parents[2]/'mods/RhaiHook/RhaiHook.log'
wav=pkg/'web-thwip.wav'
cue=b'[highline.rhai] HL347 thwip'

def consume(data,play):
    *lines,tail=data.split(b'\n')
    for line in lines:
        if line.rstrip().endswith(cue):
            play()
    return tail

def play():
    try:
        winsound.PlaySound(str(wav),winsound.SND_FILENAME|winsound.SND_ASYNC|winsound.SND_NODEFAULT)
    except RuntimeError:
        pass

def follow(game=None):
    if not wav.exists():
        return
    # Start at EOF so an earlier session never plays back.
    pos=log.stat().st_size if log.exists() else 0
    last=time.monotonic()
    tail=b''
    while game is None or game.poll() is None:
        try:
            end=log.stat().st_size
            if end<pos:
                pos=0
                tail=b''
            if end>pos:
                with log.open('rb') as stream:
                    stream.seek(pos)
                    data=stream.read(65536)
                    pos=stream.tell()
                last=time.monotonic()
                tail=consume(tail+data,play)
                continue
        except OSError:
            pass
        if game is None and time.monotonic()-last>10:
            # Live helper retires when the game closes its log.
            import _winapi
            try:
                h=_winapi.CreateFile(str(log),0x80000000,0,0,3,0,0)
            except PermissionError:
                last=time.monotonic()
            except OSError:
                return
            else:
                _winapi.CloseHandle(h)
                return
        time.sleep(.01)

if __name__=='__main__':
    if sys.argv[1:]==['--live']:
        follow()
    else:
        game=subprocess.Popen([sys.executable,str(pkg.parent/'Highline-P33'/'ambience.py')])
        try:
            follow(game)
        except OSError as err:
            print('Web sound unavailable',err)
        raise SystemExit(game.wait())
