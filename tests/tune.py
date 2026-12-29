"""Round-trip the shared tuning sheet. Default is read-only. Requires Python 3.10+."""
import argparse
import csv
import json
import math
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
SOURCE = ['sim/battle.gd','game/catalog.gd','roles/army.gd']
SHEET = ROOT / 'art/v4/units.csv'
STATS = ['ability','name','cost','hp','damage','speed','reach','interval','skill','desc']
EXTRA = ['radius','swing','mass','sizes','bios','tales']
FIELDS = ['id'] + STATS + EXTRA
RANGES = dict(cost=(1,99999),hp=(1,99999),damage=(1,99999),speed=(.01,10),reach=(.1,40),
              interval=(.1,60),radius=(.2,.82),swing=(.1,3),mass=(.1,10),sizes=(.4,1.8))
QUOTED = r'"(?:[^"\\]|\\.)*"'
ENTRY = re.compile(r'"([a-z_]+)":(Skill\.\w+|'+QUOTED+r'|[0-9.]+)')
def block(src,label):
    rx=r'(?m)^const '+label+r'\s*:?=\s*\[(.*?)\]'
    found=re.search(rx,src,re.S)
    if not found:raise ValueError('table not found '+label)
    return found

def read_code():
    return {n:(ROOT/n).read_text(encoding='utf8') for n in SOURCE}

def extract(src):
    main=src[SOURCE[0]]
    rows=[]
    for item in re.finditer(r'\{(.*?)\}',block(main,'TYPES')[1],re.S):
        d=dict(id=str(len(rows)))
        for k,v in ENTRY.findall(item[1]):
            d[k]=json.loads(v) if v.startswith('"') else v.removeprefix('Skill.')
        if set(d)!=set(['id']+STATS): raise ValueError('unmapped stat in unit '+d['id'])
        rows.append(d)
    if not rows:raise ValueError('empty roster')
    for label in EXTRA:
        group=1 if label in ['bios','tales'] else 2 if label=='sizes' else 0
        tokens=re.findall(QUOTED if group==1 else r'[0-9.]+',block(src[SOURCE[group]],label.upper())[1])
        for row,tok in zip(rows,tokens,strict=True):
            row[label]=json.loads(tok) if group==1 else tok
    return rows

def validate(src,rows):
    skills=re.findall('[A-Z_]+',src[SOURCE[0]].split('enum Skill {')[1].split('}')[0])
    count=len(extract(src))
    if len(rows)!=count:raise ValueError('row count must match the model bank')
    for n,row in enumerate(rows):
        if row['id']!=str(n):raise ValueError('row order must match stable unit IDs')
        if row['ability'] not in skills:raise ValueError('unregistered ability')
        if set(row)!=set(FIELDS):raise ValueError('unexpected columns')
        for k,txt in row.items():
            if not txt or any(c in txt for c in '\r\n[]{}$\\'):raise ValueError(f'{n} invalid text {k}')
            if k not in RANGES:continue
            lo,hi=RANGES[k]
            if not re.fullmatch(r'(?:[0-9]+(?:\.[0-9]*)?|\.[0-9]+)',txt):raise ValueError('bad number')
            if k in ('cost','hp','damage') and not txt.isdigit():raise ValueError('expected integer')
            value=float(txt)
            if not math.isfinite(value) or not lo<=value<=hi:raise ValueError(f'{n} {k} outside {lo}..{hi}')
    if len(set(r['name'] for r in rows))!=count:raise ValueError('duplicate name')

def literal(data):
    return json.dumps(data,ensure_ascii=False,separators=(',',':'))

def compile_rows(src,rows):
    validate(src,rows)
    src=src.copy()
    def replace(path,key,render):
        initial=src[path]
        m=block(initial,key)
        src[path]=initial[:m.start(1)]+render(m[1])+initial[m.end(1):]
    def stats(body):
        it=iter(rows)
        def fill(entry):
            row=next(it)
            def field(m):
                k=m[1]
                val=row[k]
                value=literal(val) if k in ('name','skill','desc') else ('Skill.'+val if k=='ability' else val)
                return '"'+k+'":'+value
            return ENTRY.sub(field,entry[0])
        return re.sub(r'\{(.*?)\}',fill,body,flags=re.S)
    replace(SOURCE[0],'TYPES',stats)
    for label in EXTRA:
        group=1 if label in ['bios','tales'] else 2 if label=='sizes' else 0
        tokens=iter(literal(d[label]) if group==1 else d[label] for d in rows)
        def mapped(body):
            return re.sub(QUOTED if group==1 else r'[0-9.]+',lambda m:next(tokens),body)
        replace(SOURCE[group],label.upper(),mapped)
    if extract(src)!=rows:raise ValueError('roundtrip failure')
    return src

def guard_tests(src,rows):
    for k,v in [('radius','1.2'),('mass','0'),('interval','nan'),('speed','-1'),
                ('ability','UNSET'),('hp','5.0'),('id','1'),('name',rows[1]['name'])]:
        try:validate(src,[dict(rows[0],**{k:v})]+rows[1:])
        except ValueError:pass
        else:raise RuntimeError('guard failed '+k)
    changed=[dict(rows[0],hp='179',mass='1.22',swing='.72',sizes='1.05',bios='换防',ability='PIKE')]+rows[1:]
    out=compile_rows(src,changed)
    if not all(out[f]!=src[f] for f in SOURCE):raise ValueError('cross-file propagation failed')
    print('8 invalid edits rejected, 6 changed fields round-trip through all 3 files in memory')

if __name__=='__main__':
    p=argparse.ArgumentParser(description=__doc__)
    group=p.add_mutually_exclusive_group()
    group.add_argument('--snapshot',type=Path,help='create a NEW tuning sheet from this project')
    group.add_argument('--emit',type=Path,help='write the three generated scripts into a NEW staging directory')
    group.add_argument('--check',action='store_true',help='verify that the current scripts match the tuning sheet')
    p.add_argument('--sheet',type=Path,default=SHEET)
    args=p.parse_args()
    src=read_code()
    if args.snapshot:
        rows=extract(src)
        validate(src,rows)
        with args.snapshot.open('x',encoding='utf-8-sig',newline='') as f:
            w=csv.DictWriter(f,fieldnames=FIELDS)
            w.writeheader()
            w.writerows(rows)
    else:
        with args.sheet.open('r',encoding='utf-8-sig',newline='') as f:
            rows=list(csv.DictReader(f))
        output=compile_rows(src,rows)
        if args.emit:
            args.emit.mkdir(parents=True,exist_ok=False)
            for k,data in output.items():
                path=args.emit/k
                path.parent.mkdir(exist_ok=True)
                path.write_text(data,'utf8',newline='\n')
        else:
            if output!=src:raise SystemExit('Stale sheet or scripts')
            guard_tests(src,rows)
            print(f'{len(rows)} unit rows, {len(rows)*len(STATS+EXTRA)} properties, generated tables match')
