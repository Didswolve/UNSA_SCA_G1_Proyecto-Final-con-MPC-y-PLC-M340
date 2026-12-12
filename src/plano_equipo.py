"""Secciones y planta del dimensionamiento térmico. Genera PDF vectorial y PNG.

Datos de src/02c_control_robusto_hinf/resultados/Dimensionamiento_2026_11_04/
dimensionamiento.mat, estructura d. Las dimensiones de referencia se dan en m.
El cuerpo del tanque se representa mediante un cilindro de volumen equivalente.
La banda de color delimita la altura de intercambio, sin prescribir el espesor
ni los detalles de fabricación de la chaqueta.
"""
from pathlib import Path
import logging
import math
import matplotlib as mpl
mpl.use("Agg")
import matplotlib.pyplot as plt
from matplotlib.patches import Circle, Rectangle, Polygon

logging.getLogger("fontTools").setLevel(logging.ERROR)
mpl.rcParams.update({"font.family":"serif", "font.serif":["Latin Modern Roman","DejaVu Serif"],
                     "mathtext.fontset":"cm", "font.size":9.5, "pdf.fonttype":42,
                     "hatch.linewidth":0.45})
out = Path(__file__).resolve().parents[1]/"figuras"
out.mkdir(exist_ok=True)

# Magnitudes de entrada y comprobaciones geométricas.
rb, hb, hj = .18, .9824379203203417, .9284038347027228
rg, hg = .2233431946448073, .4466863892896146
ais = .050
ht = .120/(math.pi*rb**2)
assert abs(math.pi*rb**2*hb - .100) < 1e-8
assert abs(2*math.pi*rb*hj - 1.05) < 1e-8
assert abs(math.pi*rg**2*hg - .070) < 1e-8

A,B,C,G = "#102C57", "#235894", "#377DC3", "#647382"
ice, liquid, hatch = "#E7F2FF", "#FFEDCC", "#92A9BE"
# Una sola escala para las tres vistas.
s, base = 240, 80
cx, gx, gy = 145, 436, 293
r, R, e = s*rb, s*rg, s*ais
water, top, jacket = base + hb*s, base + ht*s, base + hj*s
glycol = base + hg*s
f, a = plt.subplots(figsize=(6,4.24))
f.subplots_adjust(left=0,right=1,top=1,bottom=0)
a.set(xlim=(0,600), ylim=(0,424), aspect="equal")
a.axis("off")

def txt(x,y,word,size=9.5,color=A,rot=0,bold=False,align="center",clear=False):
    box = dict(facecolor="white",edgecolor="none",pad=1.5) if clear else None
    a.text(x,y,word,fontsize=size, color=color, ha=align, va="center",
           rotation=rot, fontweight="bold" if bold else "normal", bbox=box, zorder=9)

def line(points,col=A,lw=.75,style="-",layer=5):
    a.plot(*zip(*points),color=col,lw=lw,ls=style,solid_capstyle="butt",zorder=layer)

def rect(x,y,w,h,face,edge=A,lw=1,hat=None,z=2):
    a.add_patch(Rectangle((x,y),w,h,facecolor=face,edgecolor=edge,
                          linewidth=lw,hatch=hat,zorder=z))

def head(x,y,dx,dy):
    # Punta de flecha de cota, larga y estrecha.
    a.add_patch(Polygon([(x,y),(x+7*dx+1.7*dy,y+7*dy-1.7*dx),
                         (x+7*dx-1.7*dy,y+7*dy+1.7*dx)],color=B,lw=.25,zorder=7))

def dvert(x,source,low,high,label):
    sign = 1 if x>source else -1
    for y in [low,high]:
        line([(source,y),(x+sign*5,y)],G,.5)
    line([(x,low),(x,high)],B,.66)
    head(x,low,0,1)
    head(x,high,0,-1)
    txt(x,(low+high)/2,label,9.5,B,rot=90,clear=True)

