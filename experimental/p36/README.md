# Highline P36 native camera experiment

P34.8 remains the default release. P35 remains a separate preview. This directory builds a separate P36 script and does not update the main script or install another camera plugin.

## Installed profile

Use Play Highline P36 Native.cmd after closing the previous game. The profile creates a new session from Reset Start on each run. It shares the existing shader cache. It requests first_person = on and a 95 degree horizontal on-foot field of view in that session only. F7 belongs to Larp. Use RB + D-pad Left to enable Highline. The physics display remains on RB + D-pad Down.

F1 while enabled switches between the engine camera and the P34.8 stabilized camera. Use the latter for the original viewmodel and airborne pitch flips. Toggling Highline off returns camera ownership to gameplay. Larp may stay in first person until F7. Use the original P34 launcher for the exact previous behavior.

## Compatibility

The local runtime is Larp City v1.3.1, commit 01a5913403c7, game build 1794606036, RhaiHook 0.1.0. Its settings expose first-person mode, F7 and on-foot FOV. Its camera-selector messages suggest an older implementation. No assumption that it contains the later view-state changes.

- [Larp PR 2767 merge](https://git.gano.duckdns.org/gano/larp/commit/55d0a172cf4cbce055bab60d29add08e7500755a) describes ownership checks and native view transitions. The upstream GitHub PR was unavailable during review.
- [NativeFirstPerson](https://github.com/0xAuro/NativeFirstPerson/blob/main/src/firstperson.rs) ports those transitions to VISE. This profile loads RhaiHook through DisplayFirst. It does not load VISE.
- [VI-FirstPerson](https://github.com/erfet/VI-FirstPerson/blob/main/src/main.cpp) uses a DXGI proxy, requested camera mode and FOV interception. Installing another selector on top of Larp is unnecessary.
- [VIper](https://github.com/viper-mods/mod-first-person-camera/blob/main/src/native_hooks.rs) implements View 4 and moves camera and aim frames relative to the head. A head-relative origin could inherit ragdoll jitter. No external hooks, addresses or assets were imported.

## Rendering limits

The native path does not hide the ped, draw synthetic arms, set actor rotation or create scripted cameras. A brief IK request during acquisition hands off to the existing measured wrist, web rendering and grip targets. Ragdoll remains physical. Camera access alone does not guarantee first-person mesh visibility, finger animation, grip tracking during ragdoll, or a stable horizon. HL36 diagnostics record camera offset and orientation, sampled wrist projection and pose requests. A projected wrist is not evidence of visible skin. Compare cast, hold, powered pull, swing and release manually. The included logs are P34.8 only.

## Local build

Run python experimental/p36/build_native.py from the repository root. It pins the input bundle, then generates build/p36-native/highline.rhai using the existing bundler. Run tests/bind.py in that output directory and use the usual offline Rhai harness with mockGame.rhai, tests/host.rhai and experimental/p36/test_native.rhai. The test checks ownership and input, not rendered output.

prepare_profile.py takes the original Swing root and a separate sibling profile root. It requires the locally installed runtime, a DisplayFirst loader compiled for the new root, the same RhaiHook binary and local audio dependencies. The profile has its own scripts, logs, launcher and data. The runtime, personal audio, saves and rollback archive stay local.
