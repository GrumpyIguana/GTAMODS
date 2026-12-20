"""Compile the four public CC0 3DTextures.me Skin Human 002 PNGs into a tile.
Run with the publisher's unmodified PNGs in assets/skin002. Pillow required.
The checked-in tile is all that the Rust build needs.
"""
from pathlib import Path
from PIL import Image,ImageFilter
import math
root=Path(__file__).resolve().parents[1]/"assets/skin002"
def read(name):
    with Image.open(root/("Skin_Human_002_"+name+".png")) as src:
        return src.convert("RGB").resize((256,256),Image.Resampling.LANCZOS)
color,normal,spec,ao=map(read,("COLOR","NRM","SPEC","OCC"))
# Keep the warm variation in diffuse but reduce low-frequency pigmentation.
local=color.filter(ImageFilter.GaussianBlur(4))
def byte(v):return max(0,min(255,round(v)))
tile=bytearray()
for y in range(256):
    for x in range(256):
        p=x,y
        rgb=color.getpixel(p)
        mean=local.getpixel(p)
        nx,ny,_=normal.getpixel(p)
        roughness=0.84-0.43*math.sqrt(spec.getpixel(p)[0]/255)
        # Neutral, woven twill swatch for the rolled cuff. Periodic at both axes.
        over=((x//2-y//2)%4)<2
        thread=math.cos((x if over else y)*math.pi)
        fabric=128+12*thread+10*math.sin((x-y)*math.pi/4)+4*math.cos(y*math.pi/2)
        tile.extend(byte(v+(v-m)*0.58) for v,m in zip(rgb,mean))
        tile.extend([nx,ny,byte(roughness*255),ao.getpixel(p)[0],byte(fabric)])
(root/"skin.tile").write_bytes(tile)
