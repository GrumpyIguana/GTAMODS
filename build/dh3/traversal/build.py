"""Assemble the single RhaiHook script. Only pre-audited SDK bindings."""
from pathlib import Path
import json, re, os
root=Path(__file__).resolve().parent
modules='settings vec solver contact targeting queries vehicle bindings orbit eyes immersion grip hud outdoor protection carrier flight animation swingfire solar hellfire plasma clipindex preview controlled stances airborne ambience perf adapter'.split()
def build():
    text='// Highline 4.4-L5-DH3 Locking Winch / game 1794606036 / RhaiHook 0.1.0\n'
    for n in modules:
        text+='\n// ---- '+n+'.rhai ----\n'+(root/(n+'.rhai')).read_text().strip()+'\n'
    names=re.findall(r'^fn (\w+)\(',text,re.M)
    assert len(names)==len(set(names))
    forbidden=['SET_ENTITY_COORDS','SET_ENTITY_HEADING','FREEZE_ENTITY_POSITION','bankEntry(','beginZip(','swingEntry(','zipFraction(','0x294E68AB82610485','0xBA3B9AE430D463F9']
    motion=text.split('// ---- outdoor.rhai ----')[0]+text.split('// ---- adapter.rhai ----')[1]
    for k in forbidden+['0x53E25C7ADC65CCAE','0xE9500D321E10C3ED']: assert k not in motion,k
    assert text.count('native("0x53E25C7ADC65CCAE"')==2
    assert text.count('native("0x53E25C7ADC65CCAE",[this.platform,')==1
    assert text.count('native("0x294E68AB82610485",[this.platform,')==1
    assert 'qKey(' not in text and 'resetTrial(' not in text
    assert text.count('native("0x91692E90E3664484"')==3  # mutually exclusive drive and RT handoff
    tokens=set(re.findall(r'0x[0-9A-Fa-f]{16}',text))
    manifest=json.loads((root/'bindings.json').read_text())
    assert tokens==set(manifest)-{'GET_ENTITY_COORDS'}
    sdk=Path(os.environ.get('HIGHLINE_SDK',root.parent/'natives.h'))
    if sdk.is_file():
        src=sdk.read_text(errors='ignore')
        for k,v in manifest.items():
            assert any((' '+v+'(') in ln and (k=='GET_ENTITY_COORDS' or k.upper() in ln.upper()) for ln in src.splitlines()),(k,v)
    (root/'highline.rhai').write_bytes(text.encode('ascii'))
    return text
if __name__=='__main__': print('Bundled',len(build()),'bytes')
