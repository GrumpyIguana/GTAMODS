# Highline | GTAMODS

Web traversal for an offline, single-player Swing profile. **Highline 4.4-L2b** is the installed build. The [ready-to-use script](scripts/highline.rhai) is built from [traversal](traversal). The [v49 experiment](experimental/v49) is separate.

## Play

Use your existing compatible setup (game build 1794606036, Highline's RhaiHook 0.1.0 with the Silk renderer). Back up your script outside the scripts directory. With the game closed, put only `scripts/highline.rhai` in `mods/RhaiHook/scripts`. Keep the existing display loader and launcher. No game files or saves are included.

Live development mode skips penthouse relocation. [Gameplay log for 4.4-L1](diagnostics/2026-12-18-4.4-L1.txt) includes only traversal events. Each HL44 summary reports requested velocity, displacement and collision checks. A blank airAt means no airborne transition was recorded during the pull.

| Action | Xbox | Keyboard |
| --- | --- | --- |
| Toggle Highline | RB + D-pad Left | F6 |
| Attach and hold | RT | Space |
| Reel toward the hit | Hold A with RT | Hold Shift with Space |
| Swing | Release A, keep RT held | Release Shift, keep Space held |
| Detach | Release RT | Release Space |
| Steer | Left stick | WASD |
| Dive | LB | C |
| Debug overlay | RB + D-pad Down | F7 |

For a first swing, pick a high solid ledge, move sideways, then pull briefly. Hold A to reel toward the original hit at up to 8 m/s. Holding RT suppresses jump and sprint. L2b uses a velocity command and adds force toward the anchor when movement falls behind. GTA handles collisions. Set customCollisionPrevention to true in traversal/settings.rhai to restore custom handling before rebuilding. Release A to lock the rope length and swing.

## Rebuild

Run from the repository root using Python 3.11 or later.

```sh
python build.py --check
python build.py --experimental
```

The first command checks that `build/4.4-L2b/highline.rhai` matches the tracked script byte for byte. The second writes `build/v49/assisted.rhai`. Neither command installs files or launches the game.

**Experimental v49** adds passive slack take-up, bounded redirection, radial braking, wrist targeting and movement diagnostics. It omits the terrace startup. The unassisted settings remain available in the intermediate v49 script. Ground launches can stall or tumble. Wall recovery and hand alignment vary. The experimental output has passed script checks. Live trials used an instrumented test driver. Development is paused.

## Tests

The build check needs only Python. For the mocked engine tests, install Node.js and set `RHAI_HARNESS` to the local directory with the matching Rhai playground `pg.js`, `pg.wasm` and a copy of [test.cjs](tools/test.cjs). The adapter depends on that bundle's internal layout. These external runtime files are excluded. Optional `HIGHLINE_SDK` points to your local ViceHook `natives.h` for a binding audit.

```sh
python build.py --check --test
python build.py --experimental --test
```

The suites cover physics, contacts, targeting, controller handoff and chaining. The assisted checks cover A release at 30, 60, 120 and 144 simulated FPS and the arm turn limit. These tests do not measure game performance.

## Native components

- [Rust hook](src) and [Silk renderer](src/silk.rs) require the Windows x64 MSVC toolchain and the Rust version in Cargo.toml. Run `cargo build --release --locked` and `cargo test --locked` in the repository root. The example scripts under tests/fixtures are for upstream tests only.
- [DisplayFirst](display) is a separate Windows loader. Its source contains the original D drive profile path. Review that path and the Visual Studio path in build-display.cmd before compiling from that directory.
- [Solver](traversal/solver.rhai), [engine adapter](traversal/adapter.rhai), [surface queries](traversal/queries.rhai) and [grip](traversal/grip.rhai) are separate modules. Edit the modules and rebuild before copying a script.

The modified [RhaiHook](https://github.com/itimoreo/rhaihook) source retains its [GPL license](LICENSE) and [third-party notices](NOTICE.md). The Highline changes include the Silk renderer and scripting integration. Test fixture paths have been adjusted for this repository.
