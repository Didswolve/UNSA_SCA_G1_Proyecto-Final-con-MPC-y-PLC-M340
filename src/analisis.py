"""Comparación de las simulaciones de MATLAB, pruebas de ejecución y cálculos de diseño."""
from pathlib import Path
import numpy as np
import csv
import matplotlib
matplotlib.use('Agg')
from matplotlib import pyplot as plt, ticker, font_manager
from cycler import cycler
base=Path(__file__).resolve().parents[1]
res=base/'resultados'
fig=base/'figuras'
for p in [res,fig]: p.mkdir(exist_ok=True)
def read(n):
    with (base/'datos'/(n+'.csv')).open(encoding='utf-8') as f: return list(csv.DictReader(f))
def write(n,h,*a):
    with (res/(n+'.csv')).open('w',encoding='utf-8',newline='') as f:
        w=csv.writer(f);w.writerow(h.split());w.writerows(zip(*a))
def nums(rows,key):return np.array([float(r[key]) for r in rows])
navy,blue,green,purple,grid='#102C57','#377DC3','#1C733C','#7D2D9B','#BED4EB'
colors=[navy,blue,green,purple]
plt.rcParams.update({'font.family':'serif','font.serif':['Latin Modern Roman','DejaVu Serif'],'mathtext.fontset':'cm','font.size':10,'legend.fontsize':9.3,'axes.spines.top':False,'axes.spines.right':False,'axes.edgecolor':navy,'axes.prop_cycle':cycler(color=colors)+cycler(linestyle=['-','--','-.',':']),'pdf.fonttype':42,'lines.linewidth':1.6,'axes.axisbelow':True})
def canvas(x,y,h=3.25):
    f,a=plt.subplots(figsize=(5.8,h),layout='constrained')
    a.grid(color=grid,lw=.55);a.set_xlabel(x);a.set_ylabel(y)
    return a
def save(a,n,col=1,legend=True):
    if legend:a.legend(loc='lower center',bbox_to_anchor=(.5,1.005),ncol=col,frameon=False,columnspacing=1.3,handlelength=2.4)
    for ax in (a.xaxis,a.yaxis):
        if ax.get_scale()=='linear' and isinstance(ax.get_major_formatter(),ticker.ScalarFormatter):
            ax.set_major_formatter(ticker.FuncFormatter(lambda v,i:f'{v:g}'.replace('.',',').replace('-','−')))
    for ext in ('.pdf','.png'):a.figure.savefig(fig/(n+ext),dpi=330)
    plt.close(a.figure)
def curves(n,x,data,labx,laby,fields):
    ax=canvas(labx,laby,3.5)
    for title,y in data:ax.plot(x,y,label=title)
    write(n,fields,x,*[z[1] for z in data])
    save(ax,n,2 if len(data)>=3 else len(data))
x=np.linspace(15,30,61)
curves('cargas',x,[('Fermentación sin aporte interno',2.222*(x-13)),('Frío a −1,5 °C',2.222*(x+1.5)),('Fermentación con 29,3 W',2.222*(x-13)+29.3)],'Temperatura ambiente (°C)','Potencia de la chaqueta (W)','Ta_C Q13_W Qfrio_W Qpico_W')
x=np.linspace(0,24,97)
curves('rampa',x,[(f'Ambiente a {ta} °C',4e5*14.5/86400+2.222*(ta-13+14.5*x/24)) for ta in (15,20,30)],'Tiempo desde el inicio de la rampa (h)','Extracción de calor (W)','tiempo_h Q15_W Q20_W Q30_W')
x=np.linspace(0,.02,101);cd=.2*3370.37;eps=1-np.exp(-210/cd)
curves('chaqueta',x,[(f'Cerveza a {v} °C'.replace('.',','),cd*eps*x/(x+(1-x)*eps)*(v+20)) for v in (13,-1.5)],'Fracción de glicol frío (adimensional)','Calor extraído (W)','alfa Q13_W Qfrio_W')
x=np.linspace(35,45,101)
curves('cop',x,[(rf'$\eta$ al {v} %',v/100*.2701*243.15/(x+30)) for v in [80,100,120]],'Temperatura de condensación (°C)','COP frigorífico (adimensional)','Tc_C COP80 COP100 COP120')
x=np.logspace(-7,0,351);s=1j*x
ax=canvas('Frecuencia angular (rad/s)','Magnitud (dB)')
we=[20*np.log10(np.abs(z)) for z in ((s/2+1/1200)/(s+.001/1200),np.full_like(x,.1),(s/.002+.1)/(s/.02+1))]
for i,z in enumerate(we,1):ax.semilogx(x,z,label=f'$W_{i}$')
write('pesos','omega_rad_s W1_dB W2_dB W3_dB',x,*we);save(ax,'pesos',3)
x=np.arange(61)
curves('modos',x,[('$0{,}719^n$',100*.719**x),('$0{,}963^n$',100*.963**x)],'Pasos de 30 s','Fracción del error inicial (%)','paso rapido_pct lento_pct')
ax=canvas('Tiempo previsto (min)','Bloque de control',2.75)
d=np.array([5,5,10,20,80]);start=np.cumsum(d)-d
for i,v in enumerate(d):
    ax.barh(5-i,v,left=start[i],color=colors[i%4],height=.54)
    ax.text(start[i]+v+1 if i<4 else 80,5-i,str(v)+' min',va='center',ha='left' if i<4 else 'center',color=navy if i<4 else 'white')
