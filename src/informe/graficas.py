# Graficas y cifras del informe. Entrada: datos/*.csv. Salida: figuras/*.pdf y .png, resultados/cifras.json
import csv, json, os, sys
import numpy as np
import matplotlib; matplotlib.use('Agg')
import matplotlib.pyplot as plt
B = sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..')
D, F = os.path.join(B, 'datos'), os.path.join(B, 'figuras'); os.makedirs(F, exist_ok=True)
from matplotlib import font_manager as fm
import logging; logging.getLogger('fontTools').setLevel(logging.ERROR)
LM = r'C:\Program Files\MiKTeX\fonts\opentype\public\lm\lmroman10-regular.otf'   # Latin Modern = Computer Modern con tildes
fam = 'Latin Modern Roman' if any(f.name == 'Latin Modern Roman' for f in fm.fontManager.ttflist) else 'DejaVu Serif'
if os.path.exists(LM): fm.fontManager.addfont(LM); fam = fm.FontProperties(fname=LM).get_name()
plt.rcParams.update({'font.family': fam, 'mathtext.fontset': 'cm',
    'axes.formatter.use_mathtext': True, 'axes.unicode_minus': False, 'font.size': 9.5, 'axes.labelsize': 9.5, 'legend.fontsize': 9,
    'xtick.labelsize': 9, 'ytick.labelsize': 9, 'axes.grid': True, 'grid.color': '#BED4EB', 'grid.linewidth': .6,
    'axes.edgecolor': '#647382', 'lines.linewidth': 1.2, 'legend.frameon': True, 'legend.edgecolor': '#BED4EB',
    'legend.fancybox': False, 'legend.framealpha': 1, 'pdf.fonttype': 3})
from matplotlib.ticker import ScalarFormatter
class FormatoDecimal(ScalarFormatter):
    def __call__(self, x, pos=None):
        return super().__call__(x, pos).replace('.', ',')
def decimales(figura):
    for eje in figura.axes:
        for escala in (eje.xaxis, eje.yaxis):
            if type(escala.get_major_formatter()) is ScalarFormatter:
                escala.set_major_formatter(FormatoDecimal(useMathText=False))

A, C, G, V, M = '#102C57', '#377DC3', '#647382', '#1C733C', '#7D2D9B'
W = 5.75
def leer(n):
    with open(os.path.join(D, n + '.csv'), encoding='utf-8') as f:
        r = csv.reader(f); h = next(r); X = np.array([[float(v or 'nan') for v in q] for q in r])
    return {k: X[:, i] for i, k in enumerate(h)}
def sal(f, n):
    decimales(f); f.tight_layout(pad=.4); f.align_ylabels(); f.savefig(os.path.join(F, n + '.pdf'), bbox_inches='tight', pad_inches=.03); f.savefig(os.path.join(F, n + '.png'), dpi=300, bbox_inches='tight', pad_inches=.03); plt.close(f)
N = {}
def err(t, r): e = t - r; return float(np.abs(e).max()), float(np.sqrt(np.mean(e**2)))

# --- modelo lineal
f, ax = plt.subplots(2, 2, figsize=(W, 4.1), sharex=True)
for i, pn in enumerate(('fermentacion', 'maduracion')):
    for j, (k, tx) in enumerate(((1, r'$Q_j$ +20 %'), (3, r'$P$ +25 W'))):
        d = leer(f'validacion_{pn}_{k}'); a = ax[i, j]
        a.plot(d['t_h'], d['dTb_planta'], color=A, label='$T_b$ planta'); a.plot(d['t_h'], d['dTg_planta'], color=C, label='$T_g$ planta')
        a.plot(d['t_h'], d['dTb_modelo'], '--', color=M, lw=1, label='Modelo'); a.plot(d['t_h'], d['dTg_modelo'], '--', color=M, lw=1)
        a.text(.04, .07 if j else .9, ('Fermentación, ' if i == 0 else 'Frío, ') + tx, transform=a.transAxes, fontsize=9, color=A)
        if i: a.set_xlabel('Tiempo (h)')
        if not j: a.set_ylabel('Cambio (°C)')
for a in ax.flat: a.set_xticks([0, 3, 6, 9, 12])
decimales(f); f.legend(*ax[0, 0].get_legend_handles_labels(), loc='upper center', ncol=3); f.tight_layout(pad=.4, rect=(0, 0, 1, .925)); f.savefig(os.path.join(F, 'g_modelo_lineal.pdf')); f.savefig(os.path.join(F, 'g_modelo_lineal.png'), dpi=300); plt.close(f)

