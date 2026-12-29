"""Local checks for the 4.0 release record. No writes, no network."""
import csv
import json
import re
from collections import Counter
from hashlib import sha256
from pathlib import Path
from urllib.parse import unquote
from zipfile import ZipFile

root = Path(__file__).resolve().parents[1]
qa = root / "qa/v4"
docs = root / "docs/v4"
def read(f):
    return f.read_text(encoding="utf-8-sig")
def require(test, reason):
    if not test:
        raise ValueError(reason)

# A script that exits without the QA end marker has failed, even at exit code 0.
def complete(f):
    s = read(f)
    require(s.count("QA_END PASS")==1 and not re.search("FAIL|SCRIPT ERROR|ERROR:|WARNING:", s), f)
    return s
for k in "tour training pairFinal final waveFinal sweep_full perfPaths benchA benchB full_hd marathon light windows/trial4 windows/v4 windows/verify windows/v2 windows/v3 windows/release_trial4 windows/release_v4 windows/release_verify windows/release_v2 windows/release_v3".split():
    complete(qa/(k+".log"))
require(len(set(re.findall(r"(?m)^STUDY (\d+) ", read(qa/"sweep_full.log"))))==12, "study coverage")
require("QA_END PASS" not in read(qa/"sweep.log"), "interrupted study was overwritten")
require("CHECKPOINTS 112 FAILURES 0" in read(qa/"check_replay.log"), "replay")
require("SOLVED 12 ERRORS 0" in read(qa/"check_campaign.log"), "trials")
require("BATTLES 291 RETRIES 17 ERRORS 0" in read(qa/"check_routes.log"), "routes")
for f in (root/"tests").rglob('*.gd'):
    for line in read(f).splitlines():
        require(not (re.search(r"res://qa/v[123]/",line) and re.search("WRITE|store_string|save_png",line)), f)
for f in ("trials.md","plans.csv"):
    require("qa\\v4\\"+f+" V4 results "+sha256((qa/f).read_bytes()).hexdigest() in read(qa/"legacy_check.log"), f)
manifest=json.loads(read(qa/'windows/binary.json'))
delta=json.loads(read(qa/'windows/release_compare.json'))
require([x["item"] for x in delta['comparison'] if x["changed"]]==["素材与许可.md"],"unexpected second-pass change")
require(delta["current"]==manifest["zip"],"rechecked archive")
require(manifest['zip'].lower() in read(docs/'旗舰开发报告.md').lower(),"report digest")
for filename in ["runs.jsonl","release_runs.jsonl"]:
    runs=[json.loads(line) for line in read(qa/"windows"/filename).splitlines() if line.strip()]
    require(len(runs)==5 and all(r["exit"]==0 and r["last"]=="QA_END PASS" and r['saveSame'] for r in runs),filename)
print("21 complete graphical logs, 12 scenarios, replay, routes, trial outputs")

data = read(qa/"check_tide4.log")
cases = re.findall(r"total #(\d+) reversed=(\d+)/(\d+)",data)
flips = re.findall(r"flip #(\d+) tick=(\d+) x=(-?\d+) sign=(-?1) alive=\[(\d+), (\d+)\] end=(\d+)",data)
require(len(cases)==5 and all(int(t)==60 and int(n)==sum(row[0]==i for row in flips) for i,n,t in cases),"tide totals")
require(len({r[:4] for r in flips})==len(flips)==55 and sum(a==b=="0" for *_,a,b,end in flips)==2,"split draws")
with (qa/"field/matchups.csv").open(encoding="utf8") as stream:
    samples=list(csv.DictReader(stream))
require(len({(r["preset"],r["commanding_team"],r["plan"]) for r in samples})==len(samples)==88,"command matrix")
rows=[x.split("|")[1:-1] for x in read(docs/"40项验收.md").splitlines() if re.match(r"^[|][A-D]\d\d ",x)]
codes=[s+str(i+1).zfill(2) for s,k in zip("ABCD",[10,12,10,8]) for i in range(k)]
require([r[0][:3] for r in rows]==codes and all(len(r)==6 and all(q.strip() for q in r) for r in rows),"40 acceptance rows")
counts=Counter(r[1] for r in rows)
require(counts=={"已完成":34,"部分完成":5,"经论证调整":1},"acceptance count")
page=read(docs/"开发报告与验收.html")
require(re.findall('<tr id="([A-D][0-9][0-9])">',page)==codes,"reader rows")
require(not re.search(r"<video|__TIDE__|__DATA__|\[\[(TIDE|LAB|DUO|ROSTER)\]\]",page),"unexpanded reader")
print(counts,"300 trials, 53 wins and 2 draws, 88 command samples")
for folder in [docs,qa/"stage",qa/"audit",qa/"windows",qa/"roles",qa/"aesthetic",qa/"field"]:
    for f in folder.iterdir():
        if f.suffix not in (".md",".html"):continue
        rx=r"\]\(([^)]+)\)" if f.suffix==".md" else '<(?:img|link|a) [^>]*?(?:src|href)="([^"#]+)"'
        for uri in re.findall(rx,read(f)):
            if uri.startswith(("http","data:","#")):continue
            obj=(f.parent/unquote(uri.split("#")[0])).resolve()
            require(obj.is_relative_to(root) and obj.is_file() and obj.suffix.lower() not in (".mov",".avi",".mp4",".webm",".mkv"),obj)
print("Report links and archive boundaries OK")
game=root/"build/像素战争模拟器-4.0.0-Windows.zip"
if game.is_file():
    require(manifest["zip"].lower()==sha256(game.read_bytes()).hexdigest(),"Windows zip")
    with ZipFile(game) as z:
        require(len(z.namelist())==len(manifest["files"])==6 and z.testzip() is None,"Windows archive")
        for rec in manifest["files"]:
            p=game.stem+"/"+Path(rec["name"].replace("\\","/")).as_posix()
            require(sha256(z.read(p)).hexdigest()==rec["sha256"].lower(),p)
            if p.endswith(".md"):
                for x in re.findall(r"\]\(([^)]+)\)",z.read(p).decode("utf-8-sig")):
                    if not x.startswith(("http","#")):require(game.stem+"/"+unquote(x) in z.namelist(),x)
    print("Local Windows ZIP and 6 files matched")
else:
    print("Optional Windows ZIP not present, checked the release records only")
