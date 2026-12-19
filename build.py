"""Build Highline in isolation and optionally run the offline test suites."""
import argparse
import os
from pathlib import Path
import shutil
import subprocess
import sys

root = Path(__file__).resolve().parent
args = argparse.ArgumentParser(description=__doc__)
args.add_argument("--experimental", action="store_true", help="Use v49 with assisted controls")
args.add_argument("--test", action="store_true", help="Run the Rhai harness")
args.add_argument("--check", action="store_true", help="Compare 4.4-L5-P26-S2 with the checked-in script")
opt = args.parse_args()
if opt.check and opt.experimental:
    args.error("--check is only for the installed build")
if not __debug__:
    sys.exit("Build validation needs Python assertions enabled")

dest = root / "build" / ("v49" if opt.experimental else "4.4-L5-P26-S2")
shutil.copytree(root / "traversal", dest, dirs_exist_ok=True)
if opt.experimental:
    shutil.copytree(root / "experimental/v49", dest, dirs_exist_ok=True)
if opt.test:
    host = Path(os.environ.get("RHAI_HARNESS", root / "tools")).resolve()
    os.environ["RHAI_HARNESS"] = str(host)
    if os.environ.get("HIGHLINE_SDK"):
        os.environ["HIGHLINE_SDK"] = str(Path(os.environ["HIGHLINE_SDK"]).resolve())
subprocess.run([sys.executable, str(dest / ("verify.py" if opt.test else "build.py"))], check=True)
script = dest / "highline.rhai"
if opt.experimental:
    if opt.test:
        for test in sorted((root / "experimental/tests").glob("*.rhai")):
            subprocess.run(["node", str(host / "test.cjs"), str(dest / "mockGame.rhai"),
                            str(dest / "tests/host.rhai"), str(test)], cwd=host, check=True)
    # Keep the legacy unassisted host tests intact. Select the play profile for the output.
    raw = script.read_bytes()
    old = b"this.cfg=swingSettings();"
    assert raw.count(old) == 1
    output = dest / "assisted.rhai"
    output.write_bytes(raw.replace(old, b"this.cfg=playSettings();"))
    if opt.test:
        subprocess.run(["node", str(host / "test.cjs"), str(output)], cwd=host, check=True)
    script = output
if opt.check and script.read_bytes() != (root / "scripts/highline.rhai").read_bytes():
    sys.exit("The checked-in script differs from the source build")
print(script)
