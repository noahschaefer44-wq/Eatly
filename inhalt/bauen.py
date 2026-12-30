"""Macht aus den Textdateien die Daten der App. Nährwerte: BLS 4.0 (Max Rubner-Institut, CC BY 4.0), einmalig mit naehrwerte.py ausgezogen."""
import json,os,re,uuid
os.chdir(os.path.dirname(os.path.abspath(__file__)))
import pruefen
D='../EatlyCore/Sources/EatlyCore/Daten/'
f=lambda x: float(x or 0)
N=json.load(open('naehrwerte.json'))
foods=[]
for k,z in pruefen.Z.items():
    n=N.get(k) or dict(kcal=f(z[6]),protein=f(z[7]),carbs=f(z[8]),fat=f(z[9]))
    d=dict(id=k,name=z[1],aisle=z[2],pack=f(z[3]),unit=z[4],price=f(z[5]),pantry=z[11]=='x',also=[a.replace('_',' ') for a in z[13].split()],per100=n,has=pruefen.HAT.get(k,[]),swap=pruefen.TAUSCH.get(k,[]))
    if z[10]: d['piece']=f(z[10])
    foods.append(d)
json.dump(foods,open(D+'zutaten.json','w'),ensure_ascii=False,indent=0)
def uid(*a): return str(uuid.uuid5(uuid.NAMESPACE_URL,'/'.join(map(str,a)))).upper()
out=[]
for h,ing,st in pruefen.R:
    steps=[]
    for i,s in enumerate(st):
        m=re.search(r'\s*{(\d+)}$',s); d=dict(id=uid(h[0],'s',i),text=re.sub(r'\s*{\d+}$','',s))
        if m: d['minutes']=int(m[1])
        steps.append(d)
    g=[x.split('/') for x in h[4].split('+') if x]
    out.append(dict(id=h[0],title=h[1],minutes=int(h[2]),tastes=h[3].split(','),gadgets=g,serves=h[7],kind=h[6],guessed=False,portions=[dict(id=uid(h[0],k),food=k,name=pruefen.Z[k][1],amount=a,unit=pruefen.Z[k][4]) for k,a in ing],steps=steps))
json.dump(out,open(D+'rezepte.json','w'),ensure_ascii=False,indent=0)
L=[l.strip().split('|') for l in open('laeden.txt') if l.strip() and l[0]!='#']
json.dump([dict(id=a,name=b,kind=c,level=float(d)) for a,b,c,d,*_ in L],open(D+'laeden.json','w'),ensure_ascii=False,indent=0)
print(len(out),'Rezepte',len(foods),'Zutaten',len(L),'Läden')
