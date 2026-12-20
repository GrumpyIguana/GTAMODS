"""Rebuild and run the complete script and the independent test suites."""
import hashlib,json,os,subprocess,sys
from pathlib import Path
root=Path(__file__).resolve().parent
host=Path(os.environ.get('RHAI_HARNESS',root.parent)).resolve()
for name in ('pg.js','pg.wasm','test.cjs'):
    if not (host/name).is_file():raise SystemExit('Set RHAI_HARNESS to the directory containing '+name)
for script in ['build.py','tests/mocks.py','tests/bind.py']:
    subprocess.run([sys.executable,str(root/script)],cwd=root,check=True)
sha=lambda f:hashlib.sha256(f.read_bytes()).hexdigest()
core='tests/vec vec settings contact solver '
suites={'parse':'highline'}
for n in ['core','mandatory','contact','forces','winch']:
    suites[n]=core+'tests/'+n
suites.update({'target':core+'targeting tests/target','sensors':core+'targeting mockSensors tests/sensors','hud':core+'targeting hud tests/hud'})
for n in ['adapter','lifecycle','chain','pose','steering','swingfire','solar','hellfire','preview','carrier','vehicle','stability','airborne','controlled','stances']:
    suites[n]='mockGame tests/host tests/'+n
report={'scope':'Rhai WASM and mocked game host. No live gameplay.', 'script_sha256':sha(root/'highline.rhai'),'runtime_sha256':sha(host/'pg.wasm'),'sdk_checked':Path(os.environ.get('HIGHLINE_SDK',root.parent/'natives.h')).is_file(),'results':{}}
for name,suite in suites.items():
    result=subprocess.run(['node',str(host/'test.cjs'),*[str(root/(f+'.rhai')) for f in suite.split()]],cwd=host,capture_output=True,text=True)
    out=result.stdout.strip()
    if result.returncode or (name!='parse' and not out.startswith('[')):
        raise SystemExit(name+' FAILED '+result.stderr+out)
    report['results'][name]=json.loads(out.replace('#{','{')) if out else 'compiled'
    print('PASS',name,flush=True)
(root/'results.json').write_text(json.dumps(report,indent=2)+'\n')
print('Bundle SHA-256',report['script_sha256'])
