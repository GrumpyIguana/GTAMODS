"""python timings.py RhaiHook.log (also accepts filtered events.txt.gz)."""
import gzip
import json
import math
import re
import statistics
import sys
from collections import defaultdict

FIELDS = "tick integration movement_natives floor_and_target controls silk pose camera hud".split()
COUNTS = "steer_edges active_zeroes stick_source_changes lt_gaps digital_lt_starts lt_edges pose_edges tumble_frames linked_frames rapid_linked_reversals".split()
GROUPS = "A_disabled B_detached C_attached D_reeling E_passive F_camera_off G_pose_off".split()


def stats(values):
    v = sorted(values)
    return dict(n=len(v), median=statistics.median(v), p95=v[math.ceil(.95*len(v))-1],
                p99=v[math.ceil(.99*len(v))-1], maximum=v[-1])


def summarize(lines):
    buckets = {name: defaultdict(list) for name in GROUPS}
    totals = [0]*len(COUNTS)
    dropped = 0
    logs = []
    for line in lines:
        match = re.search(r"HLPerf1 (\d+) (\d+) (\[.*?\]) (\[\[.*\]\])", line)
        if not match:
            continue
        cost, lost, counts, rows = match.groups()
        if int(cost):
            logs.append(int(cost))
        dropped += int(lost)
        for i, value in enumerate(json.loads(counts)):
            totals[i] += value
        for state, flags, *row in json.loads(rows):
            groups = [state]
            if state in (3,4):
                groups.append(2)
                if flags & 1:
                    groups.append(5)
                if flags & 2:
                    groups.append(6)
            for i in groups:
                for key, value in zip(FIELDS,row):
                    buckets[GROUPS[i]][key].append(value)
    return dict(units="microseconds", dropped_us=dropped, counts=dict(zip(COUNTS,totals)),
                previous_log_write=stats(logs) if logs else None,
                timings={g:{k:stats(v) for k,v in cols.items()} for g,cols in buckets.items()})


if __name__ == "__main__":
    reader = gzip.open if sys.argv[1].endswith(".gz") else open
    with reader(sys.argv[1], "rt", errors="replace") as f:
        print(json.dumps(summarize(f), indent=2))
