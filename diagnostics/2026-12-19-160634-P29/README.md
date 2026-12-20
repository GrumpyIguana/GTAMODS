# Highline 4.4-L5-P29
December 19, 2026. This snapshot covers the P29 start at 16:06:34.420 through 16:17:41.130 local time (UTC-8). Display records run through 2026-12-20T00:17:40.242711Z. The first display window can include time before script startup.

- 4339 buffered samples, 2050 attached and 1892 attached with ragdoll reported. Samples include transitions and are not counts of rendered frames.
- 113 attachments, 112 detachments and 92 pull summaries.
- 575 observed input transitions and 132 frame timing windows.
- Script SHA-256 8c8657afc8fbcf20f62fdbc70e86e444cd71603412a8fff55ee67faefca0b300
- Installed renderer SHA-256 7f0525d3d357cb08fedd1fe1fe459d4712e95e759fb552ebf98538da01819f04

[Stance counts](stances.csv) include 2160 samples with F3 selected. Inactive means the procedural trial was not selected. The P29 build can run any of the three modes.

[Mode breakdown](modes.csv) groups samples by selection. F3 selects the P29 procedural stance trial. F4 selects P27, which is also the startup default. F5 selects the P28 trial. [Launches and recovery](launches.txt) lists mode requests, takeoff observations and fallbacks. Compare measuredV against priorCmd using priorMode and priorOwner. The brace flag records a prevention request. ControlPose is a target and observedTask is inferred from native flags. Neither confirms a particular animation clip.

[Button samples](input-samples.csv) preserve every recorded RT, A and LT state with trigger pressure. [Input events](input-events.txt) include the explicit mode and web commands. The engine combines equivalent keyboard and controller actions for RT and A. Individual stick axes were not logged by this build.

[Traversal events](traversal.txt) and [input transitions](input-edges.csv) provide a quick index. [Raw filtered batches](events.txt.gz) include HL29 and HLPerf1. [Movement CSV](movement.csv.gz) expands vectors. Empty fields indicate unavailable measurements. The seconds column is the monotonic capture time. Batch timestamps show when the script flushed. Button bits are RT 1, A 2 and LT 4. Input transitions use consecutive samples and exclude the unknown initial state.

[Display records](display-utc.txt.gz), [frame pacing](frames.csv) and [script timings](timings.json) cover separate clocks. See [P27 investigation](../P27-investigation.md) for telemetry definitions and limitations. Angular requests are commands, not verification of visual results.
