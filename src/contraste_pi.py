"""Repetición del PI con medidas y ensayo con la consigna registrada del MPC.

Requiere NumPy y SciPy. Se comprueba primero la reproducción de los cinco
lotes originales. Las variaciones de consigna, interfaz y ganancias se
estudian por simulación en Python.
"""
import csv
import math
from pathlib import Path
from types import SimpleNamespace

import numpy as np
from scipy.io import loadmat

RAIZ = Path(__file__).resolve().parents[1]
SALIDA = RAIZ / "resultados"


def nominal():
    # D.p conserva los parámetros de la planta, mapas y matrices del H infinito.
    d = loadmat(RAIZ / "src/04b_mpc_bomba/mpc_hinf.mat", simplify_cells=True)["D"]
    p = SimpleNamespace(**d["p"])
    p.h = SimpleNamespace(**p.h)
    if (p.Ts, p.tf, p.h.Ts) != (30, 864000, 30):
        raise ValueError("Muestreo o duración incompatible con los registros")
    i = np.flatnonzero(p.Tg_mapa == p.Tg_ref).item()
    np.testing.assert_allclose([p.W_mapa[i], p.Q_mapa[i]], [p.Pnom, p.Qnom], rtol=1e-12)
    p.AB = p.AB.tolist()
    p.cd = p.mj * p.cp
    p.ef = -math.expm1(-p.UAj / p.cd)
    return p


def planta(c, caso):
    """parametros_robusto.m. El control PI conserva su juego nominal c."""
    p = SimpleNamespace(**vars(c))
    if caso == 3:
        p.Ce *= 2
    elif caso == 4:
        p.Ce *= 2
        p.Ke *= .8
        p.eta *= .8
        p.Cg *= .81
        p.Ta = 30
    elif caso == 5:
        p.Ce *= .5
        p.Cg *= 1.19
        p.UAj *= .8
        p.mj *= .8
        p.cp *= .9
    p.cd = p.mj * p.cp
    p.ef = -math.expm1(-p.UAj / p.cd)
    p.x0 = c.x0.copy()
    p.x0[9] = p.x0[6] + 273.15 - 100/p.Ke
    return p


def condiciones(p, caso, t):
    """Condiciones externas a la hora de cada evaluación de RK4."""
    h = t/3600
    ta, extra, ke, eta, tc = p.Ta, 0, p.Ke, p.eta, p.Tc
    rg, ruido = p.Tg_ref, 0
    if caso == 2:
        ta = 20 + 10*(h >= 48) - 6*(h >= 96)
        extra = 80*(60 <= h < 84)
        rg += .5*(160 <= h < 180)
    elif caso == 3:
        ke *= 1 + .2*math.sin(math.tau*h/24)
        eta *= 1 - .2*(1 + math.tanh((h-72)/2))/2
        tc += 5*math.sin(math.tau*h/48)
        ruido = .02*math.sin(math.tau*t/300) + .005*math.sin(math.tau*t/120)
    elif caso == 4:
        extra = 120*(128 <= h < 136)
        tc += 5
    elif caso == 5:
        ta = 25 + 5*math.sin(math.tau*h/24)
        ke *= 1 - .2*(1 + math.tanh((h-96)/2))/2
        eta *= 1 + .2*math.sin(math.tau*h/36)
        tc += 5*math.sin(math.tau*h/48)
        extra = 100*(130 <= h < 138)
        ruido = .02*math.sin(math.tau*t/300)
    return ta, extra, ke, eta, tc, rg, ruido


def balances(p, x, frio, potencia, ua, ambiente):
    """balances_proceso_hinf.m. Estados 8 y 9 de MATLAB son integrales."""
    tb, tg, te = x[5], x[6], x[9]
    ta, extra, ke, eta, tc, _, _ = ambiente
    if not 0 < te < tc - 1:
        raise ValueError("Temperatura de evaporación fuera del modelo")
    dx = np.zeros(10)
    if not frio:
        a, l, d, s, e = np.maximum(0., x[:5])
        r = [math.exp(u + v/(tb + 273.15)) for u, v in p.AB]
        mitad = .5*p.S0
        ux = r[1]*s/(mitad+e)
        usd = r[0]*mitad/(mitad+e)
        us = r[2]*s/(r[6]+s)
        ue = r[3]*s/(r[6]+s)
        dx[:5] = [(ux-r[4])*a + r[5]*l, -r[5]*l, r[4]*a-usd*d,
                  -us*a, max(0, 1-e/mitad)*ue*a]
        dx[:5] *= p.factor_bio/3600
    qfer = -p.Hfer*p.V_L*dx[3]
    qj = ua*(tb-tg)
    qe = eta*potencia*te/(tc-te)
    qge = ke*(tg+273.15-te)
    qb, qg = p.UAb*(ta-tb), p.UAg*(ta-tg)
    dx[5] = (qfer+qb-qj)/p.Cb
    dx[6] = (qj+qg+p.Qbombas+extra-qge)/p.Cg
    dx[7] = qfer
    dx[8] = qfer+qb+qg+p.Qbombas+extra-qe
    dx[9] = (qge-qe)/p.Ce
    return dx


