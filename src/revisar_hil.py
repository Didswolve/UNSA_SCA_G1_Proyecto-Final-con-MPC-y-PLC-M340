#!/usr/bin/env python3
"""Revisa los CSV de Control Expert y M340 sin conectar al PLC.

Uso desde cualquier carpeta: python3 /ruta/al/repositorio/src/revisar_hil.py
Python >= 3.8, solo biblioteca estándar. Cada ensayo tiene una duración y
una secuencia de etapas previstas. El error usa todas las muestras térmicas.
La energía usa la potencia al inicio de cada intervalo de 30 s. En el lote
completo, la última fila de palabras registra el cierre sin muestra térmica.
Los percentiles se interpolan linealmente en la posición (n-1)*p.
"""
from argparse import ArgumentParser
from csv import DictReader, DictWriter
from itertools import groupby
from math import fsum, isfinite, sqrt
from pathlib import Path
from statistics import mean, median, quantiles
from typing import NamedTuple
from warnings import warn

RAIZ = Path(__file__).resolve().parents[1]
PASO_S = 30
PASOS_H = 3600 // PASO_S
PAUSA_MPC_MS = 55


class Ensayo(NamedTuple):
    intervalos: int
    etapa_final: int


# Protocolo del caso nominal. Los dos intentos físicos son tramos independientes.
# Las pruebas de corte conservan el último acuse K=99 al pasar a fallo en K=100.
ENSAYOS = {
    "plc_simulado_240h": Ensayo(240 * PASOS_H, 4),
    "plc_real_3h": Ensayo(400, 1),  # 3 h 20 min
    "plc_real_intento_1": Ensayo(30 * PASOS_H, 1),
    "plc_real_intento_2": Ensayo(30 * PASOS_H, 1),
    "plc_simulado_corte_caudal_1": Ensayo(100, 5),
    "plc_real_corte_caudal": Ensayo(100, 5),
}
ESCALAS = {"Val100k": ("alpha", 100000), "Pot10": ("P_W", 10),
           "Etapa": ("etapa", 1), "Rg1000": ("rg_C", 1000),
           "Ref1000": ("ref_C", 1000), "TMax": ("MAST_max_ms", 1)}


def leer(ruta):
    with ruta.open(encoding="utf-8-sig", newline="") as f:
        filas = [{k: float(v) for k, v in r.items()} for r in DictReader(f)]
    if not filas or not all(isfinite(v) for r in filas for v in r.values()):
        raise ValueError(f"{ruta}: faltan datos o hay valores no finitos")
    return filas


def etapa_prevista(k, ensayo):
    if k == ensayo.intervalos:
        return ensayo.etapa_final
    if k < 120 * PASOS_H:
        return 1
    return 2 if k < 144 * PASOS_H else 3