def diameter(x,radius,label):
    y=44
    for q in (x-radius,x+radius):
        line([(q,base-1),(q,y-5)],G,.5)
    line([(x-radius,y),(x+radius,y)],B,.66)
    head(x-radius,y,1,0)
    head(x+radius,y,-1,0)
    txt(x,y,label,9.5,B,clear=True)

def leader(points,word,align="left"):
    line(points,B,.8)
    a.add_patch(Circle(points[0],2.5,color=B,zorder=7))
    txt(points[-1][0],points[-1][1]+12,word,9,B,align=align)

def shell(x,radius,up,fill):
    rect(x-radius-e,base-e,2*(radius+e),up-base+2*e,"#FAFCFE",hatch,.65,"////")
    rect(x-radius,base,2*radius,up-base,fill,A,1.2,z=3)

def mm(dist):
    return f"{1000*dist:.1f}".replace(".",",")

# Títulos de las vistas.
for x,label in [(145,"Fermentador"),(436,"Depósito de glicol")]:
    txt(x,407,label,11,A,bold=True)
line([(8,392),(286,392)],C,.7)
line([(307,392),(592,392)],C,.7)
line([(296,38),(296,386)],"#BFD1E2",.65)
# Tanque en corte longitudinal y zona activa de intercambio.
shell(cx,r,top,"white")
rect(cx-r+1,base+1,2*r-2,water-base-1,liquid,"none",0,z=4)
for x in [cx-r-5,cx+r]:
    rect(x,base,5,jacket-base,C,B,.65,z=5)
line([(cx-r,water),(cx+r,water)],"#A76F1D",1.2)
txt(cx,(water+top)/2,"20 L libres",9.1,G)
txt(cx,218,"Cerveza",9.5)
txt(cx,196,"100 L",11.4,A,bold=True)
dvert(52,cx-r-1,base,water,mm(hb)+"  ·  líquido")
dvert(239,cx+r+5,base,jacket,mm(hj)+"  ·  chaqueta")
diameter(cx,r,"Ø 360")
leader([(cx+r+2.5,jacket-10),(223,341),(278,341)],"1,05 m²",align="right")
# Sección del depósito y planta que indica el aislamiento periférico.
shell(gx,R,glycol,ice)
txt(gx,144,"Glicol",9.5)
txt(gx,122,"70 L",11.4,A,bold=True)
dvert(537,gx+R+1,base,glycol,mm(hg))
diameter(gx,R,"Ø "+mm(2*rg))
a.add_patch(Circle((gx,gy),R+e,fc="#FAFCFE",ec=hatch,hatch="////",lw=.65))
a.add_patch(Circle((gx,gy),R,fc=ice,ec=A,lw=1.15))
for dx,dy in [(R+e+9,0),(0,R+e+9)]:
    line([(gx-dx,gy-dy),(gx+dx,gy+dy)],G,.5,(0,(8,3,1.8,3)))
# Radio interior y espesor de aislamiento en planta.
angle=math.radians(134)
c,t=math.cos(angle),math.sin(angle)
p=(gx+R*c,gy+R*t)
line([(gx,gy),p,(365,356),(312,356)],B,.72)
head(*p,-c,-t)
txt(313,368,"R "+mm(rg),9.2,B,align="left")
leader([(gx+(R+e/2)*.86,gy+(R+e/2)*.51),(519,356),(590,356)],"Aislamiento",align="right")
txt(554,343,"50 mm",9.3,B)
rect(gx-24,252,48,18,ice,"none",0,z=8)
txt(gx,261,"Planta",9.1,G)
# Convenciones y alcance.
line([(8,27),(592,27)],"#BFD1E2",.7)
txt(300,12,"Cotas en mm   ·   Geometría de diseño térmico   ·   Sin validez constructiva",8.9,G)
for ext in ("pdf","png"):
    f.savefig(out/("geometria."+ext),dpi=300,facecolor="white")
plt.close(f)