# --- casos MATLAB
E = {}
for c in range(1, 6):
    d = leer(f'matlab_caso_{c}'); E[c] = d
    for k, q in (('PI', 'Tb_PI_C'), ('PImed', 'Tb_PImed_C'), ('MPC', 'Tb_MPC_C')):
        m, r = err(d[q], d['ref_C']); N[f'c{c}_{k}_max'] = m; N[f'c{c}_{k}_rmse'] = r
    for k in ('PI', 'MPC'): N[f'c{c}_{k}_kWh'] = float(np.trapezoid(d[f'P_{k}_W'], d['t_h']) / 1000)
    N[f'c{c}_MPC_Tgmin'], N[f'c{c}_MPC_Tgmax'] = float(d['Tg_MPC_C'].min()), float(d['Tg_MPC_C'].max())
    N[f'c{c}_MPC_Pmax'], N[f'c{c}_MPC_Pmin'] = float(d['P_MPC_W'].max()), float(d['P_MPC_W'].min())
    N[f'c{c}_MPC_Tinmin'] = float(d['Tin_C'].min())
d = E[1]
N['S0'], N['Sfin'], N['Efin'] = float(d['S_gL'][0]), float(d['S_gL'][-1]), float(d['E_gL'][-1])
N['Qfer_max'], N['Qfer_t'] = float(d['Qfer_W'].max()), float(d['t_h'][d['Qfer_W'].argmax()])
N['t_fin_azucar'] = float(d['t_h'][np.argmax(d['S_gL'] <= .13)])
N['Qj_max'], N['Qj_max_t'] = float(d['Qj_W'].max()), float(d['t_h'][d['Qj_W'].argmax()])

f, ax = plt.subplots(2, 1, figsize=(W, 3.7), sharex=True)
ax[0].plot(d['t_h'], d['S_gL'], color=A, label='Sustrato $S$'); ax[0].plot(d['t_h'], d['E_gL'], '--', color=C, label='Etanol $E$')
ax[0].set_ylabel('Concentración (g/L)'); ax[0].legend()
ax[1].plot(d['t_h'], d['Qfer_W'], color=A, label=r'Fermentación $Q_{fer}$'); ax[1].plot(d['t_h'], d['Qj_W'], '--', color=C, label='Chaqueta $Q_j$')
ax[1].set_ylabel('Potencia térmica (W)'); ax[1].set_xlabel('Tiempo (h)'); ax[1].legend(); ax[1].set_xlim(0, 240); sal(f, 'g_proceso')

f, ax = plt.subplots(4, 1, figsize=(W, 5.3), sharex=True)
t = d['t_h']
ax[0].plot(t, d['Tb_MPC_C'], color=C, label='Cerveza, MPC + H$_\\infty$'); ax[0].plot(t, d['ref_C'], '--', color=A, label='Referencia'); ax[0].set_ylabel('$T_b$ (°C)'); ax[0].legend()
ax[1].plot(t, 1000*(d['Tb_PImed_C']-d['ref_C']), '--', color=G, lw=.9, label='PI + H$_\\infty$, mismas medidas'); ax[1].plot(t, 1000*(d['Tb_MPC_C']-d['ref_C']), color=C, lw=.9, label='MPC + H$_\\infty$'); ax[1].set_ylabel('Error (m°C)'); ax[1].legend(loc='lower left')
ax[2].plot(t, d['Tg_PI_C'], '--', color=G, label='PI + H$_\\infty$'); ax[2].plot(t, d['Tg_MPC_C'], color=C, label='MPC + H$_\\infty$'); ax[2].set_ylabel('$T_g$ (°C)'); ax[2].legend(loc='center right')
ax[3].plot(t, d['P_PI_W'], '--', color=G, label='PI + H$_\\infty$'); ax[3].plot(t, d['P_MPC_W'], color=C, lw=1, label='MPC + H$_\\infty$'); ax[3].set_ylabel('$P$ (W)'); ax[3].legend(); ax[3].set_xlabel('Tiempo (h)'); ax[3].set_xlim(0, 240)
f.align_ylabels(); sal(f, 'g_caso1')

# comparacion de errores: puntos en escala logaritmica
f, ax = plt.subplots(figsize=(W, 2.9)); y = np.arange(5)[::-1]
for k, mk, co, lb, dy in (('PI', 's', G, 'PI + H$_\\infty$ (usa estados biológicos simulados)', .2), ('PImed', '^', M, 'PI + H$_\\infty$ (solo medidas)', 0), ('MPC', 'o', A, 'MPC + H$_\\infty$ (solo medidas)', -.2)):
    ax.plot([N[f'c{c}_{k}_max'] for c in range(1, 6)], y + dy, mk, color=co, ms=6, label=lb)