def verificar(nombre, senal, palabras, base):
    """Contrasta la definición del ensayo con las dos series y su reloj."""
    ensayo = ENSAYOS[nombre]
    m = ensayo.intervalos
    n = m if ensayo.etapa_final == 4 else m + 1
    if len(senal) != n or len(palabras) != m + 1 or len(base) < n:
        raise ValueError(f"{nombre}: se esperan {n} filas térmicas, {m+1} filas de "
                         f"palabras y al menos {n} filas de referencia. Se recibieron "
                         f"{len(senal)}, {len(palabras)} y {len(base)}")
    if senal[0]["Tb_C"] != 13 or senal[0]["Tg_C"] != -20:
        raise ValueError(f"{nombre}: el estado inicial requiere 13 °C y −20 °C")
    for k, p in enumerate(palabras):
        fila = f"{nombre}, K={k}"
        etapa = etapa_prevista(k, ensayo)
        if p["Etapa"] != etapa:
            raise ValueError(f"{fila}: se esperaba la etapa {etapa}")
        acuse = k - 1 if etapa == 5 else k
        if p["Ack"] != acuse:
            raise ValueError(f"{fila}: se esperaba el acuse {acuse}")
        if not all(-32768 <= v <= 32767 and v == int(v) for v in p.values()):
            raise ValueError(f"{fila}: palabra fuera del formato INT del M340")
        if not 0 < p["TMax"] <= 250 or (k and p["TMax"] < palabras[k-1]["TMax"]):
            raise ValueError(f"{fila}: máximo de MAST incompatible con el ensayo")
        # El registro Pot10 se redondea a décimas de W, incluso en el límite de 505,67 W.
        if not 0 <= p["Pot10"] <= 5057 or not 0 <= p["Val100k"] <= 30000:
            raise ValueError(f"{fila}: mando de potencia o mezcla fuera de rango")
        if etapa in (4, 5):
            if p["Pot10"] != 0 or p["Val100k"] != 0:
                raise ValueError(f"{fila}: hay mandos distintos de cero al cierre")
            if etapa == 5 and min(palabras[k-1]["Pot10"], palabras[k-1]["Val100k"]) <= 0:
                raise ValueError(f"{fila}: faltan mandos activos antes del corte")
        elif k and abs(p["Pot10"] - palabras[k-1]["Pot10"]) > 300:
            raise ValueError(f"{fila}: la potencia varió más de 30 W en un paso")
        if not -21000 <= p["Rg1000"] <= -19000 or abs(p["Qd10"]) > 30000:
            raise ValueError(f"{fila}: consigna de glicol o carga fuera de rango")
        # La referencia del PLC está cuantizada en milésimas de grado.
        rampa = min(24, max(0, k/PASOS_H - 120))
        if abs(p["Ref1000"] - (13000 - 14500*rampa/24)) > 0.500001:
            raise ValueError(f"{fila}: referencia distinta de la receta nominal")
        if k >= n:
            continue
        x = senal[k]
        if not x["respuesta_ms"] > 0:
            raise ValueError(f"{fila}: tiempo de respuesta no positivo")
        # El tiempo de la simulación MATLAB está exportado con ocho cifras significativas.
        if abs(x["t_h"]-k/PASOS_H) > 1e-8 or abs(base[k]["t_h"]-k/PASOS_H) > 6e-6:
            raise ValueError(f"{fila}: índice térmico desalineado")
        for campo, (magnitud, escala) in ESCALAS.items():
            if abs(x[magnitud] * escala - p[campo]) > 1e-6:
                raise ValueError(f"{fila}: discrepancia en {campo}")
    if ensayo.etapa_final == 5 and senal[-1]["respuesta_ms"] < PAUSA_MPC_MS:
        ms = senal[-1]["respuesta_ms"]
        warn(f"{nombre}, K={m}: respuesta de {ms:g} ms inferior a la pausa nominal "
             f"de {PAUSA_MPC_MS} ms. Falta identificar la versión de hil_mpc.m usada "
             "en esta captura. Se conserva el tiempo registrado.", stacklevel=2)
    return m


def bloques(indices):
    tramos = []
    for _, grupo in groupby(enumerate(indices), lambda q: q[1]-q[0]):
        puntos = [j for _, j in grupo]
        tramos.append(f"{puntos[0]}-{puntos[-1]}")
    return " ".join(tramos)


