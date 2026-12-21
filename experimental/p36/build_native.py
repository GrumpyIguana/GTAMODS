"""Generate the isolated native-view variant from the pinned P34.8 modules."""
from pathlib import Path
import hashlib, shutil, subprocess, sys
here=Path(__file__).resolve().parent
root=here.parents[1]
out=root/'build'/'p36-native'
src=root/'traversal'
out.mkdir(exist_ok=True,parents=True)
for file in [*src.glob('*.rhai'),src/'build.py',src/'bindings.json']:
    if not file.name.startswith('mock'): shutil.copyfile(file,out/file.name)
shutil.copytree(src/'tests',out/'tests',dirs_exist_ok=True)
def bundle():
    subprocess.run([sys.executable,'build.py'],cwd=out,check=True)
    return (out/'highline.rhai').read_bytes()
if hashlib.sha256(bundle()).hexdigest()!='3962b0fa12ecc33fd9a7385bb886aca6723fe9b8f73b1961170a9762b5e55053':
    raise SystemExit('Expected the P34.8 baseline')
def change(name,old,new):
    p=out/name
    t=p.read_text()
    if old not in t: raise ValueError(old)
    p.write_text(t.replace(old,new))
a='adapter.rhai'
change(a,'this.cfg=swingSettings();','this.cfg=swingSettings();this.nativeInit();')
change(a,'this.firstPerson=true;this.fpRetry','this.firstPerson=false;this.fpRetry')
change(a,'key_pressed("F7") || (rb','(rb')
change(a,'if !trigger && this.fpId!=0 {','if !trigger {')
change(a,'this.webInput=held;', '''this.webInput=held;
        if held && !this.firstPerson {
            this.n36Cast=now+0.15;this.n36Next=now;
            if this.cfg.webAudio {log("HL347 thwip");}
        }''')
change(a,'notify(if this.firstPerson {"First person | F4 physics"} else {"Third person"});',
       '''this.sprayHeld=this.webInput;
        log("HL36 stabilized "+this.firstPerson);
        notify(if this.firstPerson {"P36 | Highline stabilized"} else {"P36 | Gameplay camera | F7 native view"});''')
change(a,'P34.8 | Highline OFF | RB + D-pad Left to enter first person','P36 | RB + D-pad Left for webs | F7 native view')
change(a,'Highline ON | RT web | A reel | RB + Left to exit','P36 | Native trial | RT web | F1 stabilized')
change(a,'P34.8','P36')
change('build.py','P34.8','P36')
change('build.py','orbit eyes immersion','orbit eyes native_view immersion')
shutil.copyfile(here/'native_view.rhai',out/'native_view.rhai')
# Never start the shoulder orbit when the engine owns the camera.
change('orbit.rhai','if !this.cfg.customCamera {this.endOrbit();return;}','if !this.firstPerson || !this.cfg.customCamera {return;}')
change('perf.rhai','    this.travelTick(startTime);','''    this.travelTick(startTime);
    if this.n36OK {
        try {this.nativeFrame(startTime);} catch (err) {this.n36OK=false;log("HL36 presentation error "+err);}
    }''')
# A single input edge goes to the local audio helper, even across F1 switches.
change('immersion.rhai','if this.sprayEvent(this.webInput)==1 && c.webAudio','if this.sprayEvent(this.webInput)==1 && c.webAudio && this.firstPerson')
script=bundle()
print('P36',hashlib.sha256(script).hexdigest())
# The fake host normally assumes an attached web when receiving an IK command.
change('tests/host.rhai','        if args[1]!=this.lead {','''        if this.lead==0 && args[1]==4 && args[6]==65 {this.castRequest=true;return;}
        if args[1]!=this.lead {''')
