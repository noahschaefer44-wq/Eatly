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
    print(len(Z),len(R))
    used={k for _,i,_ in R for k,_ in i}; print('ungenutzt',set(Z)-used)
    for h,ing,st in R:
        kc=0;c=0;full=0
        for k,a in ing:
            z=Z[k]; g=a*float(z[10] or 1) if z[4]=='st' else a
            kc+=g/100*float(z[6]); 
            if not z[11]: c+=a/float(z[3])*float(z[5]); import math; full+=math.ceil(a/float(z[3])-.001)*float(z[5])
        print(f"{h[0]:20}{kc/2:6.0f} kcal/P  anteilig {c:5.2f}  Kasse {full:5.2f} timer {sum(map(int,re.findall(r'{(\d+)}',' '.join(st))))}/{h[2]}")
