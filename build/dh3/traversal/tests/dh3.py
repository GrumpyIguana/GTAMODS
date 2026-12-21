from pathlib import Path
import gzip,sys,subprocess,json,re,os,hashlib
u=Path(__file__).resolve().parents[1]
host=Path(os.environ['RHAI_HARNESS']).resolve()
subprocess.run([sys.executable,str(u/'build.py')],check=True,cwd=u)
subprocess.run([sys.executable,str(u/'tests/bind.py')],check=True,cwd=u)
mock=(u/'mockGame.rhai').read_text().replace('play_dh_clip(','this.play_dh_clip(')
raw=gzip.decompress(Path(sys.argv[1]).read_bytes()).decode()
impact=re.search(r'01:18:20\.835.*?handoff impact .*? v \((.*?)\)',raw)[1]
assert 'DH2 FAILED already ragdolling' in raw and 'ANIMATION: INACTIVE  RAGDOLL: NO' in raw
src=(u/'tests/host.rhai').read_text()
src=src[:src.index('s.start();')]+'''
fn play_dh_clip(ped,dict,clip,looping,phase,blend) {
    this.plays+=1;this.startPhase=phase;
}
s.street=true;s.start();s.actor=1;s.enabled=true;s.actualRag=false;s.dir=vec3(0.0,1.0,0.0);
s.requests=0;s.stops=0;s.releases=0;s.plays=0;s.mockPhase=0.0;s.loadedAnim=true;s.playing=true;
s.mockResult=0;s.missingObject=false;s.tumbling=false;s.mockN=vec3(0.0,1.0,0.0);
s.time=1.0;s.startRideMode(1,s.time);s.rideTick(1,s.time);
if !s.rideVerified {throw ["startup",s.rideStage,s.rideReason];}
'''
src=src.replace('fn native_bool(name,args) {','''fn native_bool(name,args) {
    if name=="0x593B6EB7211B62A3" {return this.playing;}
    if name=="0xD1F0E9882BD42914" && args[0]==82 {return !this.missingObject;}''')
src=src.replace('if name=="GET_ENTITY_COORDS" {return this.pos;}','if name=="GET_ENTITY_COORDS" {if this.carriedMock==true {return this.mockRide;}return this.pos;}')
src=src.replace('if this.carriedMock==true && args[2]==19 {return 39;}','''if this.carriedMock==true && args[2]==19 {
        this.probes.push(args);return 200+this.probes.len()-1;
    }''').replace('let h=args[0];this.resultActor=0;', '''let h=args[0];this.resultActor=0;
        if h>=200 {
            if this.mockResult==1 {return 1;}
            if this.mockResult<0 {return -1;}
            let r=this.probes[h-200];let axis=unit(diff(r[1],r[0]));
            this.resultHit=this.mockResult==2 && dot(axis,this.mockN)< -0.001;
            this.resultP=plus(r[0],scale(axis,if h==202 {0.42} else {0.57}));
            this.resultN=this.mockN;return 2;
        }''')
src=src.replace('s.street=true;s.start()', 's.probes=[];s.street=true;s.start()')
src=src.replace('fn native_int(name,args) {','''fn native_int(name,args) {
    if name=="0x158C3F087DC97878" {return this.hp;}
    if name=="0x92E8F3C3EA28A89F" {return 200;}''').replace('fn native(name,args) {','''fn native(name,args) {
    if name=="0x742054EA53D89812" {this.hp=args[1];return;}''')
test=(u/'tests/dh3.rhai').read_text().replace('IMPACT_V',impact)
(u/'mockGame.rhai').write_text(mock+'\n'+src+'\n'+test)
results={}
for n in ['highline','mockGame']:
 p=subprocess.run(['node',str(host/'test.cjs'),str(u/(n+'.rhai'))],cwd=host,capture_output=True,text=True)
 if p.returncode or (n=='mockGame' and 'DH3 PASS' not in p.stdout):
  print((p.stdout+p.stderr)[:900]);sys.exit(1)
 results[n]=p.stdout.strip() or 'compiled'
print(results)
results['scope']='Offline Rhai with mocked natives, not GTA playback'
results['sha256']=hashlib.sha256((u/'highline.rhai').read_bytes()).hexdigest()
(u/'tests/dh3-results.json').write_text(json.dumps(results,indent=2)+'\n')