ax.set(yticks=range(1,6),yticklabels=list('54321'),xlim=(0,120))
save(ax,'bloques',legend=False)
rows=read('lineal')
ax=canvas('Error relativo (%)','Escalón')
for i in range(2):ax.scatter(nums(rows,'relativo_pct')[4*i:4*i+4],np.arange(4)+(.08 if i else -.08),color=colors[i],marker=['o','^'][i],label=rows[i*4]['regimen'])
ax.set_yticks(range(4),[r['escalon'] for r in rows[:4]]);ax.invert_yaxis();ax.axvline(5,ls=':',lw=1.7,color=purple,label='Límite');ax.set_xlim(0,5.3);save(ax,'lineal',3)
# Se utiliza el resumen de MATLAB antes de redondear las cifras impresas.
with (res/'comparacion_mpc_hinf.csv').open(encoding='utf-8-sig',newline='') as f:
    resultados={(int(r['Caso']),r['Control']):r for r in csv.DictReader(f)}
k=np.arange(1,6)
def serie(control,campo):
    return np.array([float(resultados[i,control][campo]) for i in k])
p0,p1,m=[serie(c,'ErrTbMax_C') for c in ('PI + Hinf','PI + Hinf, solo medidas','MPC + Hinf')]
ep,em=[serie(c,'Energia_kWh') for c in ('PI + Hinf','MPC + Hinf')]
re=100*(1-m/p1);en=100*(1-em/ep)
write('comparacion','caso reduccion_error_pct diferencia_kWh diferencia_pct margen_MPC_C PI_medio_W MPC_medio_W diferencia_picos_C margen_PI_medidas_C',k,re,ep-em,en,.15-m,ep/.24,em/.24,p1-m,.15-p1)
ax=canvas('Error máximo de la cerveza (°C)','Caso',3.6);ax.set_xscale('log')
for i,(lab,vals) in enumerate([('PI con estados',p0),('PI con medidas',p1),('MPC',m)]):
    ax.scatter(vals,k+(i-1)*.17,label=lab,marker='o^D'[i],s=28,c=colors[i])
ax.set_yticks(k);ax.invert_yaxis();ax.axvline(.15,ls=':',color=purple,label='Límite de 0,15 °C');ax.set_xlim(.000065,.23);save(ax,'errores',2)
ax=canvas('Energía del compresor (kWh)','Caso',3.8)
for i,(lab,v) in enumerate([('PI con estados',ep),('MPC',em)]):
    bars=ax.barh(k+(i-.5)*.37,v,height=.34,color=colors[i],label=lab,hatch=[None,'///'][i],edgecolor='white',linewidth=.3)
    ax.bar_label(bars,labels=[f'{x:.2f}'.replace('.',',') for x in v],padding=3,fontsize=9)
ax.set_yticks(k);ax.invert_yaxis();ax.set_xlim(0,54);save(ax,'energia',2)
rows=read('ejecucion');ax=canvas('Tiempo de respuesta (ms)','Ensayo',2.8);ax.set_xscale('log')
k=np.arange(4);u=nums(rows,'media_ms');v=nums(rows,'max_ms');ax.hlines(k,u,v,lw=1.5,color=grid)
for i,xx in enumerate([u,v]):
    ax.scatter(xx,k,c=colors[i],marker='o^'[i],label=['Media','Máximo'][i])
    for j,z in enumerate(xx):ax.annotate(str(int(z)),(z,j),xytext=((6 if i else -6),0),textcoords='offset points',ha='left' if i else 'right',va='center')
ax.set_yticks(k,[r['prueba'] for r in rows]);ax.set_xlim(8,2600);ax.set_ylim(3.5,-.5);save(ax,'tiempos',2)
