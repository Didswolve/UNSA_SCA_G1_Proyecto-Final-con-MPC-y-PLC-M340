#!/usr/bin/env python3
"""Comprobación independiente del subsistema térmico, sin reguladores.

Desde cualquier directorio: python ruta/a/src/comprobacion.py
Requiere numpy, scipy, matplotlib. Las salidas son relativas al directorio
del repositorio. Los datos de partida se documentan en la tabla de
parámetros de la planta del informe. No se necesitan archivos privados.
"""
from pathlib import Path
import csv
import os
import tempfile
import logging

os.environ.setdefault("MPLCONFIGDIR", str(Path(tempfile.gettempdir()) / "mpc_termo_mpl"))
os.environ.setdefault("XDG_CACHE_HOME", str(Path(tempfile.gettempdir()) / "mpc_termo_cache"))
import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
from matplotlib import ticker
logging.getLogger("fontTools.ttLib.tables._h_e_a_d").setLevel(logging.ERROR)
import numpy as np
from scipy.integrate import solve_ivp

ROOT = Path(__file__).resolve().parents[1]
RESULTADOS = ROOT / "resultados"
FIGURAS = ROOT / "figuras"
CB, CG, CE = 400000., 251664.5, 10000.     # J/K
UB, UG, KE = 2.222, 1., 47.443             # W/K
ETA, TA, TC, AUX = 0.2701, 20., 313.15, 30. # 1, °C, K, W
TB, TG = -1.5, -20.                         # °C
QJ = UB * (TA - TB)
Q0 = QJ + UG * (TA - TG) + AUX
TE = TG + 273.15 - Q0 / KE                  # K
P0 = Q0 * (TC - TE) / (ETA * TE)            # W
# (duración en segundos, incremento de Qj en W, incremento de P en W)
TRAMOS = [(7200, .2*QJ, 0.), (3600, 0., 0.), (7200, 0., 25.), (25200, 0., 0.)]
PASOS = [120., 60., 30., 15., 7.5]
FACTORES = [.5, 1., 2.]


def guardar(archivo, nombres, filas):
    with (RESULTADOS / archivo).open("w", encoding="utf-8", newline="") as f:
        w = csv.writer(f)
        w.writerow(nombres.split())
        w.writerows(filas)


def flujos(x, dp):
    # Incrementos con respecto al equilibrio. La forma de dqe evita
    # restar dos potencias similares al evaluar la ley de Carnot reducida.
    b, g, e = x
    dge = KE * (g - e)
    dqe = ETA * (dp*(TE+e) + P0*TC*e/(TC-TE)) / (TC-TE-e)
    exterior = -UB*b - UG*g - dqe
    return dge, dqe, exterior


def derivada(x, dq, dp, ce):
    b, g, _ = x
    dge, dqe, _ = flujos(x, dp)
    return np.array([(-UB*b-dq)/CB, (dq-UG*g-dge)/CG, (dge-dqe)/ce])


def referencia(ce, fino=False):
    """Solución por intervalos. El estado es continuo en los cambios de mando."""
    t, x, tramos = 0., np.zeros(3), []
    for dur, dq, dp in TRAMOS:
        sol = solve_ivp(lambda t, y: derivada(y, dq, dp, ce), (t, t+dur), x,
                        method="DOP853", dense_output=True, atol=1e-15 if fino else 1e-14,
                        rtol=3e-14 if fino else 2e-13, max_step=15 if fino else 60)
        if not sol.success:
            raise RuntimeError(sol.message)
        tramos.append(sol.sol)
        x = sol.y[:, -1]
        t += dur
    return tramos


def evaluar(ref, paso):
    t = 0.
    segmentos = [np.zeros((1, 3))]
    for (dur, _, _), sol in zip(TRAMOS, ref):
        tiempos = t + np.arange(1, int(dur/paso)+1)*paso
        segmentos.append(sol(tiempos).T)
        t += dur
    return np.vstack(segmentos)


