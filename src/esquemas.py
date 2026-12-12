"""Diagramas funcionales del banco. Todas las coordenadas están en unidades de dibujo."""
from pathlib import Path
import matplotlib as mpl
mpl.use('Agg')
import matplotlib.pyplot as plt
from matplotlib.patches import FancyArrowPatch,Rectangle
import logging
logging.getLogger("fontTools").setLevel(logging.ERROR)
mpl.rcParams.update({'font.family':'serif','font.serif':['Latin Modern Roman','DejaVu Serif'],'mathtext.fontset':'cm','font.size':9.5,'pdf.fonttype':42})
path=Path(__file__).resolve().parents[1]/'figuras'
path.mkdir(exist_ok=True)
A='#102C57';B='#235894';C='#377DC3';D='#1C733C';G='#647382';E='#EEF4FC'
def start(y):
 global f,a
 f,a=plt.subplots(figsize=(6,y/100))
 a.set(ylim=(0,y),xlim=(0,600));a.axis('off');f.subplots_adjust(0,0,1,1)
def finish(key):
 for t in ('.png','.pdf'):f.savefig(path/(key+t),dpi=330,bbox_inches='tight',pad_inches=.02)
 plt.close(f)
def txt(x,y,s,col=A,size=9.5):
 a.text(x,y,s,va='center',ha='center',color=col,size=size)
def box(x,y,w,h,s,dark=False):
 a.add_patch(Rectangle((x-w/2,y-h/2),w,h,lw=1,ec=A if dark else C,fc=A if dark else E))
 txt(x,y,s,'white' if dark else A)
def arrow(coords,col=A,dot=False):
 for i,((x,y),(u,v)) in enumerate(zip(coords,coords[1:])):
  a.add_patch(FancyArrowPatch((x,y),(u,v),arrowstyle='-|>' if i==len(coords)-2 else '-',mutation_scale=10,linewidth=1.2,color=col,linestyle='--' if dot else '-',shrinkA=0,shrinkB=0))
start(301)
for i,(x,s) in enumerate([(64,'Cerveza\n100 L'),(219,'Chaqueta\ny mezcla'),(374,'Glicol\n70 L'),(533,'Bomba\nde calor')]):box(x,192,117,66,s)
for x,v,l in [(123,160,'$Q_j$'),(278,315,'$Q_j$'),(433,474,'$Q_{ge}$')]:
 arrow([(x,192),(v,192)]);txt((x+v)/2,211,l)
for x,lab in [(64,'Fermentación'),(374,'Aportes térmicos'),(533,'$Q_c$ al ambiente')]:
 txt(x,279,lab);arrow([(x,261),(x,226)] if x!=533 else [(x,226),(x,261)],D)
box(292,56,275,84,'Modicon M340\nMPC a 300 s y lazo $H_\\infty$ a 30 s',True)
arrow([(64,158),(64,52),(154,52)],B,True);txt(87,115,'$T_b$',B)
arrow([(375,158),(375,99)],B,True);txt(395,132,'$T_g$',B)
arrow([(219,99),(219,158)],B,True);txt(199,130,'$\\alpha$',B)
arrow([(430,52),(533,52),(533,158)],B,True);txt(553,116,'$P$',B)
finish('proceso')
start(325)
box(117,213,135,92,'MPC\n300 s',True);box(310,271,132,62,'Inversa de la\nmezcladora');box(310,152,132,65,'Regulador\n$H_\\infty$ a 30 s')
box(499,213,142,180,'Planta\nno lineal\n\nTanque, glicol\ny evaporador',True)
box(246,47,161,58,'Observador a 30 s')
arrow([(185,242),(210,242),(210,271),(243,271)]);txt(224,292,'$Q_j$')
arrow([(185,181),(210,181),(210,152),(243,152)]);txt(225,132,'$r_g$')
for y,lab in [(271,'$\\alpha$'),(152,'$P$')]:arrow([(377,y),(427,y)]);txt(402,y+18,lab)
arrow([(499,122),(499,47),(327,47)],D);txt(422,29,'$T_b$, $T_g$',D)
arrow([(418,47),(418,94),(310,94),(310,119)],D);txt(376,108,'$T_g$',D)
arrow([(165,47),(116,47),(116,166)],D);txt(61,86,'Estados\ny cargas',D)
arrow([(116,307),(116,260)]);txt(65,289,'Receta')
finish('lazos')
start(317)
box(105,285,184,46,'MATLAB  ·  planta',True);box(495,285,184,46,'M340  ·  MAST',True)
for x in (105,495):a.plot([x,x],[81,261],color=G,lw=1,ls='--')
for i,(y,lab) in enumerate([(216,'Temperaturas, permisos y muestra $K$'),(165,'Lectura del estado del cálculo'),(110,'Mezcla, potencia, etapa y acuse de $K$')]):
 arrow([(105,y),(495,y)] if i<2 else [(495,y),(105,y)],B if i<2 else D)
 txt(300,y+17,lab,B if i<2 else D)
box(105,48,185,65,'Acuse válido\nAvance de 30 s');box(495,48,185,65,'Protecciones\ny control del lote')
txt(300,46,'Siguiente muestra\n$K+1$',B)
finish('intercambio')
start(282)
ax=a; a.plot([30,570],[160,160],c=A,lw=1.6)
for x,lab in [(30,'0'),(300,'120'),(354,'144'),(570,'240')]:
 a.plot([x,x],[151,169],c=A,lw=1.1);txt(x,132,lab)
a.plot([30,300,354,570],[239,239,180,180],c=C,lw=2)
txt(152,259,'Fermentación a 13 °C');txt(451,207,'Mantenimiento a −1,5 °C')
txt(301,104,'Tiempo de proceso (h)')
a.add_patch(Rectangle((30,40),540,21,ec='none',fc=E));a.add_patch(Rectangle((30,40),67.5,21,ec='none',fc=D))
txt(300,20,'Extensión del lote completo en el simulador del PLC')
arrow([(161,79),(95,63)],D);txt(294,78,'Cada registro largo en el M340 llega a 30 h',D)
finish('cobertura')
