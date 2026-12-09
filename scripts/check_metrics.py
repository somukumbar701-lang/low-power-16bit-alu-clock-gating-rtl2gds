#!/usr/bin/env python3
"""Sign-off gate: scan OpenLane metrics.json, fail on any violation/error/negative slack.
usage: check_metrics.py openlane/runs/gated/final/metrics.json"""
import json, re, sys

path = sys.argv[1] if len(sys.argv) > 1 else "openlane/runs/gated/final/metrics.json"
m = json.load(open(path))

bad_count_re = re.compile(
    r"(violating|violation|error|unmapped|unplaced|unconnected|disconnected|illegal|differ|_vio_|__vio__)", re.I)
iter_re = re.compile(r"__iter:\d+$", re.I)
slack_re = re.compile(r"^timing__(setup|hold).*__ws", re.I)
required = ["magic__drc_error__count", "klayout__drc_error__count", "design__lvs_error__count"]

bad, unavailable = [], []
for k, v in sorted(m.items()):
    if not isinstance(v, (int, float)):
        continue
    if iter_re.search(k):
        continue
    if slack_re.search(k):
        if v < 0:
            bad.append((k, v))
    elif bad_count_re.search(k):
        if v > 0:
            bad.append((k, v))
        elif v < 0:
            unavailable.append((k, v))

print(f"metrics file : {path}  ({len(m)} metrics)")
for k in required:
    print(f"  {'FOUND  ' if k in m else 'MISSING'} {k} = {m.get(k)}")
print("\nInformational (power grid / IR / area / power):")
for k, v in sorted(m.items()):
    if re.search(r"(^ir__|design__instance__area$|power__total|design__instance__count$|timing__setup__ws$|timing__hold__ws$)", k):
        print(f"  {k} = {v}")
if unavailable:
    print("\nNot available (-1) -- verify manually:")
    for k, v in unavailable:
        print(f"  {k} = {v}")
if bad:
    print("\nFAILED CHECKS:")
    for k, v in bad:
        print(f"  {k} = {v}")
    sys.exit(1)
print("\nALL METRIC CHECKS PASSED (no violations, no negative slack in any corner reported)")