def rk4(ce, paso):
    C = np.array([CB, CG, ce])
    x = np.zeros(3)
    integral = trapecio = t = 0.
    datos = [[t, *x, 0., 0., 0., 0., 0., 0.]]
    for dur, dq, dp in TRAMOS:
        assert dur % paso == 0
        for _ in range(int(dur / paso)):
            f = lambda y: derivada(y, dq, dp, ce)
            k1 = f(x)
            x2 = x + .5*paso*k1
            k2 = f(x2)
            x3 = x + .5*paso*k2
            k3 = f(x3)
            x4 = x + paso*k3
            k4 = f(x4)
            w1, w2, w3, w4 = [flujos(v, dp)[2] for v in (x, x2, x3, x4)]
            x = x + (paso/6.)*(k1 + 2.*k2 + 2.*k3 + k4)
            dge, dqe, wfin = flujos(x, dp)
            integral += (paso/6.)*(w1 + 2.*w2 + 2.*w3 + w4)
            trapecio += .5*paso*(w1 + wfin)
            t += paso
            U = C @ x
            datos.append([t, *x, dge, dqe, wfin, U, U-integral, U-trapecio])
    return np.array(datos)


def dibujar(nombre, ejes, xlabel, ylabel, log=False):
    fig, ax = plt.subplots(figsize=(5.8, 3.5), layout="constrained")
    if log:
        ax.set_xscale("log", base=2)
        ax.set_yscale("log")
        ax.set_xticks(PASOS, ["120", "60", "30", "15", "7,5"])
    else:
        def coma(x, _):
            return f"{x:g}".replace(".", ",").replace("-", "−")
        ax.xaxis.set_major_formatter(ticker.FuncFormatter(coma))
        ax.yaxis.set_major_formatter(ticker.FuncFormatter(coma))
    colores = ["#102C57", "#377DC3", "#1C733C", "#7D2D9B"]
    for i, (x, y, ley) in enumerate(ejes):
        estilo = ["-", "--", "-.", ":"][i]
        marker = ["o", "s", "^", "D"][i] if log else None
        ax.plot(x, y, label=ley, color=colores[i], linestyle=estilo, lw=1.45,
                marker=marker, markersize=4.7, markerfacecolor="white")
    ax.margins(x=.035 if log else 0, y=.105)
    ax.spines[["top", "right"]].set_visible(False)
    ax.grid(True, lw=.55, color="#BED4EB")
    ax.legend(loc="best", fontsize=9.7, frameon=False)
    ax.set_xlabel(xlabel)
    ax.set_ylabel(ylabel)
    fig.savefig(FIGURAS / (nombre + ".png"), dpi=320, facecolor="white")
    fig.savefig(FIGURAS / (nombre + ".pdf"), metadata={"CreationDate": None})
    plt.close(fig)


