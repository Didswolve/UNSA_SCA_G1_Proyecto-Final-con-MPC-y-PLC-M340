"""Receta del lote y duración de los dos ensayos físicos de 30 horas."""
from pathlib import Path
import logging

import matplotlib as mpl
mpl.use('Agg')
import matplotlib.pyplot as plt
from matplotlib.patches import Rectangle

logging.getLogger("fontTools").setLevel(logging.ERROR)
mpl.rcParams.update({'font.family': 'serif', 'font.serif': ['Latin Modern Roman', 'DejaVu Serif'],
                     'mathtext.fontset': 'cm', 'font.size': 9.5, 'pdf.fonttype': 42})
RUTA = Path(__file__).resolve().parents[1] / 'figuras'
AZUL, CELESTE, VERDE, FONDO = '#102C57', '#377DC3', '#1C733C', '#EEF4FC'


def main():
    RUTA.mkdir(exist_ok=True)
    fig, ax = plt.subplots(figsize=(6, 2.82))
    ax.set(ylim=(0, 282), xlim=(0, 600))
    ax.axis('off')
    fig.subplots_adjust(0, 0, 1, 1)

    def texto(x, y, etiqueta, color=AZUL):
        ax.text(x, y, etiqueta, va='center', ha='center', color=color)

    def posicion(horas):
        return 30 + 540 * horas / 240

    ax.plot([30, 570], [160, 160], c=AZUL, lw=1.6)
    horas = [0, 120, 144, 240]
    for h in horas:
        x = posicion(h)
        ax.plot([x, x], [151, 169], c=AZUL, lw=1.1)
        texto(x, 132, str(h))
    ax.plot([posicion(h) for h in horas], [239, 239, 180, 180], c=CELESTE, lw=2)
    texto(152, 259, 'Fermentación a 13 °C')
    texto(451, 207, 'Mantenimiento a −1,5 °C')
    texto(301, 104, 'Tiempo de proceso (h)')
    for h, color in [(240, FONDO), (30, VERDE)]:
        ax.add_patch(Rectangle((30, 40), posicion(h)-30, 21, ec='none', fc=color))
    texto(300, 20, 'Lote completo en el simulador del PLC')
    ax.annotate('', xy=(95, 63), xytext=(161, 79),
                arrowprops=dict(arrowstyle='-|>', color=VERDE, lw=1.2))
    texto(303, 78, 'Dos registros físicos de 30 h desde el arranque', VERDE)
    for extension in ('.png', '.pdf'):
        fig.savefig(RUTA / ('cobertura' + extension), dpi=330, bbox_inches='tight', pad_inches=.02)
    plt.close(fig)


if __name__ == '__main__':
    main()
