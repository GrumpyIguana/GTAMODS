"""Generate the isolated hybrid variant from the pinned P34.8 modules."""
from pathlib import Path
import hashlib, shutil, subprocess, sys
here=Path(__file__).resolve().parent
root=here.parents[1]
out=root/'build'/'p362-hybrid'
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
change(a,'this.initOrbit();','this.initOrbit();this.ownerInit();')
change(a,'key_pressed("F7") || (rb','(rb')
change(a,'P34.8','P36.2')
change(a,'if !trigger && this.fpId!=0','if !trigger')
change(a,'fn stop() {this.endOrbit();','fn stop() {this.yieldCamera("shutdown");')
change(a,'this.rounds=[];this.endOrbit();this.restore(false);this.actor=();','this.rounds=[];this.yieldCamera("vehicle/death/unavailable");this.restore(false);this.actor=();')
change(a,'this.endOrbit();this.defaultView();','this.yieldCamera("mode toggle");this.defaultView();')
change(a,'this.endOrbit();this.restore(false);this.actor=ped;','this.yieldCamera("actor changed");this.restore(false);this.actor=ped;')
change(a,'if !this.enabled {this.clearSolar();','if !this.enabled {this.yieldCamera("disabled");this.clearSolar();')
def section(file,start,end,body):
    p=out/file
    t=p.read_text()
    i=t.index(start);j=t.index(end,i)
    p.write_text(t[:i]+body+t[j:])
section(a,'    if key_pressed("F1")','    if this.previewOpen &&', '''    // Ownership follows the Highline toggle. F1 only retries a missing view.
    if key_pressed("F1") && this.fpId==0 {this.fpRetry=0.0;}
''')
section(a,'    let useEyes=','    if !held && this.live.linked', '''    try {this.hybridCamera(ped,pos,now);}
    catch (err) {
        this.camError=err;this.yieldCamera("camera error");this.fpRetry=now+0.35;log("HL362 camera error "+err);
    }
''')
change('orbit.rhai','if !this.cfg.customCamera {this.endOrbit();return;}','if this.firstPerson || !this.cfg.customCamera {return;}')
change('eyes.rhai','if now>=this.fpLocalAt {','''if this.fpHidden==ped && native_bool("0x805BFB3500369134",[ped]) {
        native("0x37B27ED0E86B4B03",[ped,false]);
    }
    if now>=this.fpLocalAt {''')
change('eyes.rhai',' || !native_bool("0x3AC92C60BBEA0759",[this.fpId])','')
change('eyes.rhai','this.closeEyes();this.fpRetry=now+0.5;', 'this.yieldCamera("session changed");this.fpRetry=now+0.5;')
change('bindings.json','{\n','{\n  "0xCE552407408387F8": "IS_CINEMATIC_CAM_RENDERING",\n')
change('build.py','P34.8','P36.2')
change('build.py','orbit eyes immersion','orbit eyes hybrid immersion')
shutil.copyfile(here/'hybrid.rhai',out/'hybrid.rhai')
change('tests/host.rhai','fn native_bool(name,args) {','''fn native_bool(name,args) {
    if name=="0xCE552407408387F8" {return this.cinema==true;}
    if name=="0x3AC92C60BBEA0759" {return this.rendering==true;}''')
change('tests/host.rhai','s.start();s.frame();','s.allowOrbit=true;s.start();s.frame();')
m='immersion.rhai'
change(m,'this.vmEffort=0.0;', 'this.vmCatch= -10.0;this.vmGrip=0.0;this.vmBrace=0.0;this.vmEffort=0.0;')
change(m,'this.vmNext= -this.vmSide;', 'this.vmCatch=now;this.vmNext= -this.vmSide;')
change(m,'this.vmLine=false;this.vmCast=now;', 'this.vmGrip=0.0;this.vmLine=false;this.vmCast=now;')
change(m,'this.vmAir=this.actualAir==true;', 'this.vmAir=this.actualAir || this.actualFall;')
change(m,'if this.actualAir!=true && this.vmAir==true','if !this.actualAir && !this.actualFall && this.vmAir==true')
section(m,'    let grip=if link','    let off=', '''    this.armPose=this.handState(link,age,miss,drop,now);
    let targetGrip=if link {ease((age-0.095)/0.12)*loadedGrip(this.vmLoad,this.vmEffort)}else{0.0};
    this.vmGrip+=(targetGrip-this.vmGrip)*blendGain(dt,if link {0.048}else{0.068});
    let grip=this.vmGrip;
    let rush=ease(speed/75.0);
    let sway=limit(dot(v,this.fpRight)/55.0,-1.0,1.0);
''')
change(m,'0.5*off)+0.095*this.vmPan','0.155*off)+0.095*this.vmPan-0.022*rush*sway')
change(m,'-0.022*this.vmLoad;', '''-0.022*this.vmLoad+0.012*rush;
    if link {wy=limit(wy,0.34,0.88);wx=limit(wx,0.085,0.915);}''')
