"""Summarize per-battle frame intervals without claiming a pooled percentile."""
from pathlib import Path
import re
import statistics
import argparse
parser=argparse.ArgumentParser(description=__doc__)
parser.add_argument('log', type=Path, nargs='?', default= Path(__file__).resolve().parents[1] / "qa/v4/marathon.log")
log=parser.parse_args().log
src = log.read_text(encoding="utf-8")
rows = [dict((k,float(v)) for k,v in re.findall(r"(\w+)=([\d.]+)",line)) for line in src.splitlines() if line.startswith("round=")]
assert len(rows) == src.count("PASS soak ") and "QA_END PASS" in src and "FAIL" not in src
assert [r['round'] for r in rows] == list(range(len(rows)))
for label, group in [('All', rows), ('1000', [r for r in rows if r['case']==3])]:
 print(label, 'rounds', len(group), 'frames', int(sum(r['frames'] for r in group)))
 for key in ('p95','p99','worst'):
  a = [r[key] for r in group]
  print(key, min(a), round(statistics.median(a),3), max(a))
 for key in ('over25','over33'):
  print(key, int(sum(r[key] for r in group)))
print("maps via presets",sorted(set(int(r['case']) for r in rows)))
vram=[float(v) for v in re.findall(r'VRAM=([\d.]+)MiB',src)]
print("vram first peak last",vram[0],max(vram),vram[-1])
print("last t",re.findall(r"t=([\d.]+)s",src)[-1])
