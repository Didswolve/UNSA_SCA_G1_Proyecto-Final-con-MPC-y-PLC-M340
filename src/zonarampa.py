"""Genera figuras/detalle.pdf a partir del lote de 240 h del caso 5.

El gráfico recoge el inicio del enfriamiento y la carga de 100 W aplicada
al glicol entre las horas 130 y 138. Se comparan el MPC y el PI con medidas.
Ejecutar con Python, NumPy y Matplotlib. Las rutas se resuelven desde src/.
"""
from pathlib import Path

import matplotlib
import numpy as np

matplotlib.use("Agg")
from matplotlib import pyplot as plt, ticker

RAIZ = Path(__file__).resolve().parents[1]
ENTRADA = RAIZ / "datos" / "matlab_caso_5.csv"
SALIDA = RAIZ / "figuras" / "detalle.pdf"
PERIODO_S = 30
DURACION_H = 240
LIMITE_C = 0.15
ESTILO = {
    "font.family": "serif",
    "font.serif": ["Latin Modern Roman", "DejaVu Serif"],
    "font.size": 10,
    "mathtext.fontset": "cm",
    "pdf.fonttype": 42,
    "axes.spines.top": False,
    "axes.spines.right": False,
    "axes.edgecolor": "#344765",
    "axes.labelcolor": "#102C57",
    "axes.axisbelow": True,
}


def cargar_lote():
    """Comprueba la continuidad de las muestras y reconstruye el reloj de 30 s."""
    columnas = ("t_h", "ref_C", "Tb_PImed_C", "Tb_MPC_C")
    datos = np.genfromtxt(
        ENTRADA, delimiter=",", names=True, usecols=columnas, encoding="utf-8-sig"
    )
    total = DURACION_H * 3600 // PERIODO_S + 1
    if datos.size != total or any(not np.isfinite(datos[c]).all() for c in columnas):
        raise ValueError("Se requiere un lote de 240 h completo y sin valores ausentes.")
    # El CSV conserva ocho cifras significativas. El índice evita acumular redondeo.
    tiempo = np.arange(total) / (3600 / PERIODO_S)
    if not np.allclose(tiempo, datos["t_h"], rtol=0, atol=5.1e-6):
        raise ValueError("Los instantes del lote no respetan el periodo de 30 s.")
    return tiempo, datos


def dibujar():
    """Representa los errores absolutos y marca sus máximos en el lote."""
    tiempo, datos = cargar_lote()
    fig, eje = plt.subplots(figsize=(5.85, 3.06), layout="constrained")
    eje.axvspan(130, 138, color="#DBEBF9", alpha=0.8, zorder=-3)
    eje.axvline(120, color="#75859F", ls=":", lw=0.95)
    eje.axhline(LIMITE_C, ls="--", color="#944321", lw=1)
    eje.text(141.9, 0.155, "Límite de 0,15 °C", color="#803713", ha="right", fontsize=9)
    eje.text(134, 0.095, "Carga adicional\nde 100 W", ha="center", color="#235894", fontsize=9.6)
    eje.yaxis.set_major_formatter(
        ticker.FuncFormatter(lambda valor, _: f"{valor:.2f}".replace(".", ","))
    )
    eje.grid(axis="y", color="#D1DCEB", lw=0.52)
    series = [
        ("Tb_PImed_C", "PI con medidas", "#245B88", "-", -0.001),
        ("Tb_MPC_C", "MPC", "#007369", (0, (4, 1.1)), 0.011),
    ]
    for columna, nombre, color, trazo, ajuste in series:
        error = np.abs(datos[columna] - datos["ref_C"])
        indice = np.argmax(error)
        instante, maximo = tiempo[indice], error[indice]
        eje.plot(tiempo, error, color=color, lw=1.6, ls=trazo, label=nombre)
        eje.scatter(instante, maximo, color=color, s=25, edgecolors="white", lw=0.7, zorder=5)
        eje.annotate(
            f"{maximo:.4f} °C".replace(".", ","),
            xy=(instante, maximo),
            xytext=(instante + 2.1, maximo + ajuste),
            arrowprops={"arrowstyle": "-", "color": color, "linewidth": 0.8},
            fontsize=9.5,
            color=color,
        )

    eje.set(
        xlim=(118, 142), ylim=(-0.002, 0.196),
        ylabel="Error absoluto de cerveza (°C)", xlabel="Tiempo de proceso (h)",
        xticks=np.arange(118, 143, 2), yticks=np.arange(0, 0.19, 0.03),
    )
    eje.legend(ncol=2, loc="lower center", bbox_to_anchor=(0.5, 1), frameon=False, fontsize=10)
    SALIDA.parent.mkdir(exist_ok=True)
    fig.savefig(SALIDA, metadata={"CreationDate": None})
    plt.close(fig)


if __name__ == "__main__":
    with plt.rc_context(ESTILO):
        dibujar()
