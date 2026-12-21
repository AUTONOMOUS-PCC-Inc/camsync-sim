"""step_bbox.py  -  per-solid bounding boxes of a STEP AP214 assembly, in the M2 deck frame.

Usage:  python step_bbox.py <assembly.step> <out.csv>

Walks PRODUCT / NEXT_ASSEMBLY_USAGE_OCCURRENCE / ITEM_DEFINED_TRANSFORMATION, collects the
CARTESIAN_POINTs (plus sampled CIRCLE edges) of every MANIFOLD_SOLID_BREP and writes the
axis-aligned box of each solid. Deck frame: X, Y from the base-plate corner, Z up from the
base-plate top (STEP case frame minus [2.5, 2.5, 9.0] mm, file of 2026-12-14).
Used to make data/deck_step_solids.csv; MATLAB reads only the CSV.
"""
import re, sys, json, numpy as np
txt = open(sys.argv[1], encoding='latin-1').read()
data = txt[txt.index('DATA;')+5: txt.rindex('ENDSEC;')].replace('\r','').replace('\n','')
ents = {}
for m in re.finditer(r'#(\d+)\s*=\s*(.*?);\s*(?=#\d+\s*=|$)', data, re.S):
    ents[int(m.group(1))] = m.group(2).strip()
def dec(t):
    return re.sub(r'\\X2\\([0-9A-F]+)\\X0\\', lambda m: ''.join(chr(int(m.group(1)[i:i+4],16)) for i in range(0,len(m.group(1)),4)), t)
def typ(e): return re.match(r'\s*\(?\s*([A-Z_0-9]*)', e).group(1)
def refs(e): return [int(r) for r in re.findall(r'#(\d+)', e)]
byt = {}
for k,v in ents.items(): byt.setdefault(typ(v), []).append(k)
def pt(i):
    v = ents[i]; nums = re.findall(r'\(([^()]*)\)\s*\)\s*$', v)
    return np.array([float(x) for x in re.search(r"\(\s*'[^']*'\s*,\s*\(([^)]*)\)", v).group(1).split(',')])
def axis(i):
    r = refs(ents[i]); o = pt(r[0])
    z = dirv(r[1]) if len(r)>1 else np.array([0,0,1.]); x = dirv(r[2]) if len(r)>2 else np.array([1,0,0.])
    x = x - z*np.dot(x,z); x/=np.linalg.norm(x); y = np.cross(z,x)
    T = np.eye(4); T[:3,0]=x; T[:3,1]=y; T[:3,2]=z; T[:3,3]=o; return T
def dirv(i): return np.array([float(x) for x in re.search(r"\(\s*'[^']*'\s*,\s*\(([^)]*)\)", ents[i]).group(1).split(',')])
# product -> PD
prod = {k: dec(re.search(r"PRODUCT\(\s*'([^']*)'", ents[k]).group(1)) for k in byt['PRODUCT']}
pdf = {k: refs(ents[k])[0] for k in byt['PRODUCT_DEFINITION_FORMATION']}
pd = {k: prod[pdf[refs(ents[k])[0]]] for k in byt['PRODUCT_DEFINITION']}
pds = {k: refs(ents[k])[0] for k in byt['PRODUCT_DEFINITION_SHAPE']}  # pds -> PD or NAUO
sdr = {}
for k in byt['SHAPE_DEFINITION_REPRESENTATION']:
    a,b = refs(ents[k])[:2]; sdr[pds[a]] = b      # PD -> SR
rep2pd = {v:k for k,v in sdr.items()}
# SR -> ABSR via SHAPE_REPRESENTATION_RELATIONSHIP (simple ones, without transformation)
srr = {}
for k,v in ents.items():
    if v.startswith('SHAPE_REPRESENTATION_RELATIONSHIP('):
        a,b = refs(v)[:2]; srr.setdefault(a,[]).append(b); srr.setdefault(b,[]).append(a)
