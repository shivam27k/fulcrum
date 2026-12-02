"""Builds lib/data/exercise_text.g.dart from docs/EXERCISES.md. Run from the repo root."""
import json
import re

t = open('docs/EXERCISES.md', encoding='utf8').read()
t = t[t.index('Lower body\n'):]
cats = ['Lower body', 'Push', 'Pull', 'Arms', 'Core', 'Conditioning']
cat, out, cur = '', [], None
for l in t.split('\n'):
    if l.strip() in cats:
        cat = l.strip()
        continue
    m = re.match(r'(\d+)\. (.*)', l)
    if m:
        cur = dict(n=int(m[1]), name=m[2].strip(), cat=cat)
        out.append(cur)
        continue
    m = re.match(r'\s+\* (\w+): (.*)', l)
    if m and cur is not None:
        cur[m[1].lower()] = m[2]


def muscles(s):
    a = re.split(r' / ', s, maxsplit=1)
    sp = lambda x: [y.strip() for y in x.split(',')]
    return sp(a[0]), sp(a[1]) if len(a) > 1 else []


by = {e['n']: e for e in out}
for a, b in {9: 8, 17: 16, 37: 36}.items():
    for k in ['muscles', 'tempo', 'cues', 'mistakes', 'easier', 'setup']:
        if k not in by[a] and k in by[b]:
            by[a][k] = by[b][k]
by[9]['cues'] = 'Tall torso; drop straight down; front heel down; consistent step length'
by[17]['setup'] = 'Hands on a 45–75 cm bench, or knees on the floor; body straight'
by[37]['cues'] = 'Thumbs up; elbows pinned; no swing; full extension'
by[37]['muscles'] = 'biceps, brachialis, brachioradialis'
by[20]['easier'] = 'Harder: DB bench press'

split = lambda s: [x.strip()[:1].upper() + x.strip()[1:] for x in s.split(';')] if s else []
d = lambda x: json.dumps(x, ensure_ascii=False).replace('$', '\\$')
o = '// Generated from docs/EXERCISES.md by tool/gen_exercises.py. Do not edit.\nconst exerciseText = <Map<String, dynamic>>[\n'
for e in out:
    raw = e.get('easier') or ''
    m = re.match(r'(.*?)\.? ?Harder: (.*)', raw)
    ea, ha = (m[1], m[2]) if m else (raw, e.get('harder', ''))
    p, s = muscles(e['muscles'])
    nm = re.sub(r' \((DB or BB|45° sled|30°)\)', '', e['name'])
    nm = nm.replace('Knee / incline push-up', 'Incline push-up')
    o += (f"  {{'n': {e['n']}, 'name': {d(nm)}, 'cat': {d(e['cat'])}, 'p': {d(p)}, 's': {d(s)}, "
          f"'setup': {d(e.get('setup') or e.get('stance') or '')}, "
          f"'tempo': {d(e.get('tempo') or e.get('hold') or e.get('distance') or '')}, "
          f"'cues': {d(split(e.get('cues')))}, 'mistakes': {d(split(e.get('mistakes')))}, "
          f"'easier': {d(ea)}, 'harder': {d(ha)}}},\n")
open('lib/data/exercise_text.g.dart', 'w', encoding='utf8').write(o + '];\n')
print(len(out), sorted({x for e in out for x in muscles(e['muscles'])[0]}))