change(m,'if active && off<0.99 &&','if active &&')
change(m,'if link && this.project && (off<0.99 || !c.firstPersonArms)', 'if link && this.project')
change(m,'0.42*(1.0-grip),effort,','0.42*(1.0-grip),limit(effort+0.24*this.vmLoad,0.0,1.0),')
section(m,'        let brace=', '        if fire &&', '''        let bracing=1.0-ease((now-this.vmLand)/0.24);
        this.vmBrace+=(bracing-this.vmBrace)*blendGain(dt,0.055);
        let rise=limit(v.z/36.0,-1.0,1.0);
        for hand in [-1.0,1.0] {
            if (active && hand==side) || (fire && hand==fs) {continue;}
            let drift=sin(now*1.65+hand);
            let y=if this.vmAir {1.015-0.068*rise+0.022*this.vmInertia+0.034*drift+0.022*rush}
                  else {1.088+0.008*drift};
            let brace=this.vmBrace;
            let x=0.5+hand*(0.362-0.063*brace+0.027*rush)-sway*0.024;
            draw_glove([x,y-0.222*brace,hand,0.17-0.08*brace,0.75+0.18*brace,0.0,0.0,0.39,0.88,0.0]);
        }
''')
change(m,'fs,0.08,0.78,0.0,','fs,0.08+0.22*this.charge*(1.0-thrust),0.78+0.12*thrust,0.0,')

change('bindings.json','{\n','{\n  "0x0045375EEF69681D": "DOES_PLAYER_VEH_HAVE_RADIO",\n  "0x3F95236C1750883B": "GET_PLAYER_RADIO_STATION_INDEX",\n  "0xAF1FE2180E9DF134": "GET_NUM_UNLOCKED_RADIO_STATIONS",\n')
change('build.py','airborne ambience','airborne radio ambience')
shutil.copyfile(here/'radio.rhai',out/'radio.rhai')
change(a,'this.musicNext=0.0;', '''this.radioIndex= -1;this.radioCount=0;this.radioOn=false;this.radioUntil=0.0;
    this.radioOK=native_exists("0x0045375EEF69681D") && native_exists("0x3F95236C1750883B") && native_exists("0xAF1FE2180E9DF134");
    log("P36.2-R1 vehicle radio available "+this.radioOK);
    this.musicNext=0.0;''')
change('ambience.rhai','log("HLmusic "+state);','''// The running music helper understands two wire commands. HLradio carries the reason.
        log("HLmusic "+(if state=="radio" {"police"} else {state}));''')
change('ambience.rhai','this.musicState(if now<this.musicCalm {"police"} else {"calm"},now);','''let playing=this.carRadio(now);
    this.musicState(if now<this.musicCalm {"police"} else if playing {"radio"} else {"calm"},now);''')
change('tests/host.rhai','fn native_bool(name,args) {','''fn native_bool(name,args) {
    if name=="0x0045375EEF69681D" {return this.hasRadio==true;}''')
change('tests/host.rhai','fn native_int(name,args) {','''fn native_int(name,args) {
    if name=="0x3F95236C1750883B" {return this.station;}
    if name=="0xAF1FE2180E9DF134" {return 10;}''')
change('tests/music.rhai','"music transitions passed"',(here/'test_radio.rhai').read_text())
print('P36.2-R1',hashlib.sha256(bundle()).hexdigest())
# Carry over the original pitch, no-roll, release and vehicle regression checks.
section('tests/eyes.rhai','s.press=["F1"];','s.press=["F6"];','''s.press=["F1"];s.frame();
if s.fpId!=id || !s.hidden {throw "F1 must not relinquish traversal";}
''')
shutil.copyfile(here/'test_hybrid.rhai',out/'tests/hybrid.rhai')

if '--third-person' in sys.argv:
    out=root/'build'/'p362-third'
    shutil.copytree(root/'build'/'p362-hybrid',out,dirs_exist_ok=True)
    change('eyes.rhai','this.firstPerson=true;', 'this.firstPerson=false;this.thirdPoint=();this.thirdWind=0.0;')
    change(a,'this.firstPerson=true;this.fpRetry','this.firstPerson=false;this.fpRetry')
    change(a,'P36.2 | Highline OFF | RB + D-pad Left to enter first person','P36.2-T1 | Third person | RB + D-pad Left')
    change(a,'P36.2-R1 vehicle','P36.2-T1 vehicle')
    change('build.py','P36.2 Locking','P36.2-T1 Locking')
    section(a,'    // Ownership follows','    if this.previewOpen &&','''    if key_pressed("F1") {
        this.yieldCamera("view switch");this.firstPerson=!this.firstPerson;
        this.fpRetry=0.0;this.wipeQueries();this.thirdPoint=();
        notify(if this.firstPerson {"Hybrid first person"} else {"Third person"});
    }
''')
    change(a,'    try {this.hybridCamera(ped,pos,now);}', '''    if this.firstPerson {
        try {this.hybridCamera(ped,pos,now);}''')
    change(a,'log("HL362 camera error "+err);','log("HL362 camera error "+err);\n        }')
    change('perf.rhai','    if this.vmOK && this.fpId!=0 {','''    if !this.firstPerson && this.enabled && this.bodyValid {
        if this.sprayEvent(this.webInput)==1 && this.cfg.webAudio {log("HL347 thwip");}
        if this.cfg.windAudio && this.thirdPoint!=() && this.bodyDt>0.002 {
            let speed=limit(mag(diff(this.bodyPoint,this.thirdPoint))/this.bodyDt,0.0,150.0);
            this.thirdWind+=(speed-this.thirdWind)*blendGain(this.bodyDt,0.033);
            air_sound([this.thirdWind,0.0,0.0,this.cfg.windVolume,0,0.0,0.0,0.0]);
        }
        this.thirdPoint=this.bodyPoint;
    } else {this.thirdPoint=();this.thirdWind=0.0;}
    if this.vmOK && this.fpId!=0 {''')
    print('P36.2-T1',hashlib.sha256(bundle()).hexdigest())
