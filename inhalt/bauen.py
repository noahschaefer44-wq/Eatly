"""Macht aus zutaten.txt und rezepte.txt die Daten der App. Aufruf: python3 inhalt/bauen.py"""
import json,os,re,uuid
os.chdir(os.path.dirname(os.path.abspath(__file__)))
import pruefen
D='../EatlyCore/Sources/EatlyCore/Daten/'
def f(x): return float(x or 0)
json.dump([dict(id=k,name=z[1],aisle=z[2],pack=f(z[3]),unit=z[4],price=f(z[5]),kcal=f(z[6]),protein=f(z[7]),carbs=f(z[8]),fat=f(z[9]),pantry=z[11]=='x',also=[a.replace('_',' ') for a in z[13].split()],**({'piece':f(z[10])} if z[10] else {})) for k,z in pruefen.Z.items()],open(D+'zutaten.json','w'),ensure_ascii=False,indent=0)
def uid(*a): return str(uuid.uuid5(uuid.NAMESPACE_URL,'/'.join(map(str,a)))).upper()
out=[]
for h,ing,st in pruefen.R:
    steps=[]
    for i,s in enumerate(st):
        m=re.search(r'\s*{(\d+)}$',s); d=dict(id=uid(h[0],'s',i),text=re.sub(r'\s*{\d+}$','',s))
        if m: d['minutes']=int(m[1])
        steps.append(d)
    g=[[y for y in x.split('/')] for x in h[4].split('+') if x]
    out.append(dict(id=h[0],title=h[1],minutes=int(h[2]),tastes=h[3].split(','),gadgets=g,serves=2,guessed=False,portions=[dict(id=uid(h[0],k),food=k,name=pruefen.Z[k][1],amount=a,unit=pruefen.Z[k][4]) for k,a in ing],steps=steps))
json.dump(out,open(D+'rezepte.json','w'),ensure_ascii=False,indent=0)
L=[l.strip().split('|') for l in open('laeden.txt') if l.strip() and l[0]!='#']
json.dump([dict(id=a,name=b,kind=c,level=float(d)) for a,b,c,d,*_ in L],open(D+'laeden.json','w'),ensure_ascii=False,indent=0)
print(len(out),'Rezepte',len(L),'Läden')