# solid bbox per ABSR in its own frame
cache = {}
SOL = []
def collect(i, acc, seen):
    if i in seen: return
    seen.add(i); v = ents[i]
    if typ(v) == 'CARTESIAN_POINT': acc.append(pt(i)); return
    if typ(v) == 'CIRCLE':
        r = refs(v); T = axis(r[0]); rad = float(re.search(r',\s*([-0-9.Ee+]+)\s*\)\s*$', v).group(1))
        for a in np.linspace(0, 2*np.pi, 16, endpoint=False):
            acc.append(T[:3,3] + rad*(np.cos(a)*T[:3,0] + np.sin(a)*T[:3,1]))
        seen.add(r[0]); return
    for r in refs(v): collect(r, acc, seen)
sys.setrecursionlimit(100000)
def rep_points(sr):
    pts=[]; nsol=0
    reps=[sr]+srr.get(sr,[])
    for r in reps:
        v=ents[r]
        if typ(v) in ('ADVANCED_BREP_SHAPE_REPRESENTATION','MANIFOLD_SURFACE_SHAPE_REPRESENTATION'):
            for it in refs(v):
                if typ(ents[it])=='MANIFOLD_SOLID_BREP':
                    acc=[]; collect(it, acc, set()); pts+=acc; nsol+=1
                    SOL.append((re.search(r"\(\s*'([^']*)'", ents[it]).group(1), np.array(acc)))
    return (np.array(pts) if pts else np.zeros((0,3))), nsol
# assembly tree
nauo = {}
for k in byt['NEXT_ASSEMBLY_USAGE_OCCURRENCE']:
    r = refs(ents[k]); nauo[k] = (r[-2], r[-1])   # parent PD, child PD
# transforms
idt = {k: refs(ents[k])[:2] for k in byt['ITEM_DEFINED_TRANSFORMATION']}
occT = {}
for k in byt['CONTEXT_DEPENDENT_SHAPE_REPRESENTATION']:
    rr, p = refs(ents[k])[:2]
    v = ents[rr]; rs = refs(v)   # rep1, rep2, idt
    t = [x for x in rs if x in idt][0]
    a1, a2 = idt[t]
    T = axis(a2) @ np.linalg.inv(axis(a1))
    occT[pds[p]] = T
children = {}
for k,(pa,ch) in nauo.items(): children.setdefault(pa,[]).append((k,ch))
allc = {ch for _,(pa,ch) in nauo.items()}
roots = [p for p in sdr if p not in allc and p in byt['PRODUCT_DEFINITION'] or False]
roots = [p for p in pd if p not in allc]
out=[]
def walk(p, T, depth):
    pts, ns = rep_points(sdr[p]) if p in sdr else (np.zeros((0,3)),0)
    if len(pts):
        w = (T[:3,:3] @ pts.T).T + T[:3,3]
        sols=[]
        for nm, P in SOL[-ns:] if ns else []:
            q=(T[:3,:3] @ P.T).T + T[:3,3]; sols.append(dict(name=dec(nm), lo=q.min(0).tolist(), hi=q.max(0).tolist()))
        out.append(dict(name=pd[p], depth=depth, nsolid=ns, lo=w.min(0).tolist(), hi=w.max(0).tolist(), solids=sols))
    for k,ch in children.get(p,[]):
        walk(ch, T @ occT.get(k, np.eye(4)), depth+1)
for r in roots: walk(r, np.eye(4), 0)

import csv
off = (2.5, 2.5, 9.0)
with open(sys.argv[2], 'w', newline='', encoding='utf-8') as f:
    w = csv.writer(f); w.writerow(['product','solid','X0','Y0','Z0','X1','Y1','Z1'])
    for p in out:
        for s_ in p['solids']:
            w.writerow([p['name'], s_['name']] + [round(a-o,2) for a,o in zip(s_['lo'],off)] + [round(a-o,2) for a,o in zip(s_['hi'],off)])