ax.axvline(.15, color=G, ls=':', lw=1.2); ax.text(.16, 4.62, '0,15 °C', fontsize=9, color=G, va='center')
ax.set_xscale('log'); ax.set_xlim(5e-5, .5); ax.set_ylim(-.6, 4.95); ax.set_yticks(y, [f'Caso {c}' for c in range(1, 6)]); ax.set_xlabel('Error máximo de cerveza (°C, escala logarítmica)')
ax.legend(loc='lower center', bbox_to_anchor=(.45, 1.0), ncol=1); sal(f, 'g_casos')

d5 = E[5]; f, ax = plt.subplots(3, 1, figsize=(W, 4.6), sharex=True)
ax[0].plot(d5['t_h'], d5['Ta_C'], color=A); ax[0].set_ylabel('$T_a$ (°C)')
ax[1].plot(d5['t_h'], 1000*(d5['Tb_PImed_C']-d5['ref_C']), '--', color=G, lw=.9, label='PI + H$_\\infty$, mismas medidas'); ax[1].plot(d5['t_h'], 1000*(d5['Tb_MPC_C']-d5['ref_C']), color=C, lw=.9, label='MPC + H$_\\infty$'); ax[1].set_ylabel('Error (m°C)'); ax[1].legend(loc='upper right')
ax[2].plot(d5['t_h'], d5['P_MPC_W'], color=C, lw=.9); ax[2].set_ylabel('$P$ (W)'); ax[2].set_xlabel('Tiempo (h)'); ax[2].set_xlim(0, 240); f.align_ylabels(); sal(f, 'g_caso5')

# --- PLC simulado y PLC real
def plc(n, k):
    q = leer(n); m, r = err(q['Tb_C'], q['ref_C']); n_ = len(q['t_h'])
    N[k+'_max'], N[k+'_rmse'] = m, r; N[k+'_t_max'] = float(q['t_h'][np.abs(q['Tb_C']-q['ref_C']).argmax()])
    N[k+'_Tgmin'], N[k+'_Tgmax'] = float(q['Tg_C'].min()), float(q['Tg_C'].max())
    # En la etapa 4 el último acuse se guarda solo en el archivo de palabras.
    # Cada par de acuses consecutivos delimita un intervalo de 30 s.
    intervalos = len(leer(n + '_palabras')['Ack']) - 1
    if intervalos not in (n_, n_ - 1):
        raise ValueError(f'{n}: cantidad de intervalos incompatible con la serie térmica')
    N[k+'_kWh'] = float(q['P_W'][:intervalos].sum()*30/3.6e6)
    N[k+'_n'] = n_; N[k+'_dTb'], N[k+'_dTg'], N[k+'_dP'] = (float(np.abs(q[a]-d[b][:n_]).max()) for a, b in (('Tb_C','Tb_MPC_C'),('Tg_C','Tg_MPC_C'),('P_W','P_MPC_W')))
    r_ = q['respuesta_ms']; mp = np.arange(n_) % 10 == 0
    N[k+'_resp_media'], N[k+'_resp_max'] = float(r_.mean()), float(r_.max()); N[k+'_resp_p95'], N[k+'_resp_p99'] = map(float, np.percentile(r_, [95, 99]))
    N[k+'_resp_MPC'], N[k+'_resp_sin'] = float(r_[mp].mean()), float(r_[~mp].mean()); N[k+'_MAST'] = float(np.nanmax(q['MAST_max_ms'])); N[k+'_Tbfin'] = float(q['Tb_C'][-1])
    return q
