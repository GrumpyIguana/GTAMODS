# Highline 4.4-L5-P27
December 19, 2026. This snapshot covers the P27 start at 12:58:52.907 through 13:05:40.027 local time (UTC-8). Display records run through 2026-12-19T21:05:38.268676Z. The first display window can straddle reload. The prior script's final flush is excluded.

- 2187 buffered samples, 957 attached and 881 attached with ragdoll reported. Samples include transitions and are not counts of rendered frames.
- 49 attachments, 49 detachments and 42 pull summaries.
- 258 observed input transitions and 81 frame timing windows.
- Script SHA-256 f84560546c5217b42cc24325995f495218e596975d3c1d71cbbf28ed399f5d63
- Installed renderer SHA-256 7f0525d3d357cb08fedd1fe1fe459d4712e95e759fb552ebf98538da01819f04

[Traversal events](traversal.txt) and [input transitions](input-edges.csv) provide a quick index. [Raw filtered batches](events.txt.gz) include HL27 and HLPerf1. [Movement CSV](movement.csv.gz) expands vectors. Empty fields indicate unavailable measurements. The seconds column is the monotonic capture time. Batch timestamps show when the script flushed. Button bits are RT 1, A 2 and LT 4. Input transitions use consecutive samples and exclude the unknown initial state.

[Display records](display-utc.txt.gz), [frame pacing](frames.csv) and [script timings](timings.json) cover separate clocks. See [P27 investigation](../P27-investigation.md) for telemetry definitions and limitations. Angular requests are commands, not verification of visual results.
