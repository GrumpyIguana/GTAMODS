"""Pack source textures once for the embedded Silk renderer (Python + Pillow)."""
import sys
from pathlib import Path
from PIL import Image
src = Path(__file__).resolve().parents[1] / "assets" / "hellfire"
out = Path(sys.argv[1])
base = Image.open(src/"core.jpg").convert("RGB")
em = Image.open(src/"emission.jpg").getchannel("R")
assert base.size == em.size == (512, 512)
base.putalpha(em)
(out/"lava.bin").write_bytes(base.tobytes())
for filename,n,mode in [("charge.jpg",200,"RGB"),("burst.webp",128,"RGBA")]:
    sheet=Image.open(src/filename).convert(mode)
    assert sheet.size == (8*n,8*n)
    with (out/(filename.split(".")[0]+".bin")).open("wb") as f:
        for i in range(64):
            x,y=i%8*n,i//8*n
            tile=sheet.crop((x,y,x+n,y+n))
            if mode=="RGBA":
                tile=tile.convert("RGBa") # premultiply before filtering
            f.write(tile.tobytes())