s = plc('plc_simulado_240h', 'sim'); r = plc('plc_real_3h', 'real'); i1 = plc('plc_real_intento_1', 'int1'); i2 = plc('plc_real_intento_2', 'int2')
f, ax = plt.subplots(4, 1, figsize=(W, 5.3), sharex=True); t = s['t_h']
ax[0].plot(t, s['Tb_C'], color=C, label='Cerveza'); ax[0].plot(t, s['ref_C'], '--', color=A, label='Referencia'); ax[0].set_ylabel('$T_b$ (°C)'); ax[0].legend()
ax[1].plot(t, 1000*(s['Tb_C']-s['ref_C']), color=C, lw=.8); ax[1].set_ylabel('Error (m°C)')
ax[2].plot(t, s['Tg_C'], color=C, label='Glicol'); ax[2].plot(t, s['rg_C'], '--', color=A, label='Consigna del MPC'); ax[2].set_ylabel('$T_g$ (°C)'); ax[2].legend(loc='lower right')
ax[3].plot(t, s['P_W'], color=C, lw=1); ax[3].set_ylabel('$P$ (W)'); ax[3].set_xlabel('Tiempo simulado (h)'); ax[3].set_xlim(0, 240); f.align_ylabels(); sal(f, 'g_sim240')
f, ax = plt.subplots(3, 1, figsize=(W, 3.9), sharex=True); n = len(t)
for a, q, b, u, co in ((ax[0], 'Tb_C', 'Tb_MPC_C', '$\\Delta T_b$ (m°C)', A), (ax[1], 'Tg_C', 'Tg_MPC_C', '$\\Delta T_g$ (m°C)', C), (ax[2], 'P_W', 'P_MPC_W', '$\\Delta P$ (W)', G)):
    a.plot(t, (s[q]-d[b][:n])*(1 if q == 'P_W' else 1000), color=co, lw=.8); a.set_ylabel(u)
ax[2].set_xlabel('Tiempo simulado (h)'); ax[2].set_xlim(0, 240); f.align_ylabels(); sal(f, 'g_diferencia')
f, ax = plt.subplots(4, 1, figsize=(W, 5.1), sharex=True); r3 = r; r = i2; t = r['t_h']
ax[0].plot(t, r['Tb_C'], color=C, label='Cerveza'); ax[0].plot(t, r['ref_C'], '--', color=A, label='Referencia'); ax[0].set_ylabel('$T_b$ (°C)'); ax[0].set_ylim(12.98, 13.02); ax[0].legend(loc='upper right', ncol=2)
ax[1].plot(t, 1000*(r['Tb_C']-r['ref_C']), color=C); ax[1].set_ylabel('Error (m°C)')
ax[2].plot(t, r['Tg_C'], color=C, label='Glicol'); ax[2].plot(t, r['rg_C'], '--', color=A, label='Consigna del MPC'); ax[2].set_ylabel('$T_g$ (°C)'); ax[2].legend(loc='lower right')
ax[3].plot(t, r['P_W'], color=C); ax[3].set_ylabel('$P$ (W)'); ax[3].set_xlabel('Tiempo simulado (h)'); ax[3].set_xlim(0, t[-1]); f.align_ylabels(); sal(f, 'g_real30h'); r = r3; t = r['t_h']
f, ax = plt.subplots(figsize=(W, 2.6)); k = np.arange(len(t)); mp = k % 10 == 0
ax.plot(k[~mp], r['respuesta_ms'][~mp], '.', color=C, ms=4, label='Muestra sin MPC'); ax.plot(k[mp], r['respuesta_ms'][mp], '^', color=A, ms=5, label='Muestra con MPC')
ax.set_xlabel('Muestra $K$'); ax.set_ylabel('Tiempo de respuesta (ms)'); ax.set_ylim(0, 125); ax.set_xlim(-3, 403); ax.legend(loc='upper right', ncol=2); sal(f, 'g_respuesta')
q = leer('plc_real_corte_caudal'); w = leer('plc_real_corte_caudal_palabras'); z = slice(80, len(q['t_h'])); k = np.arange(len(q['t_h']))
for j in (98, 99, 100): N[f'corte_K{j}'] = [float(w[c][j]) for c in ('Val100k', 'Pot10', 'Etapa', 'Ack')]
f, ax = plt.subplots(3, 1, figsize=(W, 3.9), sharex=True)
for a, y_, u in ((ax[0], w['Pot10']/10, '$P$ (W)'), (ax[1], w['Val100k']/1000, 'Mezcla $\\alpha$ (%)'), (ax[2], w['Etapa'], 'Etapa')):
    a.step(k[z], y_[z], where='mid', color=C, marker='o', ms=3); a.set_ylabel(u); a.axvline(100, color=M, ls=':', lw=1.2)
ax[2].set_yticks([1, 3, 5]); ax[2].set_xticks(range(80, 101, 5)); ax[0].set_ylim(bottom=-5); ax[2].set_xlabel('Muestra $K$'); f.align_ylabels(); sal(f, 'g_corte')
with open(os.path.join(B, 'resultados', 'cifras.json'), 'w', encoding='utf-8') as out:
    json.dump(N, out, indent=2, allow_nan=False)
    out.write('\n')
for a, b in N.items(): print(a, b if isinstance(b, list) else f'{b:.6g}')
