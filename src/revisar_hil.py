#!/usr/bin/env python3
"""Revisa los CSV de Control Expert y M340 sin conectar al PLC.

Uso desde cualquier carpeta: python3 /ruta/al/repositorio/src/revisar_hil.py
Python >= 3.8, solo biblioteca estándar. El paso térmico es de 30 s. Se
incluye el estado final para el error, pero solo se integran los intervalos
delimitados por registros, con potencia constante al comienzo de cada uno.
Los percentiles se interpolan linealmente en la posición (n-1)*p.
"""
from argparse import ArgumentParser
from csv import DictReader, DictWriter
from itertools import groupby
from math import fsum, isfinite, sqrt
from pathlib import Path
from statistics import mean, median, quantiles

RAIZ = Path(__file__).resolve().parents[1]
PASO_S = 30
PASOS_H = 3600 // PASO_S
ENSAYOS = ("plc_simulado_240h", "plc_real_3h", "plc_real_intento_1",
           "plc_real_intento_2", "plc_simulado_corte_caudal_1", "plc_real_corte_caudal")
ESCALAS = {"Val100k": ("alpha", 100000), "Pot10": ("P_W", 10),
           "Etapa": ("etapa", 1), "Rg1000": ("rg_C", 1000),
           "Ref1000": ("ref_C", 1000), "TMax": ("MAST_max_ms", 1)}


def leer(ruta):
    with ruta.open(encoding="utf-8-sig", newline="") as f:
        filas = [{k: float(v) for k, v in r.items()} for r in DictReader(f)]
    if not filas or not all(isfinite(v) for r in filas for v in r.values()):
        raise ValueError(f"{ruta}: faltan datos o hay valores no finitos")
    return filas


def verificar(nombre, senal, palabras, base):
    """Comprueba tiempo, acuses, escalas y diferencias de longitud de los CSV."""
    n = len(senal)
    fin = palabras[-1]
    cierre = fin["Etapa"] == 4
    fallo = fin["Etapa"] == 5
    if len(palabras) != n + int(cierre) or n > len(base):
        raise ValueError(f"{nombre}: longitud inesperada")
    for k, p in enumerate(palabras):
        esperado = k - int(fallo and k == n - 1)
        if p["Ack"] != esperado:
            raise ValueError(f"{nombre}, K={k}: acuse inesperado")
        if k >= n:
            continue
        x = senal[k]
        # El tiempo de la simulación MATLAB está exportado con ocho cifras significativas.
        if abs(x["t_h"]-k/PASOS_H) > 1e-8 or abs(base[k]["t_h"]-k/PASOS_H) > 6e-6:
            raise ValueError(f"{nombre}, K={k}: índice térmico desalineado")
        for campo, (magnitud, escala) in ESCALAS.items():
            if abs(x[magnitud] * escala - p[campo]) > 1e-6:
                raise ValueError(f"{nombre}, K={k}: discrepancia en {campo}")
    if (cierre or fallo) and (fin["Pot10"] != 0 or fin["Val100k"] != 0):
        raise ValueError(f"{nombre}: hay mandos distintos de cero al cierre")
    return n if cierre else n - 1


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
