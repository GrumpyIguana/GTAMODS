//! Compiles `src/guard.c`: the one call of the game's code that has to catch
//! a fault (Rust has no `__try`).

fn main() {
    println!("cargo:rerun-if-changed=assets/hellfire");
    println!("cargo:rerun-if-changed=tools/hellfire.py");
    let pack=std::process::Command::new("python").arg("tools/hellfire.py")
        .arg(std::env::var_os("OUT_DIR").unwrap()).status().expect("Python with Pillow required");
    assert!(pack.success(),"Hellfire asset packing failed");
    println!("cargo:rerun-if-changed=src/guard.c");
    println!("cargo:rerun-if-changed=src/carrier.c");
    cc::Build::new().file("src/carrier.c").file("src/guard.c").warnings(true).compile("rhaihook_guard");
}
