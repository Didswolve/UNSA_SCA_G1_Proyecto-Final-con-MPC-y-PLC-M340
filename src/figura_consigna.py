"""Compara la referencia aplicada a los cinco lotes y el trabajo calculado."""
import csv
from pathlib import Path

import matplotlib
import numpy as np

matplotlib.use("Agg")
from matplotlib import pyplot as plt
from matplotlib.ticker import FuncFormatter

BASE = Path(__file__).resolve().parents[1]
AZUL, VERDE, GRIS = "#102C57", "#096D73", "#556882"


def numero(x, _=None):
    return f"{x:g}".replace(".", ",").replace("-", "−")


def main():
    rg = np.stack([np.loadtxt(BASE/"datos"/f"matlab_caso_{i}.csv",
                             skiprows=1, delimiter=",", usecols=7) for i in range(1, 6)])
    if rg.shape != (5, 28801) or not (rg == rg[0]).all():
        raise ValueError("Se requieren cinco perfiles de consigna coincidentes")
    k = int(np.flatnonzero(rg[0] == -19)[0])
    if not (rg[:, k:] == -19).all():
        raise ValueError("La consigna abandona el límite superior")
    print(f"Desde K={k}, {k/120:.6f} h. Fracción de muestras a −19 °C "
          f"{(rg[0] == -19).mean():.6%}.")
    with (BASE/"resultados"/"contraste_pi.csv").open(encoding="utf-8") as f:
        contraste = {(int(r["Caso"]), r["Variante"]): float(r["MPC_menos_PI_Wh"])
                     for r in csv.DictReader(f)}
    plt.rcParams.update({"font.family": "serif", "font.serif": ["Latin Modern Roman", "DejaVu Serif"],
                         "mathtext.fontset": "cm", "font.size": 10, "pdf.fonttype": 42,
                         "text.color": AZUL, "axes.labelcolor": AZUL, "axes.edgecolor": GRIS,
                         "xtick.color": AZUL, "ytick.color": AZUL, "axes.spines.top": False,
                         "axes.spines.right": False, "axes.axisbelow": True})
    fig, (a, b) = plt.subplots(1, 2, figsize=(6.8, 2.92), layout="constrained")
    a.grid(color="#D6E2EE", lw=.55)
    a.set(xlim=(0, 5), ylim=(-20.09, -18.89), xticks=range(6),
          yticks=[-20,-19.75,-19.5,-19.25,-19], xlabel="Tiempo de proceso (h)",
          ylabel="Consigna del glicol (°C)")
    a.yaxis.set_major_formatter(FuncFormatter(numero))
    a.plot(np.arange(601)/120, rg[0,:601], color=AZUL, lw=1.7)
    a.axhline(-20, ls="--", color=GRIS)
    a.scatter(k/120,-19,s=26, color=VERDE, zorder=5)
    a.annotate(f"{k//120} h {(k%120)//2:02d} min", (k/120,-19), xytext=(3.91,-19.3),
               ha="center", arrowprops={"arrowstyle":"-", "color": VERDE}, color=VERDE)
    a.text(4.87,-19.96,"PI base, caso 1", color=GRIS, fontsize=9.1, ha="right")
    a.set_title("(a)  Arranque del lote", loc="left", fontsize=10.8, color=AZUL)
    b.set_title("(b)  Diferencia en 240 h", loc="left", fontsize=10.8, color=AZUL)
    b.grid(axis="x", color="#D6E2EE", lw=.6)
    b.axvline(0, color=GRIS,lw=.9)
    y = np.arange(1, 6)
    b.set(xlim=(-.62,5.17),ylim=(5.5,.5),xticks=range(6),yticks=y,
          yticklabels=[f"Caso {i}" for i in y],xlabel=r"$E_{\mathrm{MPC}}-E_{\mathrm{PI}}$ (Wh)")
    b.spines["left"].set_visible(False)
    b.tick_params(axis="y", length=0)
    for i in y:
        delta = contraste[i,"PI_rampa_interfaz"]
        b.hlines(i, 0, delta, lw=2, color=VERDE)
        b.scatter(delta,i,color=VERDE, zorder=3,s=29)
        pos = max(0, delta) + .19
        if delta > 3:
            pos = delta - .28
        b.text(pos, i-.16 if delta>3 else i, f"{delta:+.3f}".replace(".",",").replace("-","−"),
               va="bottom" if delta>3 else "center", ha="right" if delta>3 else "left",color=AZUL)
    for ext in ("pdf","png"):
        fig.savefig(BASE/"figuras"/("consigna_comun."+ext),dpi=240,bbox_inches="tight",pad_inches=.04)
    plt.close(fig)


if __name__ == "__main__":
    main()
