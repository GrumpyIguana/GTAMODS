# Highline | GTAMODS

Web traversal for an offline, single-player Swing profile. **Highline 4.4-L5-P31** is the installed build. The [ready-to-use script](scripts/highline.rhai) is built from [traversal](traversal). The [v49 experiment](experimental/v49) is separate.

## Play

Use your existing compatible setup (game build 1794606036, Highline's RhaiHook 0.1.0 with the Silk renderer). Back up your script outside the scripts directory. With the game closed, put only `scripts/highline.rhai` in `mods/RhaiHook/scripts`. Keep the existing display loader and launcher. No game files or saves are included.

P31 adds the F2 carrier experiment from F4 while detached. Wait for carrier ready before attaching. Insert toggles native clips. F4 exits and hands velocity back. The carrier uses the existing solver. It requires the matching plugin and Xbox build 1.0.2.1.

P30 adds an offline F11 clip preview. Enter plays the selected clip, Page Up and Page Down cycle, R changes rate, L switches looping and End stops. Home enables phase selection only after stationary and moving-air samples show advancing clip time. Preview rows 1 through 5 cover freefall, pull, swing, release and hang. No animation is considered visually verified by timing alone.

Use RB + D-pad Left or F6 to toggle Highline. The ON and OFF commands beside the Swing launcher also work while the game is running. Fresh penthouse launches check for a street-level landing near the towers. Script reloads keep your current position. See the [P29 gameplay diagnostics](diagnostics/2026-12-19-160634-P29/) and [airborne controller notes](diagnostics/P27-investigation.md).

| Action | Xbox | Keyboard |
| --- | --- | --- |
| P29 procedural stance trial | | F3 |
| P27 baseline (default) | | F4 |
| P28 experimental ragdoll prevention and pose blending | | F5 |
| Solar Shot | Tap RB or hold up to 2 seconds and release | F10 switches to the previous hand cannon and back |
| Toggle airborne arm pose | RB + D-pad Right | F8 |
| Toggle Highline | RB + D-pad Left | F6 |
| Attach and hold | RT | Space |
| Reel toward the hit | Hold A with RT | Hold Shift with Space |
| Swing | Release A, keep RT held | Release Shift, keep Space held |
| Detach | Release RT | Release Space |
| Steer relative to the camera | Left stick | WASD |
| Dive | LB | C |
| Debug overlay | RB + D-pad Down | F7 |

For a first swing, pick a high solid ledge, move sideways, then pull briefly. Hold A to wind in the cable at up to 18 m/s with 40 m/s² acceleration and a 2 m minimum length. The same pendulum solver runs throughout. GTA handles collisions. Release A to lock the rope length and swing.

## Rebuild

Run from the repository root using Python 3.11 or later.

```sh
python build.py --check
python build.py --experimental
```

The first command checks that `build/4.4-L5-P31/highline.rhai` matches the tracked script byte for byte. The second writes `build/v49/assisted.rhai`. Neither command installs files or launches the game.

**Experimental v49** adds passive slack take-up, bounded redirection, radial braking, wrist targeting and movement diagnostics. It omits the terrace startup. The unassisted settings remain available in the intermediate v49 script. Ground launches can stall or tumble. Wall recovery and hand alignment vary. The experimental output has passed script checks. Live trials used an instrumented test driver. Development is paused.

## Tests

The build check needs only Python. For the mocked engine tests, install Node.js and set `RHAI_HARNESS` to the local directory with the matching Rhai playground `pg.js`, `pg.wasm` and a copy of [test.cjs](tools/test.cjs). The adapter depends on that bundle's internal layout. These external runtime files are excluded. Optional `HIGHLINE_SDK` points to your local ViceHook `natives.h` for a binding audit.

```sh
python build.py --check --test
python build.py --experimental --test
```

The suites cover physics, contacts, targeting, controller handoff and chaining. The assisted checks cover A release at 30, 60, 120 and 144 simulated FPS and the arm turn limit. These tests do not measure game performance.

## Native components

- Hellfire embeds all four CC0 textures at compile time. Install Python and Pillow before building. Set `hellfire:false` in `traversal/settings.rhai` and rebuild for the S1 visuals.
- [Rust hook](src) and [Silk renderer](src/silk.rs) require the Windows x64 MSVC toolchain and the Rust version in Cargo.toml. Run `cargo build --release --locked` and `cargo test --locked` in the repository root. The example scripts under tests/fixtures are for upstream tests only.
- [DisplayFirst](display) is a separate Windows loader. Its source contains the original D drive profile path. Review that path and the Visual Studio path in build-display.cmd before compiling from that directory.
- [Solver](traversal/solver.rhai), [engine adapter](traversal/adapter.rhai), [surface queries](traversal/queries.rhai) and [grip](traversal/grip.rhai) are separate modules. Edit the modules and rebuild before copying a script.

The modified [RhaiHook](https://github.com/itimoreo/rhaihook) source retains its [GPL license](LICENSE) and [third-party notices](NOTICE.md). The Highline changes include the Silk renderer and scripting integration. Test fixture paths have been adjusted for this repository.
