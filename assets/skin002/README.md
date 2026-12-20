# P34.2 hand material

The packed skin channels use Katsukagi's [Skin Human 002](https://3dtextures.me/2019/01/24/skin-human-002/) under the publisher's [CC0 terms](https://3dtextures.me/about/). The fabric channel is an original periodic weave. No GTA textures or character models are included.

The Rust renderer embeds skin.tile. To regenerate it, put the COLOR, NRM, SPEC and OCC PNGs from the [public folder](https://drive.google.com/drive/folders/1JavE9MwRR7WRK90hORLWMNHJUS4B6Vps) here with their original names and run `python tools/skin002.py` from the repository root with Pillow installed. Each 256 x 256 texel stores RGB, normal XY, derived roughness, AO and fabric as eight unsigned bytes. The publisher's OCC map is uniform at 254. Geometric finger and cuff shading supplies local contact darkening.

P34.2 changes the Rust overlay only. Keep the P34.1 script. Set P34_HAND_SAMPLE to a writable absolute PNG path and run `cargo test --release --lib p34_glove_paint -- --nocapture` for the four-pose render, night render and two-hand CPU timing. The test measures the hand pass only, excluding GTA, Direct2D presentation, web rendering and frame generation.
