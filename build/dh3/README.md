# DH3 Highline animated traversal

Apply this overlay to a separate checkout of 140efb1a. Copy src, traversal and display over the matching root folders. This includes the DH2-specific sources and uses the unchanged root dynamics. Run python traversal/build.py and build the release plugin and display loader. Substitute the local profile, cache and Dreddsy game paths for the placeholders before compiling DisplayFirst and installing the launcher. The game, patched archives, audio, runtime and save data stay local.

The installed animation slot names target dreddsy/GTA-6-Webshooters 1.0.5. Its carrier, ray sweep, pose and streaming lifecycle informed this independent Rhai implementation. Only Highline drives movement. See https://github.com/dreddsy/GTA-6-Webshooters.

Set RHAI_HARNESS to the directory with pg.js, pg.wasm and test.cjs. From the overlaid root run python traversal/tests/dh3.py diagnostics/dh2/2026-12-21-011637.log.gz. Results use the recorded impact vector and mocked native responses. Actual playback, collision coverage and frame cost still require in-game evaluation.