def main():
    RESULTADOS.mkdir(exist_ok=True)
    FIGURAS.mkdir(exist_ok=True)
    guardar("verbase.csv", "Tb_C Tg_C Te_K Qj_W Qge_W P_W", [[TB, TG, TE, QJ, Q0, P0]])
    guardar("verentradas.csv", "duracion_s incremento_Qj_W incremento_P_W", TRAMOS)
    # Contraste analítico para el tanque y constante de tiempo de evaporación
    # con glicol y potencia fijos.
    geq = ETA*P0*TC / (TC-TE)**2
    tb2 = -(TRAMOS[0][1]/UB) * (-np.expm1(-UB*TRAMOS[0][0]/CB))
    guardar("verescalas.csv", "tau_b_h derivada_Qe_W_K tau_e_s dTb_2h_K dE_chaqueta_kJ dE_compresor_kJ",
            [[CB/UB/3600, geq, CE/(KE+geq), tb2, TRAMOS[0][1]*TRAMOS[0][0]/1000,
              TRAMOS[2][2]*TRAMOS[2][0]/1000]])
    resumen, series, dinamica = [], {}, []
    for factor in FACTORES:
        ce = CE*factor
        ref = referencia(ce)
        discrepancia = np.max(np.abs(evaluar(ref, 7.5)-evaluar(referencia(ce, True), 7.5)))
        anterior = None
        for paso in PASOS:
            sim = rk4(ce, paso)
            err = np.abs(sim[:, 1:4] - evaluar(ref, paso))
            maximo = err.max()
            p = np.log2(anterior/maximo) if anterior is not None else ""
            anterior = maximo
            resumen.append([factor, paso, *err.max(axis=0), maximo, p, np.max(abs(sim[:, 8])),
                            np.max(abs(sim[:, 9])), discrepancia])
            if paso == 30.:
                assert abs(sim[int(7200/paso),1]-tb2)<1e-12
                series[factor] = sim
                guardar("verhistoria"+str(int(factor*100))+".csv",
                        "t_s dTb_K dTg_K dTe_K dQge_W dQe_W Wext_W U_J Rrk_J Rtrap_J", sim)
                for t in [7200, 10800, 10830, 11100, 11400, 12600, 18000, 43200]:
                    y = sim[int(t/paso)]
                    dinamica.append([factor, t, *y[1:8]])
    guardar("verpasos.csv", "factor_Ce paso_s err_b_K err_g_K err_e_K err_max_K orden "
            "Rrk_max_J Rtrap_max_J discrepancia_referencias_K", resumen)
    guardar("verinstantes.csv", "factor_Ce t_s dTb_K dTg_K dTe_K dQge_W dQe_W Wext_W U_J", dinamica)
    # Los flujos en los ficheros de historia son valores al final de cada paso
    # con las entradas de dicho paso. En t=0 se guarda el equilibrio previo.
    # En el instante de conmutación se toma para la gráfica el flujo por la derecha.
    sim = series[1.]
    idx = (sim[:, 0]>=10800) & (sim[:, 0]<=12600)
    minutos = (sim[idx, 0]-10800)/60.
    ge, qe, _ = flujos(sim[idx, 1:4].T, 25.)
    guardar("verflujos.csv", "min_desde_escalon dQge_W dQe_W almacenamiento_W",
            zip(minutos, ge, qe, ge-qe))
    plt.rcParams.update({"font.family":"serif", "font.serif":["Latin Modern Roman", "cmr10"],
                        "font.size":10, "mathtext.fontset":"cm", "pdf.fonttype":3,
                        "axes.formatter.use_mathtext":True})
    dibujar("verrespuesta", [(sim[:, 0]/3600., sim[:, i+1], nombre) for i, nombre in
        enumerate(["Cerveza", "Glicol", "Evaporador"])], "Tiempo (h)", "Variación de temperatura (K)")
    dibujar("verflujos", [(minutos, ge, r"$\Delta Q_{ge}$"), (minutos, qe, r"$\Delta Q_e$"),
        (minutos, ge-qe, r"$C_e\,\mathrm{d}T_e/\mathrm{d}t$")],
        "Tiempo desde el cambio de potencia (min)", "Variación de flujo térmico (W)")
    ley = ["5 kJ/K", "10 kJ/K", "20 kJ/K"]
    dibujar("verpaso", [(PASOS, [r[5] for r in resumen if r[0]==v], r"$C_e$ = "+ley[i])
            for i, v in enumerate(FACTORES)], "Paso de integración (s)", "Error máximo (K)", log=True)
    dibujar("verenergia", [(series[v][:, 0]/3600, series[v][:, 9], r"$C_e$ = "+ley[i])
            for i, v in enumerate(FACTORES)], "Tiempo (h)", "Residuo con trapecios (J)")
    assert all(r[7]<0.01 for r in resumen)
    assert all(r[5]<1e-3 for r in resumen if r[1]==30)
    print("15 integraciones RK4 y 6 referencias DOP853 completadas.")


if __name__ == "__main__":
    main()
