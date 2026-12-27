"""Placeholder art for the garage-yard trial (demo/yard, 12/27): the 960x700 map, fence and gate
stages, the alley barricade, the tower, and people recoloured from the hero. To be replaced by
the Astra pictures once the layout is proven fun. Run from the project root:
  python3 tools/mockup/yard_export.py"""
import colorsys, random
import numpy as np
from PIL import Image, ImageDraw

W, H, FB, OL = 960, 700, 600, (20, 19, 22)
OUT = 'demo/yard/art/'
HERO = 'art/characters/hero/hero_'


def world():
    rng=random.Random(4);im=Image.new('RGBA',(W,H),(104,94,76,255));d=ImageDraw.Draw(im)
    def r(x,y,w,h,c,o=None): d.rectangle([x,y,x+w-1,y+h-1],fill=c,outline=o)
    def spk(x,y,w,h,cs,n,s=2):
        for _ in range(n):
            a,b=rng.randrange(x,x+w),rng.randrange(y,y+h);r(a//2*2,b//2*2,s,s,rng.choice(cs))
    def plank(x,y,w,h,c):
        r(x,y,w,h,c,OL);r(x+1,y+1,w-2,2,tuple(min(255,v+22) for v in c));spk(x+2,y+3,max(3,w-4),max(3,h-5),[tuple(v-18 for v in c)],w*h//60)
    def put(p,x,y,box=None,flip=False,tint=None,scale=1):
        q=Image.open(p).convert('RGBA')
        if box:q=q.crop(box)
        if scale!=1:q=q.resize((q.width*scale,q.height*scale),0)
        if flip:q=q.transpose(0)
        if tint:
            a=np.array(q).astype(float);g=a[...,:3].mean(-1,keepdims=True);a[...,:3]=(a[...,:3]*.25+g*.75)*np.array(tint);q=Image.fromarray(a.clip(0,255).astype(np.uint8))
        im.alpha_composite(q,(x,y))
    def sh(x,y,w=52):
        o=Image.new('RGBA',im.size);ImageDraw.Draw(o).ellipse([x-w//2,y-5,x+w//2,y+5],fill=(0,0,0,80));im.alpha_composite(o)
    spk(0,0,W,FB,[(94,84,68),(118,106,84),(130,116,90),(84,76,62)],4600)
    r(0,FB,W,H-FB,(74,72,68));spk(0,FB,W,H-FB,[(66,64,60),(86,82,74),(110,98,74)],1300)
    for x in range(20,W,120): r(x,664,60,6,(150,140,110))
    def barrel(x,y):
        r(x-4,y-34,56,8,(120,112,92),OL);r(x-4,y-34,5,64,(92,68,48),OL);r(x+47,y-34,5,64,(92,68,48),OL)
        r(x+6,y-12,36,46,(64,92,116),OL);r(x+6,y-2,36,3,(44,64,84));r(x+6,y+18,36,3,(44,64,84));d.ellipse([x+6,y-18,x+41,y-6],fill=(90,130,150),outline=OL)
    # garage shell: concrete floor
    r(0,0,716,16,(54,50,46),OL);r(0,16,716,92,(126,120,106));spk(0,16,716,92,[(114,108,94),(138,130,114),(108,100,88)],1500)
    for (x,y,w,h) in [(30,30,34,40),(330,60,40,30),(640,24,40,46)]:
        r(x,y,w,h,(132,74,58));spk(x,y,w,h,[(108,60,48),(150,92,72)],60,4)
    r(0,108,716,8,(70,62,54));r(0,116,716,232,(92,88,82));spk(0,116,716,232,[(84,80,74),(100,96,88),(76,72,66)],2600)
    for y in range(174,348,58): r(16,y,684,1,(78,74,68))
    for x in range(130,700,116): r(x,116,1,232,(78,74,68))
    for (x,y) in [(230,226),(500,214),(340,300)]: d.ellipse([x,y,x+60,y+20],fill=(68,62,56))
    r(0,16,14,334,(54,50,46),OL);r(702,0,14,372,(54,50,46),OL)
    r(224,24,132,64,(120,94,66),OL);r(236,34,40,8,(150,150,148));r(300,32,6,34,(100,72,48));r(292,32,22,9,(84,84,88));r(330,34,6,30,(136,136,140))
    for (x) in (420,540): r(x,30,90,54,(150,144,124),OL);[plank(x-4,34+k*17,98,9,(110,82,58)) for k in range(3)]
    # back row
    for y in (96,): 
        r(20,70,66,114,(96,72,50),OL)
        for k in range(4): r(24,76+k*26,58,3,(66,50,36));[r(28+j*14,82+k*26,9,13,[(150,150,144),(150,70,54),(84,108,130),(136,110,70)][(k+j)%4],OL) for j in range(4) if (k*j+k)%3]
    put('art/facilities/workbench/workbench.png',94,76)
    r(262,112,138,46,(104,100,96),OL);r(262,158,138,26,(78,76,74),OL);r(280,96,40,30,(70,74,80),OL);r(340,116,44,18,(130,110,60),OL)
    r(420,106,76,46,(70,68,68),OL);r(420,152,76,32,(52,50,50),OL);r(440,160,36,16,(240,150,70),OL);r(450,20,10,86,(60,58,60),OL)
    r(516,120,120,44,(170,168,160),OL);r(516,164,120,20,(110,108,104),OL);r(522,126,26,32,(200,198,190))
    # front row: four beds
    for i,x in enumerate((24,140,450,566)):
        r(x,262,112,52,(150,140,118),OL);r(x+4,266,22,44,(180,172,152));r(x+32,266,76,44,[(84,98,76),(110,80,70),(80,90,110),(120,104,70)][i]);r(x,314,112,14,(78,58,42),OL)
    # front wall w/ opening
    for (x,w) in [(0,268),(436,280)]:
        r(x,340,w,10,(54,50,46),OL);r(x,350,w,26,(126,120,106),OL);spk(x+2,352,w-4,22,[(114,104,88),(142,132,112),(146,84,64)],w)
    for x in (264,430): r(x,326,10,52,(84,80,76),OL)
    # side lot: canopy posts, car
    r(716,0,244,60,(92,80,70));spk(716,0,244,60,[(120,72,56),(80,70,62),(104,92,80)],700,3);r(716,56,244,6,OL)
    cx,cy=742,170
    r(cx-14,cy-52,226,8,(96,100,104),OL)
    for x in (cx-14,cx+204): r(x,cy-44,8,150,(84,80,76),OL)
    o=Image.new('RGBA',im.size);ImageDraw.Draw(o).rectangle([cx-6,cy+70,cx+204,cy+96],fill=(0,0,0,80));im.alpha_composite(o)
    r(cx,cy+24,192,56,(112,78,58),OL);r(cx+40,cy-14,104,40,(94,66,50),OL);r(cx+48,cy-8,42,28,(40,44,48));r(cx+96,cy-8,42,28,(40,44,48));spk(cx+2,cy+28,188,48,[(134,92,62),(80,56,46),(96,98,96)],300,3)
    r(cx+146,cy-2,8,26,(94,66,50),OL);r(cx+152,cy+16,36,12,(60,62,66),OL)
    d.ellipse([cx+20,cy+62,cx+54,cy+96],fill=(34,32,32),outline=OL);d.ellipse([cx+30,cy+72,cx+44,cy+86],fill=(120,118,114))
    r(cx+140,cy+80,30,14,(110,82,58),OL)
    # yard
    def bed(x,y):
        r(x,y,112,40,(92,68,48),OL);r(x+5,y+5,102,27,(58,44,34));r(x,y+40,112,12,(74,54,40),OL)
        for i in range(5):
            for j in range(2): d.ellipse([x+12+i*20,y+7+j*12,x+22+i*20,y+15+j*12],fill=(96,132,72))
    barrel(18,440);bed(88,400);bed(88,470)
    # a low wall between the car lot and the alley
    r(868,284,92,12,(120,112,100),OL);r(868,296,92,16,(96,90,82),OL)
    r(908,312,52,FB-312,(84,80,72));spk(908,312,52,FB-312,[(74,70,64),(96,90,80)],300)
    im.convert('RGB').save(OUT+'map.png')


world()


# ---------------------------------------------------------------- parts
def part(name,w,h,fn):
    im=Image.new('RGBA',(w,h),(0,0,0,0));fn(im,ImageDraw.Draw(im),random.Random(name));im.save(OUT+name+'.png')
def box(d,x,y,w,h,c,o=OL): d.rectangle([x,y,x+w-1,y+h-1],fill=c,outline=o)
def board(d,g,x,y,w,h,c):
    box(d,x,y,w,h,c);d.line([x+1,y+1,x+w-2,y+1],fill=tuple(v+24 for v in c))
    for _ in range(w*h//70): d.point([x+g.randrange(1,w-1),y+g.randrange(2,h-1)],fill=tuple(v-26 for v in c))
def rust(d,g,x,y,w,h):
    box(d,x,y,w,h,(104,104,106));d.line([x+1,y+1,x+w-2,y+1],fill=(138,138,140))
    for _ in range(w*h//26):
        a,b=x+g.randrange(2,w-3),y+g.randrange(2,h-3);d.rectangle([a,b,a+1,b+1],fill=g.choice([(130,84,58),(86,86,90),(150,98,64)]))
    for q in ((x+3,y+3),(x+w-5,y+3),(x+3,y+h-5),(x+w-5,y+h-5)): d.rectangle([*q,q[0]+1,q[1]+1],fill=(170,170,168))
WOODS=[(118,90,62),(100,76,54),(112,84,58)]
def fence(lv):   # 120x64, floor line at y=58
    def f(im,d,g):
        for q in (6,56,104): box(d,q,12 if lv else 30,8,46 if lv else 28,(80,60,44))
        if lv==0:
            board(d,g,14,38,56,9,WOODS[1]);board(d,g,74,49,34,8,WOODS[2]);return
        for k in range(3): board(d,g,2+g.randrange(0,4),15+k*15,113,13,WOODS[k])
        if lv>=2: rust(d,g,16,16,42,40);rust(d,g,70,20,34,36)
        if lv>=3:
            for q in range(2,118,7): d.arc([q,0,q+10,12],0,360,fill=(176,170,162));d.line([q+4,2,q+7,9],fill=(120,116,110))
    return f
def gate(lv):
    def f(im,d,g):
        for q in (0,108): box(d,q,0,12,60,(74,74,78));d.line([q+1,1,q+1,58],fill=(110,110,114))
        if lv==0: board(d,g,14,48,60,9,WOODS[1]);return
        for k in range(3): board(d,g,13,8+k*17,94,15,WOODS[k])
        d.line([16,54,102,10],fill=(80,60,44),width=6)
        if lv>=2: rust(d,g,20,12,36,40);rust(d,g,64,12,36,40)
        if lv>=3: box(d,12,24,96,8,(84,84,90));box(d,12,40,96,8,(84,84,90))
    return f
def alley(lv):   # 48x150: a pile seen from the side, floor line at the bottom
    def f(im,d,g):
        if lv==0: board(d,g,6,120,34,10,WOODS[1]);board(d,g,10,60,28,9,WOODS[2]);return
        for k in range(3):
            box(d,2,8+k*46,42,42,WOODS[k]);box(d,2,34+k*46,42,18,tuple(v-22 for v in WOODS[k]));d.line([4,20+k*46,42,20+k*46],fill=(80,60,44))
        if lv>=2:
            for k in range(3): rust(d,g,30,14+k*46,14,38)
        if lv>=3:
            for q in range(4,146,8): d.arc([36,q,47,q+10],0,360,fill=(176,170,162))
    return f
def tower(done):   # 88x120, floor line y=116, platform top y=42
    def f(im,d,g):
        for q in (6,74): box(d,q,40 if done else 76,8,77 if done else 41,(84,62,46))
        d.line([12,112,76,62],fill=(74,54,40),width=5);d.line([76,112,12,62],fill=(74,54,40),width=5)
        if not done: board(d,g,2,74,70,9,WOODS[1]);return
        for q in (34,50): box(d,q,48,4,68,(100,76,54))
        for k in range(7): d.line([36,56+k*9,52,56+k*9],fill=(130,100,70),width=2)
        box(d,0,30,88,14,(112,84,58));d.line([1,37,86,37],fill=(84,62,46));box(d,0,42,88,7,(84,62,46))
    return f
def tower_rail(im,d,g):   # drawn over whoever stands on it
    board(d,g,0,20,88,10,WOODS[0]);board(d,g,0,32,88,10,WOODS[2]);rust(d,g,10,18,30,26)
for lv in range(4): part(f'fence_{lv}',120,64,fence(lv));part(f'gate_{lv}',120,64,gate(lv));part(f'alley_{lv}',48,150,alley(lv))
part('tower',88,120,tower(True));part('tower_site',88,120,tower(False));part('tower_rail',88,120,tower_rail)


# ---------------------------------------------------------------- people (temporary: the hero recoloured)
def recolour(who,fn):
    for a in ['walk_front','walk_back','walk_right','idle_front','idle_back','idle_right']:
        im=np.array(Image.open(HERO+a+'.png').convert('RGBA'));o=im.copy()
        for y,x in zip(*np.where(im[...,3]>0)):
            h,s,v=colorsys.rgb_to_hsv(*(im[y,x,:3]/255.0));o[y,x,:3]=[round(c*255) for c in colorsys.hsv_to_rgb(*fn(h,s,v,y))]
        Image.fromarray(o).save(OUT+f'{who}_{a}.png')
def crew(shirt,apron,hair):
    def f(h,s,v,y):
        if y<30 and h<.12 and v<.5: return (hair[0],hair[1],v*hair[2])
        if .12<h<.42 and s>.1 and y>30: return (shirt[0],shirt[1],min(1,v*shirt[2]))
        if h<.055 and s>.5 and .2<v<.7 and 34<y<70: return (apron[0],apron[1],min(1,v*apron[2]))
        return (h,s,v)
    return f
recolour('seoyeon',crew((.49,.42,1.05),(.12,.14,1.5),(.6,.12,.62)))
recolour('harin',crew((.12,.60,1.15),(.62,.30,.75),(.05,.55,1.35)))
recolour('infected',lambda h,s,v,y:(.22 if s<.75 else .10,s*.28,v*.80))
print('done')
