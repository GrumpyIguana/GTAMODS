let c=swingSettings();
for z in [-51.0,0.0,17.0,18.0,46.31,50.95] {
    let v=trimRise(vec3(-26.65,-59.76,z),c);
    if v.x!= -26.65 || v.y!= -59.76 || (z<=18.0 && v.z!=z) ||
        (z>18.0 && (v.z<28.0 || v.z>30.0)) {throw v;}
}
"rise ok"