def redondear(x, escala):
    """Redondeo al entero más próximo, con empates alejados de cero."""
    return math.copysign(math.floor(abs(x)*escala + .5)/escala, x)


def mezcla(c, tb, tg, ref, pendiente, integral):
    # control_mezcla_hinf.m con Hfer=0 en el controlador y ambiente nominal.
    error = tb-ref
    qmax = max(0., min(c.cd*c.ef*(tb-max(-3, tb-5)), c.cd*c.ef*(tb-tg)))
    ff = c.UAb*(c.Ta-tb) - c.Cb*pendiente
    libre = ff + c.Kp*error + c.Ki*integral
    if 0 < libre < qmax or (libre <= 0 and error > 0) or (libre >= qmax and error < 0):
        integral += error*c.Ts
    q = min(qmax, max(0, ff + c.Kp*error + c.Ki*integral))
    if q <= 0 or tb <= tg:
        return 0., integral
    g = q/(c.cd*(tb-tg))
    alfa = g*c.ef/(c.ef-g*(1-c.ef))
    return min(1., max(0., alfa)), integral


def compresor(c, error, estado, previa):
    h = c.h
    e = error/h.Tscale
    libre = h.P0_W + h.Pscale*(h.Ck @ estado + h.Dk*e)
    dp = c.dPmax*c.Ts
    potencia = min(previa+dp, max(previa-dp, min(c.Pmax, max(0., libre))))
    xn = h.Ak @ estado + h.Bk*e
    if abs(potencia-libre) > 1e-9:
        xn += .2*h.Ck/(h.Ck @ h.Ck + np.finfo(float).eps)*((potencia-libre)/h.Pscale)
    return potencia, xn


