#!/usr/bin/env python3
"""Resolución del intercambio de la mezcladora. Cálculo estático y equivalente térmico.

Ejecutar con Python, NumPy y Matplotlib. Todos los datos se calculan a partir del
modelo nominal y de las escalas de las palabras del ensayo. Son ejemplos analíticos,
sin lecturas adquiridas ni ejecución de MATLAB o del programa del M340.
"""
from pathlib import Path
import csv
import math
import os
import tempfile

os.environ.setdefault("MPLCONFIGDIR", str(Path(tempfile.gettempdir()) / "mpc_res_mpl"))
os.environ.setdefault("XDG_CACHE_HOME", str(Path(tempfile.gettempdir()) / "mpc_res_cache"))
import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
from matplotlib import ticker
import numpy as np

BASE = Path(__file__).resolve().parents[1]
FOLDER = BASE / "figuras"
OUTPUT = BASE / "resultados"
CD = 0.2 * 3370.37                      # W/K
EPS = -math.expm1(-210.0 / CD)         # efectividad
UB, CB = 2.222, 400000.0               # W/K, J/K
TG, TA = -20.0, 20.0                   # °C
DA, DT = 1e-5, 1e-3                    # fracción por cuenta y °C por cuenta
BETA = -math.expm1(-UB * 30 / CB) / UB # K/W, residuo de potencia constante
NAVY, BLUE, GREEN, PURPLE, GRID = "#102C57", "#377DC3", "#1C733C", "#7D2D9B", "#BED4EB"
plt.rcParams.update({
    "font.family": "serif", "font.serif": ["Latin Modern Roman", "DejaVu Serif"],
    "mathtext.fontset": "cm", "font.size": 10.0, "legend.fontsize": 9.3,
    "axes.spines.top": False, "axes.spines.right": False, "axes.edgecolor": NAVY,
    "pdf.fonttype": 42, "lines.linewidth": 1.6, "axes.axisbelow": True,
})


def apertura(q, diferencia):
    return EPS * q / (CD * EPS * diferencia - (1.0 - EPS) * q)


def calor(alfa, diferencia):
    return CD * EPS * diferencia * alfa / (EPS + (1.0 - EPS) * alfa)


def calcular(serie, tb, q, hora=None):
    # Para aislar la salida se mantiene fija la temperatura al redondear el mando.
    d = tb - TG
    a = apertura(q, d)
    k = math.floor(a / DA + .5)   # para órdenes positivas, empate al valor superior
    qw = calor(k * DA, d)
    dq = qw - q
    limite_a = CD * d * DA / 2
    limite_t = q * DT / (d - DT)
    total = limite_t + limite_a
    assert d > DT and 0 <= a <= 1 and 0 <= k <= 32767
    assert math.isclose(calor(a, d), q, rel_tol=1e-13)
    assert abs(dq) <= limite_a + 1e-12
    # Prueba independiente de la cota al perturbar la diferencia térmica.
    for signo in (-1, 1):
        aw = apertura(q, d + signo * DT)
        kr = math.floor(aw / DA + .5)
        assert abs(calor(kr * DA, d) - q) <= total + 1e-12
    return dict(serie=serie, hora_rampa=hora, Tb_C=tb, Tg_C=TG, diferencia_K=d,
                pedido_W=q, alfa_ideal=a, cuentas=k, realizado_W=qw,
                residuo_W=dq, equivalente_30s_uK=-BETA * dq * 1e6,
                limite_alfa_W=limite_a, limite_temperaturas_W=limite_t,
                limite_total_W=total, limite_30s_uK=total * BETA * 1e6)


def ejes(x, y):
    fig, ax = plt.subplots(figsize=(5.8, 3.25), layout="constrained")
    ax.grid(color=GRID, lw=0.55)
    ax.set(xlabel=x, ylabel=y)
    def etiqueta(v, pos):
        return f"{v:g}".replace(".", ",").replace("-", "−")
    ax.xaxis.set_major_formatter(ticker.FuncFormatter(etiqueta))
    ax.yaxis.set_major_formatter(ticker.FuncFormatter(etiqueta))
    return fig, ax


def guardar(fig, ax, nombre, columnas):
    ax.legend(loc="lower center", bbox_to_anchor=(0.5, 1.005), ncol=columnas,
              frameon=False, columnspacing=1.2, handlelength=2.4)
    for ext in ("pdf", "png"):
        fig.savefig(FOLDER / f"{nombre}.{ext}", dpi=330)
    plt.close(fig)


def main():
    FOLDER.mkdir(exist_ok=True)
    OUTPUT.mkdir(exist_ok=True)
    ejemplos = [
        calcular("mantenimiento_13", 13., (TA - 13) * UB),
        calcular("aporte_29p3", 13., (TA - 13) * UB + 29.3),
        calcular("mantenimiento_frio", -1.5, (TA + 1.5) * UB),
    ]
    q = np.linspace(44.2, 45.4, 1201)
    escalas = [[calcular("barrido", t, float(x)) for x in q] for t in [13., -1.5]]
    t = np.linspace(0., 24., 289)
    rampa = []
    for h in t:
        tb = 13. - 14.5 * h / 24.
        pedido = CB * 14.5 / 86400. + UB * (TA - tb)
        rampa.append(calcular("rampa_ideal", float(tb), float(pedido), float(h)))
    with (OUTPUT / "resolucion.csv").open("w", newline="", encoding="utf-8") as f:
        w = csv.DictWriter(f, fieldnames=ejemplos[0].keys())
        w.writeheader()
        for serie in [ejemplos, *escalas, rampa]:
            w.writerows(serie)

    fig, ax = ejes("Extracción solicitada (W)", "Extracción con la mezcla codificada (W)")
    ax.plot(q, q, color=PURPLE, lw=1.2, ls=":", label="Ideal")
    for datos, etiqueta, color, estilo in zip(escalas, ["13 °C", "−1,5 °C"], [NAVY, GREEN], ["-", "--"]):
        ax.step(q, [u["realizado_W"] for u in datos], where="mid", label=etiqueta,
                color=color, ls=estilo)
    ax.set(xlim=(44.2, 45.4), ylim=(44.1, 45.5))
    guardar(fig, ax, "resolniveles", 3)

    fig, ax = ejes("Tiempo desde el inicio de la rampa (h)", "Cota del error de extracción (mW)")
    ax.plot(t, [1000 * u["limite_alfa_W"] for u in rampa], color=NAVY, label="Fracción de mezcla")
    ax.plot(t, [1000 * u["limite_temperaturas_W"] for u in rampa], color=GREEN,
            ls="--", label="Temperaturas de entrada al cálculo")
    ax.set_yscale("log")
    ax.set(xlim=(0, 24), xticks=np.arange(0, 25, 3), ylim=(2., 135.))
    ax.set_yticks([2, 3, 4, 5, 6, 10, 20, 30, 40, 60, 80, 100])
    ax.yaxis.set_major_formatter(ticker.FuncFormatter(lambda v, _: f"{v:g}"))
    ax.yaxis.set_minor_formatter(ticker.NullFormatter())
    guardar(fig, ax, "resolrampa", 2)


if __name__ == "__main__":
    main()
