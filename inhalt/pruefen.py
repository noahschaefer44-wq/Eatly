import re
Z={}
for l in open('zutaten.txt'):
    if l.startswith('#') or not l.strip(): continue
    p=l.rstrip('\n').split('|'); assert len(p)==14,(len(p),l); Z[p[0]]=p
R=[]
for b in open('rezepte.txt').read().split('\n---\n'):
    ls=[l for l in b.strip().split('\n') if not l.startswith('#')]
    h=ls[0].split('|'); assert 6<=len(h)<=8,h; h+=['']*(8-len(h)); h[6]=h[6] or 'abend'; h[7]=int(h[7] or 2)
    ing=[(x.split()[0],float(x.split()[1])) for x in ls[1].split(', ')]
    for k,_ in ing: assert k in Z,(h[0],k)
    R.append((h,ing,ls[2:]))
HAT={}
for l in open('enthaelt.txt'):
    if l.strip() and l[0]!='#': k,*t=l.split(); assert k in Z,k; HAT[k]=t
TAGS={'fleisch','schwein','tier','gluten','laktose','milch','ei','erdnuss','nuesse','soja','fisch','krebs','sesam','sellerie','senf'}
assert all(set(t)<=TAGS for t in HAT.values())
TAUSCH={l.split()[0]:l.split()[1:] for l in open('ersatz.txt') if l.strip() and l[0]!='#'}
assert set(TAUSCH)<=set(Z)
if __name__=='__main__':
    import math
    used={k for _,i,_ in R for k,_ in i}; print(len(Z),len(R),'ungenutzt',set(Z)-used)
    assert len({h[0] for h,_,_ in R})==len(R)
    for h,i,st in R:
        fl=[k for k,_ in i if 'fleisch' in HAT.get(k,[])]
        assert ('veggie' in h[3].split(','))==(not fl),(h[0],h[3],fl)
        assert h[6] in ('abend','fruehstueck','snack','beilage'),h
        assert st or h[6]=='snack',h
        # Steht in den Schritten etwas, das in der Zutatenliste fehlt?
        t=' '.join(st).lower(); ks={k for k,_ in i}; has={x for k in ks for x in HAT.get(k,[])}
        for w,tag in (('butter','milch'),('sahne','milch'),('milch','milch'),('joghurt','milch'),('käse','milch'),('mozzarella','milch'),('ei ','ei'),('eier','ei'),('mehl','gluten'),('nudel','gluten'),('brot','gluten'),('brösel','gluten'),('nüsse','nuesse'),('sojasauce','soja'),('senf','senf'),('brühe','sellerie')):
            if re.search(r'\b'+w,t) and tag not in has: print('prüfen:',h[0],w)
        for k in ks:
            if len(st)>2 and k not in ('salz',):
                pass
    for v in ('abend','fruehstueck','snack','beilage'): print(v,sum(h[6]==v for h,_,_ in R))
    print('ohne Angabe:',[k for k in Z if k not in HAT])
