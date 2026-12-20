"""Map only host calls and output pointers. Never replace simulation logic."""
from pathlib import Path
import re
base=Path(__file__).resolve().parent.parent
s=(base/'highline.rhai').read_text().replace('frame()>3','this.hostTick()>3')
s=re.sub(r'\b(load_data|seconds|key_down|key_pressed|in_vehicle|native_float|native_bool|native_vec3|native_int|native|native_exists)\(',r'this.\1(',s)
s=s.replace('obj.valid','obj!=0')
s=s.replace('actor.entity()', 'this.resultActor').replace('!actor.valid','actor==0')
s=s.replace('selected.int()' , 'this.gunId')
s=s.replace('found.bool()','this.resultHit').replace('point.vec3()','this.resultP').replace('normal.vec3()','this.resultN').replace('ped.valid','valid_actor()').replace('x.float()', 'floatout()').replace('y.float()','floatout()')
s=re.sub(r'(?<!fn )\b(webRay|worldRay|readShape|localSession)\(',r'this.\1(',s)
s=s.replace('if !this.native_bool("0x3374F13934AF2850",[point,x,y])','if !valid_actor()')
(base/'mockGame.rhai').write_text(s)

