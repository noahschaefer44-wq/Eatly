import re
Z={}
for l in open('zutaten.txt'):
    if l.startswith('#') or not l.strip(): continue
    p=l.rstrip('\n').split('|'); assert len(p)==14,(len(p),l); Z[p[0]]=p
R=[]
for b in open('rezepte.txt').read().split('\n---\n'):
    ls=[l for l in b.strip().split('\n') if not l.startswith('#')]
    h=ls[0].split('|'); assert len(h)==6,h
    ing=[(x.split()[0],float(x.split()[1])) for x in ls[1].split(', ')]
    for k,_ in ing: assert k in Z,(h[0],k)
    R.append((h,ing,ls[2:]))
if __name__=='__main__':
    import math
    used={k for _,i,_ in R for k,_ in i}; print(len(Z),len(R),'ungenutzt',set(Z)-used)
    assert len({h[0] for h,_,_ in R})==len(R)
