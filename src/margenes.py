"""Genera figuras/margenes.pdf para los cinco casos de MPC con lazo H infinito.

Cada barra expresa el porcentaje utilizado del límite de error de la cerveza,
error del glicol o potencia del compresor. Las cifras se toman del resumen
de MATLAB sin redondeo previo. Las rutas se resuelven desde src/.
"""
import csv
from pathlib import Path

import matplotlib
import numpy as np

matplotlib.use("Agg")
from matplotlib import pyplot as plt

RAIZ = Path(__file__).resolve().parents[1]
ENTRADA = RAIZ / "resultados" / "comparacion_mpc_hinf.csv"
SALIDA = RAIZ / "figuras" / "margenes.pdf"
# Nombre de columna, límite en la unidad de la columna, rótulo y color.
INDICADORES = [
    ("ErrTbMax_C", 0.15, "Error de cerveza", "#153D73"),
    ("ErrTgMax_C", 1.0, "Error de glicol", "#286DA0"),
    ("Pmax_W", 505.67, "Potencia de entrada", "#096D73"),
]
ESTILO = {
    "font.family": "serif",
    "font.serif": ["Latin Modern Roman", "DejaVu Serif"],
    "mathtext.fontset": "cm",
    "font.size": 10.8,
    "axes.spines.top": False,
    "axes.spines.right": False,
    "axes.spines.bottom": False,
    "axes.spines.left": False,
    "axes.edgecolor": "#102C57",
    "axes.axisbelow": True,
    "pdf.fonttype": 42,
}


def leer_casos():
    """Selecciona y ordena únicamente los cinco ensayos de MPC del informe."""
    with ENTRADA.open(encoding="utf-8-sig", newline="") as archivo:
        casos = [fila for fila in csv.DictReader(archivo) if fila["Control"] == "MPC + Hinf"]
    casos.sort(key=lambda fila: int(fila["Caso"]))
    if [int(fila["Caso"]) for fila in casos] != list(range(1, 6)):
        raise ValueError("Se requiere un registro de MPC por cada caso del 1 al 5.")
    if any(int(fila["Cumple"]) != 1 for fila in casos):
        raise ValueError("El resumen no coincide con los cinco casos aceptados del informe.")
    return casos


def dibujar():
    """Usa una escala común de 0 a 100 % en las tres comparaciones."""
    casos = leer_casos()
    fig, ejes = plt.subplots(1, 3, figsize=(6.04, 3.24), sharey=True, layout="constrained")
    posiciones = np.arange(len(casos))
    etiquetas = [f"Caso {fila['Caso']}" for fila in casos]
    for eje, (campo, limite, titulo, color) in zip(ejes, INDICADORES):
        porcentaje = np.array([float(fila[campo]) / limite * 100 for fila in casos])
        if not np.isfinite(porcentaje).all() or np.any((porcentaje < 0) | (porcentaje > 100)):
            raise ValueError(f"Se obtuvo un porcentaje fuera del rango admisible para {campo}.")
        eje.set_xlim(0, 102)
        eje.set_xticks([0, 50, 100], ["0", "50", "100 %"])
        eje.set_yticks(posiciones, etiquetas)
        eje.set_ylim(len(casos) - 0.5, -0.5)
        eje.set_title(titulo, pad=10, color="#102C57", fontsize=11.25, fontweight="bold")
        eje.tick_params(length=0, pad=6, colors="#233A56")
        eje.axvline(50, color="#BED0E2", ls=":", lw=0.65)
        eje.barh(posiciones, [100] * len(casos), 0.52, color="#EBF1F8")
        eje.barh(posiciones, porcentaje, 0.52, color=color)
        for i, valor in enumerate(porcentaje):
            interior = valor >= 61
            eje.text(
                valor - 3.3 if interior else valor + 3.3, i,
                f"{valor:.1f}".replace(".", ","),
                ha="right" if interior else "left", va="center",
                color="white" if interior else "#122E54", fontsize=10,
            )
        eje.axvline(100, color="#8296A9", ls="-", lw=0.55)

    SALIDA.parent.mkdir(exist_ok=True)
    fig.savefig(SALIDA, bbox_inches="tight", pad_inches=0.06, metadata={"CreationDate": None})
    plt.close(fig)


if __name__ == "__main__":
    with plt.rc_context(ESTILO):
        dibujar()
