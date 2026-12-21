"""Build only the separate hybrid hook. No edits to the base crate."""
from pathlib import Path
import shutil
here=Path(__file__).resolve().parent
root=here.parents[1]
dst=root/'build'/'hybrid-hook'
dst.mkdir(parents=True,exist_ok=True)
for name in ['src','.cargo','assets']:
    shutil.copytree(root/name,dst/name,dirs_exist_ok=True)
for name in ['Cargo.toml','Cargo.lock','build.rs','tools/hellfire.py']:
    (dst/name).parent.mkdir(exist_ok=True)
    shutil.copyfile(root/name,dst/name)
(dst/'scripts').mkdir(exist_ok=True)
shutil.copyfile(root/'build/p362-hybrid/highline.rhai',dst/'scripts/highline.rhai')
shutil.copytree(here/'arm',dst/'arm',dirs_exist_ok=True)
shutil.copyfile(here/'gpu.rs',dst/'src/gpu.rs')
def change(name,a,b):
    p=dst/name
    text=p.read_text()
    assert a in text,a
    p.write_text(text.replace(a,b))
change('build.rs','fn main() {','''fn main() {
    println!("cargo:rerun-if-changed=arm");
    cc::Build::new().cpp(true).file("arm/renderer.cpp").flag("/EHsc").flag("/std:c++20")
        .flag("/utf-8").define("_CRT_SECURE_NO_WARNINGS",None).define("UNICODE",None)
        .define("_UNICODE",None).warnings(false).compile("hybrid_gpu");
    for lib in ["d3d11","dxgi","dcomp","d3dcompiler","ole32","windowscodecs","user32","shell32"] {
        println!("cargo:rustc-link-lib={lib}");
    }''')
o='src/overlay.rs'
change(o,'#[path="gauntlet.rs"]','#[path="gpu.rs"] mod gpu;\n#[path="gauntlet.rs"]')
change(o,'Prim::Glove(hand) => hand.bounds(),','''Prim::Glove(hand) => {
                    let b=hand.bounds();
                    let margin=hand.2*0.085;
                    Bounds{left:b.left-margin,top:b.top-margin,right:b.right+margin,bottom:b.bottom}
                },''')
change(o,'''            for p in prims {
                if let Prim::Glove(hand)=p {hand.paint(bytes,surface.w,w,h,ox,oy);}
            }''','''            if !gpu::paint(&mut self.rig,prims,bytes,surface.w,area.left,area.top,w,h) {
                for p in prims {
                    if let Prim::Glove(hand)=p {hand.paint(bytes,surface.w,w,h,ox,oy);}
                }
            }''')
change(o,'let dc=p.paint(&prims,area).unwrap();','''let dc=p.paint(&prims,area).unwrap();
        if std::env::var_os("P362_CHECK_GPU").is_some() {assert!(gpu::active(),"GPU renderer unavailable");}''')
change(o,'            let mut dusk=poses.clone();','''            let mut dusk=poses.clone();
            let live=[poses[2].clone(),poses[3].clone(),poses[4].clone(),poses[5].clone()];
            render_png(&live,&[],&std::path::Path::new(&path).with_extension("gpu.png"));''')

change(o,'pub struct Painter {','pub struct Painter {\n    rig: gpu::Rig,')
change(o,'Ok(Painter { target,','Ok(Painter { rig:gpu::Rig(std::ptr::null_mut()), target,')
