# P32 carrier gameplay

December 19, 2026, local time 20:15:41.145 through 20:33:12.451. The player reported poor performance and degraded swing physics despite improved posture. The compressed text contains 2606 chronological Highline and related runtime records. Installation paths are redacted.

## Carrier

- 3 object requests with a validated runtime context
- 75 attached HUD records, including 0 reporting ragdoll
- Animation status across attached records was active on 0, inactive on 74 and failed on 1

HUD records are emitted on state changes and at intervals. Counts do not measure time spent in a state.

## Script timings

HLPerf1 sampled synchronous script time across the whole session, including other modes. These values exclude rendering and do not measure FPS.

| Web state | Samples | Median ms | p95 ms |
| --- | ---: | ---: | ---: |
| Detached | 4638 | 1.175 | 1.705 |
| Powered | 1380 | 2.458 | 3.337 |
| Passive | 1282 | 2.341 | 3.183 |

## SHA-256

- Decompressed log `657c1d00043c525f165c2a7b67cf9e81025517397b738ee5694f6c2c06779a38`
- Installed scripts/highline.rhai `2ade26d7c378a75e5579c460634eb1375956d91fe5c9b339f9561a470a618667`
- Installed RhaiHook.asi `5f91916cda17e9aa003cc4f3d8c0ed2153cfcb767b58a606f6c605419651c040`
