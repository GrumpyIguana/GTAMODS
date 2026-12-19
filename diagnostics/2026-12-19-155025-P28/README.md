# Highline 4.4-L5-P28
December 19, 2026. This snapshot covers the P28 start at 15:50:25.415 through 15:54:05.655 local time (UTC-8). Display records run through 2026-12-19T23:54:07.014909Z. The first display window can include time before script startup.

- 1195 buffered samples, 563 attached and 453 attached with ragdoll reported. Samples include transitions and are not counts of rendered frames.
- 33 attachments, 33 detachments and 23 pull summaries.
- 146 observed input transitions and 44 frame timing windows.
- Script SHA-256 44da83679aa7b227005a188142e510feec25a67c91eb28669c9da3a529265c5b
- Installed renderer SHA-256 7f0525d3d357cb08fedd1fe1fe459d4712e95e759fb552ebf98538da01819f04

[Mode breakdown](modes.csv) groups samples by selection. F4 selects P27, which is also the startup default. F5 selects the P28 trial. [Launches and recovery](launches.txt) lists mode requests, takeoff observations and fallbacks. Compare measuredV against priorCmd using priorMode and priorOwner. The brace flag records a prevention request. ControlPose is a target and observedTask is inferred from native flags. Neither confirms a particular animation clip.

[Button samples](input-samples.csv) preserve every recorded RT, A and LT state with trigger pressure. [Input events](input-events.txt) include the explicit mode and web commands. The engine combines equivalent keyboard and controller actions for RT and A. Individual stick axes were not logged by this build.

[Traversal events](traversal.txt) and [input transitions](input-edges.csv) provide a quick index. [Raw filtered batches](events.txt.gz) include HL28 and HLPerf1. [Movement CSV](movement.csv.gz) expands vectors. Empty fields indicate unavailable measurements. The seconds column is the monotonic capture time. Batch timestamps show when the script flushed. Button bits are RT 1, A 2 and LT 4. Input transitions use consecutive samples and exclude the unknown initial state.

[Display records](display-utc.txt.gz), [frame pacing](frames.csv) and [script timings](timings.json) cover separate clocks. See [P27 investigation](../P27-investigation.md) for telemetry definitions and limitations. Angular requests are commands, not verification of visual results.