def revisar(nombre, datos, base, simulado):
    x = leer(datos / (nombre + ".csv"))
    w = leer(datos / (nombre + "_palabras.csv"))
    m = verificar(nombre, x, w, base)
    n = len(x)
    e = [abs(q["Tb_C"]-q["ref_C"]) for q in x]
    g = [abs(q["Tg_C"]-q["rg_C"]) for q in x]
    lat = [q["respuesta_ms"] for q in x]
    pct = quantiles(lat, n=100, method="inclusive")
    # Se omite en la clasificación la fila de fallo, que carece de un acuse nuevo.
    con = [lat[k] for k in range(n) if k % 10 == 0 and w[k]["Ack"] == k]
    sin = [lat[k] for k in range(n) if k % 10 and w[k]["Ack"] == k]
    potencia = [q["P_W"] for q in x]
    dp = [p - base[k]["P_MPC_W"] for k, p in enumerate(potencia)]
    grandes = [i for i, err in enumerate(e) if err > 0.010]
    campos = ["Tb_C", "ref_C", "Tg_C", "rg_C", "P_W", "alpha", "etapa"]
    comun = sum(all(x[k][c] == simulado[k][c] for c in campos) for k in range(n))
    resultado = dict(
        ensayo=nombre, filas_csv=n, filas_palabras=len(w), intervalos=m, duracion_h=m/PASOS_H,
        etapa_final=int(w[-1]["Etapa"]), ack_final=int(w[-1]["Ack"]),
        P_previa_W=w[-2]["Pot10"]/10, P_final_W=w[-1]["Pot10"]/10,
        alpha_previa=w[-2]["Val100k"]/100000, alpha_final=w[-1]["Val100k"]/100000,
        filas_iguales_simulador_sin_tiempos=comun,
        error_Tb_max_C=max(e), K_error_Tb=e.index(max(e)), rmse_C=sqrt(mean(t*t for t in e)),
        error_Tg_max_C=max(g), K_error_Tg=g.index(max(g)), Tg_min_C=min(r["Tg_C"] for r in x),
        Tg_max_C=max(r["Tg_C"] for r in x), n_sobre_10_mK=len(grandes),
        tramos_sobre_10_mK_inclusivos=bloques(grandes),
        P_min_W=min(potencia[:m]), P_max_W=max(potencia[:m]), P_media_W=mean(potencia[:m]),
        energia_intervalos_kWh=fsum(potencia[:m])/(1000*PASOS_H),
        energia_todas_las_filas_kWh=fsum(potencia)/(1000*PASOS_H),
        delta_Tb_MATLAB_max_C=max(abs(q["Tb_C"]-b["Tb_MPC_C"]) for q,b in zip(x,base)),
        delta_Tg_MATLAB_max_C=max(abs(q["Tg_C"]-b["Tg_MPC_C"]) for q,b in zip(x,base)),
        delta_P_MATLAB_max_W=max(map(abs, dp[:m])),
        delta_E_positiva_Wh=fsum(v for v in dp[:m] if v>0)/PASOS_H,
        delta_E_negativa_Wh=fsum(v for v in dp[:m] if v<0)/PASOS_H,
        delta_E_neta_Wh=fsum(dp[:m])/PASOS_H,
        lat_media_ms=mean(lat), lat_mediana_ms=median(lat), lat_p95_ms=pct[94], lat_p99_ms=pct[98],
        lat_max_ms=max(lat), K_lat_max=lat.index(max(lat)), lat_max_sin_inicio_ms=max(lat[1:]),
        K_lat_max_sin_inicio=1+lat[1:].index(max(lat[1:])), lat_acumulada_s=fsum(lat)/1000,
        n_MPC=len(con), lat_MPC_ms=mean(con), n_ordinarias=len(sin), lat_ordinarias_ms=mean(sin),
        MAST_max_ms=max(r["MAST_max_ms"] for r in x))
    for etapa in (1,2,3):
        ids = [k for k in range(m) if w[k]["Etapa"] == etapa]
        resultado[f"pasos_etapa_{etapa}"] = len(ids)
        resultado[f"media_etapa_{etapa}_W"] = mean(potencia[k] for k in ids) if ids else ""
        resultado[f"energia_etapa_{etapa}_kWh"] = fsum(potencia[k] for k in ids)/(1000*PASOS_H)
    return {k: format(v, ".12g") if isinstance(v, float) else v for k,v in resultado.items()}


def main():
    parser = ArgumentParser(description=__doc__)
    parser.add_argument("--datos", type=Path, default=RAIZ/"datos")
    parser.add_argument("--salida", type=Path, default=RAIZ/"resultados"/"revision_hil.csv")
    args = parser.parse_args()
    base = leer(args.datos/"matlab_caso_1.csv")
    simulado = leer(args.datos/"plc_simulado_240h.csv")
    filas = [revisar(n, args.datos, base, simulado) for n in ENSAYOS]
    args.salida.parent.mkdir(exist_ok=True, parents=True)
    with args.salida.open("w", encoding="utf-8", newline="") as f:
        csv = DictWriter(f, fieldnames=list(filas[0]))
        csv.writeheader()
        csv.writerows(filas)
    print(f"{len(filas)} registros de ensayo verificados en {args.salida}")


if __name__ == "__main__":
    main()
