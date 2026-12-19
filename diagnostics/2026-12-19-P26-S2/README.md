# P26 stabilization
Filtered Highline session events use local time (UTC-8). Display windows use UTC and include the pre-reload period. Reload markers separate the three builds. A display window can span multiple states.

P25 had 132 same-web steering reversals under 50 ms and two at exactly 50 ms. The archived 32 overlapping windows averaged 43.82 FPS with a 161.1 ms worst frame. There were 118 ragdoll samples out of 123, 335 steering and 237 LT messages. These counts do not establish causality. P25 did not time script phases.

S1 showed 41 steering edges with 52 active zero samples and one channel change in one batch. S2 bridges short zero bursts with decay and adds a counter for same-web reversals under 50 ms of simulation time.

Run python traversal/timings.py on RhaiHook.log or a filtered .gz. The JSON files separate S1 and S2 by counter schema. Empty groups have no observations. Each row samples one tick in seven by default. F and G are attached subsets by configuration. Inactive sections contribute zero. Script tick excludes profiler output. Logging measures the preceding batch write. Native timing covers root reads and movement writes. Query timing covers floor and anchor scans. Camera includes its own boom casts. Silk and HUD measure submission, not GPU time. Percentiles use nearest rank. Counts and dropped time cover completed batches only.

Use script-data/highline.json alongside the existing switchId and mode. Change profileId to a new number for each update. Optional booleans are customCamera, cameraSmoothing, controlledSwingPose, inputSmoothing, performanceLogging and diagnosticMode. Detailed mode expires after 60 seconds. F8 toggles pose. The physical body retains native ragdoll and leg dynamics. No verified active ragdoll or lower-body animation binding was used.
