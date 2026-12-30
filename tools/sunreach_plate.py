import json
from pathlib import Path
import sys
from xml.sax.saxutils import escape

source = Path(sys.argv[1])
data = json.loads((source/'bounds.json').read_text())
PAPER = '#f7f5ed'
INK = '#183837'
SUB = '#49635c'
RUST = '#9b4927'
RULE = '#b0bfb3'
GOLD = '#efc075'
HEAD = 'Baskerville, Georgia, serif'
BODY = 'Avenir Next, Helvetica Neue, sans-serif'
CODE = 'Menlo, monospace'
items = ['<svg xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink" width="841mm" height="594mm" viewBox="0 0 8410 5940">']
emit = items.append


def rect(x,y,w,h,color):
    emit(f'<rect x="{x}" y="{y}" width="{w}" height="{h}" fill="{color}"/>')


def label(x,y,s,size,font=BODY,tint=INK,anchor='start',weight=500,space=0):
    emit(f'<text x="{x}" y="{y}" fill="{tint}" font-family="{font}" font-size="{size}" font-weight="{weight}" letter-spacing="{space}" text-anchor="{anchor}">{escape(s)}</text>')


def rule(path,color=RULE,width=2.5):
    emit(f'<path d="{path}" stroke="{color}" stroke-width="{width}" fill="none"/>')


def photo(name,x,y,size):
    emit(f'<image xlink:href="{name}.png" x="{x-size*.5}" y="{y-size*.5}" width="{size}" height="{size}"/>')


def dot(x,y,r,tint):
    emit(f'<circle cx="{x}" cy="{y}" r="{r}" fill="{tint}"/>')


def dim(x,y,metres,vertical=False):
    a=metres*5.
    emit(f'<g transform="translate({x},{y}) rotate({-90 if vertical else 0})">')
    rule(f'M {-a},-23 v 44 M {a},-23 v 44 M {-a},0 H -153 M 153,0 H {a}',SUB,3)
    dot(-a,0,6,SUB)
    dot(a,0,6,SUB)
    label(0,16,f'{metres:.2f} m',49,CODE,SUB,'middle')
    emit('</g>')


def dims(key):
    a,b=data[key]
    return [y-x for x,y in zip(a,b)]


def elevation(index,title,view,direction,x,y):
    label(x-1000,y-1010,f'{index:02}',51,CODE,RUST)
    label(x-880,y-1008,title,76,HEAD)
    label(x+995,y-1014,direction,41,CODE,SUB,'end')
    photo(view,x,y,data['scale']*10)


def srgb(rgb):
    def transfer(v):
        return 12.92*v if v<.0031308 else min(1.,1.055*v**(1./2.4)-.055)
    return '#'+''.join('%02X'%round(transfer(v)*255) for v in rgb)


def palette(x,y,title,tints):
    label(x,y,title,64,HEAD)
    for i,(text,rgb) in enumerate(tints):
        dx=x+367*i
        color=srgb(rgb)
        rect(dx,y+49,357,119,color)
        label(dx,y+238,text,46,BODY)
        label(dx,y+298,color,41,CODE,SUB)


w,d,h=dims('wood')
ranger=dims('ranger')[2]
fw,fd,fh=dims('crown')
rect(0,0,8410,5940,PAPER)
label(227,188,'CANOPY ADVENTURE',54,BODY,RUST,weight=600,space=12)
label(210,480,'Sunreach',310,HEAD)
label(1810,451,'Environment model sheet',95,HEAD)
label(8210,186,'HERO TREE    /    01',51,BODY,SUB,'end',600,8)
for i,(heading,value) in enumerate([('SPAN',w),('DEPTH',d),('HEIGHT',h)]):
    x=5090+1070*i
    label(x,338,heading,42,BODY,SUB,weight=600,space=8)
    label(x,474,f'{value:.2f} m',116,HEAD)
rule('M 225 590 H 8200',INK,5)
rule('M 225 3080 H 4790 M 2555 700 V 5450')
elevation(1,'Front','front','−Z',1435,1830)
elevation(2,'Side','side','−X',3710,1830)
elevation(3,'Rear','rear','+Z',1435,4270)
elevation(4,'Top','top','+Y',3710,4270)
dim(1435,2910,w)
dim(304,1830,h,True)
dim(3710,2910,d)
dim(3710,5344,w)
dim(2677,4270,d,True)
rule('M 470 5179 H 2400')
photo('ranger',2180,5179-ranger*5,23.4)
rule('M 2180 5134 V 4990 H 2350',RUST,3)
label(2360,4950,'Ranger',49,BODY,RUST,'end')
label(2370,5328,f'{ranger:.2f} m at tree scale',45,BODY,SUB,'end')
rect(4940,690,3260,3290,'#1c3338')
label(5060,844,'05',51,CODE,GOLD)
label(5180,848,'Bare wood',76,HEAD,PAPER)
label(8080,838,'THREE-QUARTER CLAY',43,BODY,PAPER,'end',600,6)
photo('clay',6570,2385,3085)
label(7290,4200,'Ranger',76,HEAD)
rule('M 7180 4090 V 5450')
photo('ranger',7640,4811,1170)
label(7675,5433,f'{ranger:.2f} m   /   1∶20',46,BODY,SUB,'middle')
palette(4940,4200,'Cel shading',[
    ('Heartwood',(.081,.024,.039)),('Bark',(.43,.074,.009)),('Sunlight',(.89,.225,.021)),
    ('Underleaf',(.002,.018,.028)),('Leaf',(.036,.105,.037)),('Leaf tip',(.68,.55,.022))])
palette(4940,4720,'Clay',[
    ('Wood',(.56,.512,.465)),('Foliage',(.35,.35,.315))])
label(5790,4845,'Material colours',49,BODY)
label(5790,4920,'sRGB  /  before lighting',44,BODY,SUB)
rule('M 4940 5114 H 7050')
label(4940,5260,'With foliage',62,HEAD)
label(7040,5254,'span × depth × height',43,BODY,SUB,'end')
label(4940,5392,f'{fw:.2f} × {fd:.2f} × {fh:.2f} m',63,CODE,INK)
rule('M 225 5555 H 8200',INK,4)
label(225,5742,'01–04    /    ORTHOGRAPHIC',46,BODY,INK,weight=600,space=6)
label(1280,5742,'Neutral light   ·   Timber dimensions',52,BODY,SUB)
label(3350,5742,'1∶1000 at A1',52,BODY,INK)
for i in range(10):
    rect(4150+i*100,5697,100,30,INK if i%2==0 else RULE)
for i in (0,5,10):
    rule(f'M {4150+i*100} 5697 v 51',INK,3)
    label(4150+i*100,5803,str(i*10),41,CODE,INK,'middle')
label(5310,5733,'m',46,BODY,INK)
label(8200,5742,'SUNREACH    /    CANOPY ADVENTURE',46,BODY,SUB,'end',600,5)
emit('</svg>')
(source/'Sunreach.svg').write_text('\n'.join(items))
