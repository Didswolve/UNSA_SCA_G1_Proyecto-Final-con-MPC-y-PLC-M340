"""Revisión de los cinco lotes simulados a partir de CSV, sin ejecutar MATLAB.

Uso: python src/revisar_casos.py [--raiz CARPETA]
Cumple procede de MATLAB. Se detectan contradicciones con las series
disponibles, sin inferir la validez de los estados que no se exportaron.
"""
from argparse import ArgumentParser
from pathlib import Path
from math import isfinite, fsum, sqrt
import csv

BASE = Path(__file__).resolve().parents[1]
DT = 30
N = 240 * 3600 // DT
HORA = 3600 // DT
PMAX = 505.670073795377  # parametros_bomba_hinf.m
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

def validar_tabla(resumen):
    esperados = {(i, c) for i in range(1, 6) for c in CONTROLES.values()}
    tabla = {(int(r["Caso"]), r["Control"]): r for r in resumen}
    if len(resumen) != len(esperados) or set(tabla) != esperados:
        raise ValueError("Se requieren cinco casos con cuatro controles cada uno")
    for clave, r in tabla.items():
        x = {k: float(v) for k, v in r.items() if k not in ("Caso", "Control")}
        if not all(map(isfinite, x.values())) or x["Cumple"] not in (0, 1):
            raise ValueError(f"{clave}: indicador no finito o Cumple no binario")
        if not (0 <= x["RMSE_Tb_C"] <= x["ErrTbMax_C"] and x["IAE_Tb_Ch"] >= 0
                and x["TgMin_C"] <= x["TgMax_C"] and x["ErrTgMax_C"] >= 0
                and 0 < x["Energia_kWh"] <= x["Pmax_W"]*240/1000 and x["COP"] > 0):
            raise ValueError(f"{clave}: resumen físicamente inconsistente")
        if x["Cumple"] and not (x["ErrTbMax_C"] < .15 and x["ErrTgMax_C"] < 1
                and x["Pmax_W"] <= PMAX+1e-8 and x["TinMin_C"] >= -3.02
                and 0 <= x["Residuo_J"] < .01):
            raise ValueError(f"{clave}: Cumple contradice los umbrales de MATLAB")
    return tabla

def validar_lazo(datos, caso, control, campo):
    """Contrasta PI con estados y MPC con las señales disponibles de potencia y glicol."""
    pot, tg = datos[f"P_{control}_W"], datos[f"Tg_{control}_C"]
    # El PI sube 0,5 K solo durante el pulso definido en condiciones_tiempo_robusto.m.
    rg = datos["rg_MPC_C"] if control == "MPC" else [
        -20 + .5*(caso == 2 and 160 <= h < 180) for h in datos["t_h"]]
    eg = [abs(x-y) for x, y in zip(tg, rg)]
    etiqueta = f"Caso {caso}, {control}"
    for clave, valor in (("TgMin_C", min(tg)), ("TgMax_C", max(tg)), ("ErrTgMax_C", max(eg))):
        comparar(valor, float(campo[clave]), 1.1e-6, f"{etiqueta}, {clave}")
    comparar(max(pot), float(campo["Pmax_W"]), 5.1e-6, f"{etiqueta}, Pmax_W")
    # Dos potencias consecutivas se exportaron con ocho cifras significativas.
    if float(campo["Cumple"]) and (min(pot) < 0 or max(eg[234*HORA:]) >= .15
            or any(abs(b-a) > DT + 1.01e-5 for a, b in zip(pot, pot[1:]))):
        raise ValueError(f"{etiqueta}: Cumple contradice la potencia o el régimen final")
    if control == "MPC":
        comparar(min(datos["Tin_C"]), float(campo["TinMin_C"]), 1.1e-6, "TinMin_C")
        comparar(integral(datos["Qe_W"])/integral(pot), float(campo["COP"]), 1e-7, "COP")
        if not (-21 <= min(rg) <= max(rg) <= -19 and
                all(abs(b-a) <= .003001 for a,b in zip([-20]+rg, rg)) and
                0 <= min(datos["alpha_MPC"]) <= max(datos["alpha_MPC"]) <= 1):
            raise ValueError(f"{etiqueta}: consigna de glicol o mezcla fuera de límites")
    return eg

def revisar(base):
    tabla = validar_tabla(leer(base / "resultados" / "comparacion_mpc_hinf.csv"))
    filas = []
    for caso in range(1, 6):
        registros = leer(base / "datos" / f"matlab_caso_{caso}.csv")
        if len(registros) != N+1:
            raise ValueError(f"Caso {caso}: se requieren {N+1} muestras")
        datos = {k: [float(r[k]) for r in registros] for k in registros[0]}
        if not all(isfinite(y) for col in datos.values() for y in col):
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
            if float(campo["Cumple"]) and abs(e[-1]) >= .1:
                raise ValueError(f"Caso {caso}, {control}: error final de cerveza incompatible con Cumple")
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
                eg = validar_lazo(datos, caso, control, campo)
                if control == "MPC":
                    error_glicol_mpc = eg
                energia = integral(pot)/1000
                comparar(energia, float(campo["Energia_kWh"]), 2e-6, "energía")
                fila[f"{control}_energia_integrada_kWh"] = energia
                fila[f"{control}_potencia_min_W"] = min(pot)
                fila[f"{control}_potencia_max_W"] = max(pot)
        for control in ("PI", "PImed", "PI19"):
            fila[f"MPC_menos_{control}_Wh"] = 1000*(float(v["MPC"]["Energia_kWh"])-float(v[control]["Energia_kWh"]))
        fila["reduccion_error_pct_sin_redondeo"] = 100*(1-float(v["MPC"]["ErrTbMax_C"])/float(v["PImed"]["ErrTbMax_C"]))
        fila["MPC_glicol_max_C"] = max(error_glicol_mpc)
        fila["MPC_glicol_ultimas_6h_max_C"] = max(error_glicol_mpc[234*HORA:])
        if min(datos["S_gL"]) < -1e-8 or min(datos["E_gL"]) < -1e-8 or min(datos["S_gL"][:120*HORA+1]) > .13:
            raise ValueError(f"Caso {caso}: concentración negativa o descenso sin agotamiento del sustrato")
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
    parser = ArgumentParser(description=__doc__)
    parser.add_argument("--raiz", type=Path, default=BASE, help="Directorio que contiene datos/ y resultados/")
    base = parser.parse_args().raiz
    filas = revisar(base)
    print(f"{len(filas)} casos revisados con las series disponibles. Cumple procede de MATLAB.")
    print(base / "resultados" / "revision_casos.csv")
