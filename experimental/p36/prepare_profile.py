"""Finish a separate P36 profile. Run after building its local DisplayFirst loader."""
from pathlib import Path
import hashlib, sys, shutil

here=Path(__file__).resolve().parent
root=here.parents[1]
s=Path(sys.argv[1]).resolve()
n=Path(sys.argv[2]).resolve()
assert n!=s and n.parent==s.parent
def digest(file):
    return hashlib.sha256(file.read_bytes()).hexdigest()
def require(file,sha):
    if digest(file)!=sha: raise ValueError(f'Unexpected file {file.name}')

require(s/'mods/RhaiHook/scripts/highline.rhai','3962b0fa12ecc33fd9a7385bb886aca6723fe9b8f73b1961170a9762b5e55053')
require(n/'DisplayFirst/bin/larp.exe','8e0461e4868939d031b71e47aa9490d1a5b1c22535f41941280db9664ea2da96')
require(n/'mods/RhaiHook.asi','0d0d69fef5251ab7e9671864845dd5ad0ee37be1ce7234e92450bdbe9d095dc0')
loader=n/'DisplayFirst/mods/DisplayFirst.asi'
assert (str(n)+'\\').encode('utf-16-le') in loader.read_bytes()
assert [p.name for p in loader.parent.glob('*.asi')]==['DisplayFirst.asi']
assert not list(loader.parent.glob('*.dll'))
base='Play Penthouse Swing Mod.cmd'
text=(s/base).read_text()
def change(a,b):
    global text
    if text.count(a)!=1: raise ValueError(a)
    text=text.replace(a,b)
# The launcher's existing session copy is the only settings file edited.
change('set "LARP_FRAME_RATE=60"', 'set "LARP_FRAME_RATE=60"\nset "LARP_FIRST_PERSON="\nset "LARP_FOV_FIRST_ON_FOOT="')
change("$values=@{resolution=", "$values=@{first_person='on';fov_first_on_foot='95';resolution=")
# Resolve the display log before cd changes the relative batch path.
change('> "%~dp0play-swing-display.log"', '> "%SWING%\\play-swing-display.log"')
change('echo Highline / on foot only. Wait for Highline ON on the pool terrace.',
       'echo P36 Native - F7 toggles game view. F1 switches Highline stabilization.')
change('RB + D-pad Down or F7 toggles physics debug.', 'RB + D-pad Down toggles physics debug.')
change('title LarpCity - Penthouse Swing - Highline','title Highline P36 Native')
assert 'set "STARTSAVE=%~dp0..\\Reset Start"' in text
assert 'set "LARP_DATA_DIR=%~dp0Sessions\\' in text
assert 'if /i "%~1"=="--prepare-only" exit /b 0' in text
config=(s.parent/'Reset Start/7952987A/settings.ini').read_text()
for key in ['first_person','fov_first_on_foot']:
    assert sum(line.split('=')[0].strip()==key for line in config.splitlines())==1
(n/base).write_text(text)
dest=n/'mods/RhaiHook/scripts/highline.rhai'
bundle=root/'build/p36-native/highline.rhai'
assert b'P36 Locking Winch' in bundle.read_bytes()
assert not dest.exists() or digest(dest)==digest(bundle)
shutil.copyfile(bundle,dest)
for dep in ['web_audio.py','web-thwip.wav','../Highline-P33/ambience.py','../Highline-P33/Music.txt']:
    assert (n/'OfflineLab/mods/Highline-P36'/dep).is_file()
for name in ('solver.rhai','contact.rhai','settings.rhai','eyes.rhai','grip.rhai','protection.rhai','solar.rhai','swingfire.rhai'):
    require(root/'build/p36-native'/name,digest(root/'traversal'/name))
require(dest,digest(bundle))
launcher=n/'Play Highline P36 Native.cmd'
shutil.copyfile(here/launcher.name,launcher)
print('Prepared',launcher.name,digest(dest))
