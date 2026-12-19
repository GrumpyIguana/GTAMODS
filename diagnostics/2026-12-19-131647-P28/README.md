# Highline 4.4-L5-P28
December 19, 2026. This snapshot covers the P28 start at 13:16:47.238 through 13:21:24.975 local time (UTC-8). Display records run through 2026-12-19T21:21:47.396825Z. The first display window can straddle reload. The prior script's final flush is excluded.

- 1361 buffered samples, 658 attached and 556 attached with ragdoll reported. Samples include transitions and are not counts of rendered frames.
- 26 attachments, 26 detachments and 23 pull summaries.
- 142 observed input transitions and 60 frame timing windows.
- Script SHA-256 44da83679aa7b227005a188142e510feec25a67c91eb28669c9da3a529265c5b
- Installed renderer SHA-256 7f0525d3d357cb08fedd1fe1fe459d4712e95e759fb552ebf98538da01819f04

[Mode breakdown](modes.csv) groups samples by selection. F4 selects P27, which is also the startup default. F5 selects the P28 trial. [Launches and recovery](launches.txt) lists mode requests, takeoff observations and fallbacks. Compare measuredV against priorCmd using priorMode and priorOwner. The brace flag records a prevention request. ControlPose is a target and observedTask is inferred from native flags. Neither confirms a particular animation clip.

[Traversal events](traversal.txt) and [input transitions](input-edges.csv) provide a quick index. [Raw filtered batches](events.txt.gz) include HL28 and HLPerf1. [Movement CSV](movement.csv.gz) expands vectors. Empty fields indicate unavailable measurements. The seconds column is the monotonic capture time. Batch timestamps show when the script flushed. Button bits are RT 1, A 2 and LT 4. Input transitions use consecutive samples and exclude the unknown initial state.

[Display records](display-utc.txt.gz), [frame pacing](frames.csv) and [script timings](timings.json) cover separate clocks. See [P27 investigation](../P27-investigation.md) for telemetry definitions and limitations. Angular requests are commands, not verification of visual results.