def simular(c, caso, consignas=None, interfaz_mpc=False):
    p = planta(c, caso)
    dt = p.Ts
    n = p.tf//dt + 1
    x = np.empty((n, 10))
    x[0] = p.x0
    rb, rg, potencia, tin = np.empty((4, n))
    estado = np.zeros(c.h.nx)
    previa = c.h.P0_W
    integral = 0.
    inicio = None
    for k in range(n):
        t = k*dt
        z = x[k]
        amb = condiciones(p, caso, t)
        ruido = amb[-1]
        rg[k] = amb[-2] if consignas is None else consignas[k]
        if inicio is None and t >= 120*3600 and z[3] <= p.fraccion_fin*p.S0:
            inicio = t
        frio = inicio is not None
        tramo = t-inicio if frio else 0
        rb[k] = max(-1.5, 13-14.5*tramo/86400)
        pendiente = -14.5/86400 if frio and tramo < 86400 else 0.
        tb = redondear(z[5], 1000)
        tg = redondear(z[6]+ruido if interfaz_mpc else z[6], 1000)
        alfa, integral = mezcla(c, tb, tg, rb[k], pendiente, integral)
        error = rg[k]-tg if interfaz_mpc else rg[k]-tg-ruido
        previa, estado = compresor(c, error, estado, previa)
        if interfaz_mpc:
            alfa = redondear(alfa, 100000)
        potencia[k] = redondear(previa, 10) if interfaz_mpc else previa
        # Con alfa fija, Qj es proporcional a la diferencia de temperaturas.
        ua = p.cd*(alfa*p.ef/(alfa+(1-alfa)*p.ef))
        tin[k] = z[5]-ua*(z[5]-z[6])/(p.cd*p.ef)
        if k == n-1:
            break
        mitad = condiciones(p, caso, t+dt/2)
        fin = condiciones(p, caso, t+dt)
        k1 = balances(p, z, frio, potencia[k], ua, amb)
        k2 = balances(p, z+dt*k1/2, frio, potencia[k], ua, mitad)
        k3 = balances(p, z+dt*k2/2, frio, potencia[k], ua, mitad)
        k4 = balances(p, z+dt*k3, frio, potencia[k], ua, fin)
        x[k+1] = z+dt*(k1+2*k2+2*k3+k4)/6
    eb = x[:, 5]-rb
    eg = abs(x[:, 6]-rg)
    residuo = abs(p.Cb*(x[:, 5]-x[0, 5])+p.Cg*(x[:, 6]-x[0, 6])
                  +p.Ce*(x[:, 9]-x[0, 9])-x[:, 8]).max()
    # metricas_proceso_hinf.m, incluidos los límites estrictos.
    criterios = dict(
        finitos=np.isfinite(x).all(), concentraciones=x[:, :5].min() >= -1e-8,
        cerveza=abs(eb).max() < .15, glicol=eg.max() < 1,
        regimen=eg[-6*3600//dt-1:].max() < .15, final=abs(x[-1, 5]+1.5) < .1,
        potencia=(potencia.min() >= 0 and potencia.max() <= p.Pmax+1e-8
                  and abs(np.diff(potencia)).max()/dt <= p.dPmax+1e-8),
        balance=residuo < .01, chaqueta=tin.min() >= -3.02)
    return x[:, 5], dict(ErrTbMax_C=abs(eb).max(), RMSE_Tb_C=np.sqrt(np.mean(eb**2)),
                         ErrTgMax_C=eg.max(), Energia_kWh=np.trapezoid(potencia, dx=dt)/3.6e6,
                         Pmax_W=potencia.max(), TinMin_C=tin.min(), Residuo_J=residuo,
                         Cumple=int(all(criterios.values())),
                         Incumplimientos=" ".join(k for k, v in criterios.items() if not v))


def main():
    c = nominal()
    with (SALIDA/"comparacion_mpc_hinf.csv").open(encoding="utf-8-sig", newline="") as f:
        tabla = {(int(r["Caso"]), r["Control"]): r for r in csv.DictReader(f)}
    consignas = {}
    filas = []

    def registrar(i, variante, m, desv_t="", desv_e=""):
        ref = tabla[i, "MPC + Hinf"]
        filas.append(dict(Caso=i, Variante=variante, **m,
                          MPC_ErrTbMax_C=float(ref["ErrTbMax_C"]),
                          MPC_Energia_kWh=float(ref["Energia_kWh"]),
                          MPC_menos_PI_Wh=1000*(float(ref["Energia_kWh"])-m["Energia_kWh"]),
                          Validacion_max_dTb_C=desv_t, Validacion_abs_dE_kWh=desv_e))
        print(f"{i} {variante:18} Tb {m['ErrTbMax_C']:.7f} °C, "
              f"E {m['Energia_kWh']:.9f} kWh, MPC − PI {filas[-1]['MPC_menos_PI_Wh']:.6f} Wh, "
              f"cumple {m['Cumple']} {m['Incumplimientos']}")

    # Validación previa. La exportación usa ocho cifras significativas.
    for i in range(1, 6):
        ref = tabla[i, "PI + Hinf, solo medidas"]
        t, tb, rg = np.loadtxt(RAIZ/"datos"/f"matlab_caso_{i}.csv", delimiter=",",
                               skiprows=1, usecols=(0, 3, 7), unpack=True)
        np.testing.assert_allclose(t, np.arange(c.tf//c.Ts+1)*c.Ts/3600, atol=5.1e-6, rtol=0)
        if not np.isfinite(rg).all() or rg.min() < -21 or rg.max() > -19:
            raise ValueError(f"Caso {i}, consigna fuera de límites")
        consignas[i] = rg
        calculada, m = simular(c, i)
        np.testing.assert_allclose(calculada, tb, atol=5.1e-7, rtol=0)
        for clave in ("ErrTbMax_C", "RMSE_Tb_C", "ErrTgMax_C", "Energia_kWh",
                      "Pmax_W", "TinMin_C", "Cumple"):
            np.testing.assert_allclose(m[clave], float(ref[clave]), atol=1e-7, rtol=0,
                                       err_msg=f"Caso {i}, {clave}")
        registrar(i, "PI_base", m, abs(calculada-tb).max(),
                  abs(m["Energia_kWh"]-float(ref["Energia_kWh"])))

    for variante, interfaz in (("PI_rampa", False), ("PI_rampa_interfaz", True)):
        for i, rg in consignas.items():
            _, m = simular(c, i, rg, interfaz)
            registrar(i, variante, m)
    # Sensibilidad elegida tras revisar los cinco escenarios. Se conserva
    # el programa de consignas y la interfaz de PI_base en todos los casos.
    ajustado = SimpleNamespace(**vars(c))
    ajustado.Kp *= 1.2
    ajustado.Ki *= 1.2
    np.testing.assert_allclose([ajustado.Kp, ajustado.Ki], [180, .024], rtol=1e-12)
    for i in range(1, 6):
        _, m = simular(ajustado, i)
        registrar(i, "PI_base_120", m)

    with (SALIDA/"contraste_pi.csv").open("w", encoding="utf-8", newline="") as f:
        w = csv.DictWriter(f, fieldnames=filas[0], lineterminator="\n")
        w.writeheader()
        for fila in filas:
            w.writerow({k: format(v, ".12g") if isinstance(v, float) else v
                        for k, v in fila.items()})


if __name__ == "__main__":
    main()
