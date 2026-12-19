# Highline swing telemetry | 18 December 2026

Local time from 22:12:07.955 through 22:47:11.903 PST. The session was still open at capture.

|Build|Events|Attachments|Completed pulls|Motion samples|
|---|---:|---:|---:|---:|
|P21|1418|34|33|151|
|P22|2755|54|57|257|
|P23|2127|45|39|175|
|P24|4033|72|67|396|
|P25|1146|34|31|123|

Each events file contains the original Highline entries from RhaiHook.log in order. Web and pull IDs in the CSVs follow session order across reloads. Empty fields mean no value was logged. An unfinished attempt may have events without a summary.

The swings table pairs attachment and release records. Duration is derived from the timestamps. The pulls table pairs A presses and recorded summaries. Samples are periodic reports from the winch, so gaps can include passive swings. Positions and velocities use world axes. Speeds are in m/s and lengths in meters.

Frame timing covers renderer reporting windows overlapping a web attachment. Web IDs are approximate matches using the window end, frame count and reported FPS. Windows can include detached play. These are aggregate timings from the display log, not individual frame measurements.

Installed P25 script SHA-256 at capture is `9832b3d3a17d135c46aa07c50f461cf9b6c1a207dde5c8b0c7a87aa5313082ae`.
