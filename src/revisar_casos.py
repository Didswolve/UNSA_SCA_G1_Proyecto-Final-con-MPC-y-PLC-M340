"""Revisión de los cinco lotes simulados a partir de CSV, sin ejecutar MATLAB.

Desde cualquier directorio: python /ruta/repositorio/src/revisar_casos.py
Usa solo la biblioteca estándar de Python 3. Se separa el cálculo con muestras
de las cifras de resumen que no disponen de todas las trayectorias exportadas.
"""
from pathlib import Path
from math import isfinite, fsum, sqrt
import csv

BASE = Path(__file__).resolve().parents[1]
DT = 30
N = 240 * 3600 // DT
HORA = 3600 // DT
FASES = {"fer": slice(0, 120*HORA), "rampa": slice(120*HORA, 144*HORA),
         "frio": slice(144*HORA, N+1)}
CONTROLES = {"PI": "PI + Hinf", "PImed": "PI + Hinf, solo medidas",
             "PI19": "PI + Hinf, glicol -19", "MPC": "MPC + Hinf"}

def leer(archivo):
    with archivo.open(encoding="utf-8-sig", newline="") as f:
        return list(csv.DictReader(f))

def rmse(x):
    return sqrt(fsum(e*e for e in x) / len(x))

def integral(x):
    """Regla trapezoidal con tiempos exactos de muestreo. Resultado en señal por hora."""
    return (fsum(x) - (x[0] + x[-1])/2) * DT/3600

def comparar(a, b, tolerancia, etiqueta):
    if not isfinite(a) or not isfinite(b) or abs(a-b) > tolerancia:
        raise ValueError(f"{etiqueta}: {a} y {b} difieren en más de {tolerancia}")

def revisar(base):
    resumen = leer(base / "resultados" / "comparacion_mpc_hinf.csv")
    tabla = {(int(r["Caso"]), r["Control"]): r for r in resumen}
    if len(resumen) != 20 or len(tabla) != 20:
        raise ValueError("Se requieren cinco casos con cuatro controles cada uno")
    filas = []
    for caso in range(1, 6):
        registros = leer(base / "datos" / f"matlab_caso_{caso}.csv")
        datos = {k: [float(r[k]) for r in registros] for k in registros[0]}
        if len(registros) != N+1 or not all(isfinite(y) for col in datos.values() for y in col):
            raise ValueError(f"Caso {caso}: cantidad o calidad de datos incorrecta")
        for k, t in enumerate(datos["t_h"]):
            comparar(t, k/HORA, 5.1e-6, f"tiempo, caso {caso}")
            ref = 13 - 14.5/24*min(24, max(0, k/HORA-120))
            comparar(datos["ref_C"][k], ref, 5.1e-7, f"receta, caso {caso}")
        v = {control: tabla[caso, nombre] for control, nombre in CONTROLES.items()}
        fila = {"caso": caso, "muestras": len(registros), "intervalos": N}
        for control, campo in v.items():
            # Los cuatro ensayos constan en la tabla de MATLAB. No se exportó
            # la historia del PI a -19 °C ni la potencia del PI con medidas.
            for clave in ("Energia_kWh", "ErrTbMax_C", "ErrTgMax_C", "Pmax_W", "Cumple"):
                fila[f"{control}_{clave}_tabla"] = float(campo[clave])
            if control=="PI19":
                continue
            e = [x-y for x, y in zip(datos[f"Tb_{control}_C"], datos["ref_C"])]
            k = max(range(len(e)), key=lambda i: abs(e[i]))
            maximo, rms, iae = abs(e[k]), rmse(e), integral(list(map(abs,e)))
            # El exportador original conserva ocho cifras significativas.
            comparar(maximo, float(campo["ErrTbMax_C"]), 1.1e-6, "máximo")
            comparar(rms, float(campo["RMSE_Tb_C"]), 1.1e-6, "RMSE")
            comparar(iae, float(campo["IAE_Tb_Ch"]), 0.00025, "IAE")
            fila[f"{control}_pico_h"] = k/HORA
            fila[f"{control}_error_con_signo_pico_C"] = e[k]
            fila[f"{control}_RMSE_C"] = rms
            fila[f"{control}_IAE_Ch"] = iae
            fila[f"{control}_muestras_fuera"] = sum(abs(x)>=.15 for x in e)
            for fase, sl in FASES.items():
                fila[f"{control}_RMSE_{fase}_C"] = rmse(e[sl])
            for h in (120, 144):
                fila[f"{control}_error_{h}h_C"] = e[h*HORA]
            if control in ("PI", "MPC"):
                pot = datos[f"P_{control}_W"]
                energia = integral(pot)/1000
                comparar(energia, float(campo["Energia_kWh"]), 2e-6, "energía")
                fila[f"{control}_energia_integrada_kWh"] = energia
                fila[f"{control}_potencia_min_W"] = min(pot)
                fila[f"{control}_potencia_max_W"] = max(pot)
        for control in ("PI", "PImed", "PI19"):
            fila[f"MPC_menos_{control}_Wh"] = 1000*(float(v["MPC"]["Energia_kWh"])-float(v[control]["Energia_kWh"]))
        fila["reduccion_error_pct_sin_redondeo"] = 100*(1-float(v["MPC"]["ErrTbMax_C"])/float(v["PImed"]["ErrTbMax_C"]))
        eg = [abs(x-y) for x, y in zip(datos["Tg_MPC_C"], datos["rg_MPC_C"])]
        comparar(max(eg), float(v["MPC"]["ErrTgMax_C"]), 1.1e-6, "error de glicol")
        fila["MPC_glicol_max_C"] = max(eg)
        fila["MPC_glicol_ultimas_6h_max_C"] = max(eg[234*HORA:])
        fila["MPC_tiempo_agotamiento_h"] = next(i for i,s in enumerate(datos["S_gL"]) if s<=0.13)/HORA
        for clave in ("Qfer_W", "Qj_W"):
            fila[f"MPC_{clave}_pico"] = max(datos[clave])
            fila[f"MPC_{clave}_pico_h"] = datos[clave].index(max(datos[clave]))/HORA
        filas.append(fila)
    destino = base / "resultados" / "revision_casos.csv"
    with destino.open("w", encoding="utf-8", newline="") as f:
        w = csv.DictWriter(f, fieldnames=list(filas[0]))
        w.writeheader()
        w.writerows(filas)
    return filas

if __name__ == "__main__":
    filas = revisar(BASE)
    print(f"{len(filas)} casos comprobados. Salida: resultados/revision_casos.csv")
