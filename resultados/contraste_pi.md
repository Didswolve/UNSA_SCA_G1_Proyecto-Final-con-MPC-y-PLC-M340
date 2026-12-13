# Sensibilidad a la consigna de glicol y a las ganancias del PI

En el lote nominal, el compresor del modelo requiere 801,27 Wh menos con el MPC que con el PI con medidas. Al imponer al PI la misma consigna de glicol registrada para el MPC, la diferencia cae a 0,30 Wh. La trayectoria de la consigna explica casi toda la diferencia nominal.

## Comprobación del cálculo

Desde la raíz del proyecto, ejecutar `python src/contraste_pi.py` con las dependencias de [requirements.txt](../requirements.txt). El [programa](../src/contraste_pi.py) toma los mapas, los parámetros nominales y las matrices del regulador H∞ de [mpc_hinf.mat](../src/04b_mpc_bomba/mpc_hinf.mat). Integra los [balances de la planta](../src/02c_control_robusto_hinf/matlab/balances_proceso_hinf.m) por Runge–Kutta de cuarto orden cada 30 s. Calcula el trabajo del compresor por trapecios durante 240 h.

Primero reproduce el [PI con medidas](../src/04b_mpc_bomba/probar_mpc_hinf.m) de MATLAB. La desviación máxima de las 144 005 temperaturas de cerveza fue de 0,0000005 °C, compatible con las ocho cifras significativas de los CSV. El trabajo difirió en menos de 2,4 × 10⁻¹³ kWh de la [tabla original](comparacion_mpc_hinf.csv). Si la reproducción excede las tolerancias del programa, la ejecución se detiene antes de ensayar las variantes.

## Variables del ensayo

- **PI_base** conserva la consigna de −20 °C y el cambio de +0,5 °C entre las horas 160 y 180 del caso 2.
- **PI_rampa** sustituye únicamente esa consigna por la columna `rg_MPC_C` de cada [trayectoria de MATLAB](../datos/README.md). Las cinco series coinciden a la precisión exportada. La consigna alcanza −19 °C a las 3 h 55 min y permanece allí.
- **PI_rampa_interfaz** también suma el ruido antes de redondear el glicol a 0,001 °C y usa esa lectura en los dos lazos. Redondea la fracción de mezcla a 0,00001 y la potencia a 0,1 W al entregarlas a la planta, como en [control_mpc_hinf.m](../src/04b_mpc_bomba/control_mpc_hinf.m).

Estas tres versiones mantienen las ganancias y la compensación de pendiente del PI. El MPC de referencia procede de las simulaciones originales de MATLAB. Las variantes del PI son ensayos numéricos adicionales en Python.

## Resultados con la misma rampa e interfaz

| Caso | Error máximo de cerveza del PI (°C) | Error máximo del MPC (°C) | Trabajo MPC menos PI (Wh) |
|---|---:|---:|---:|
| 1 | 0,0276 | 0,0167 | −0,221 |
| 2 | 0,1038 | 0,0250 | −0,187 |
| 3 | 0,0276 | 0,0168 | +0,759 |
| 4 | 0,1077 | 0,0215 | +0,551 |
| 5 | 0,1686 | 0,0290 | +4,325 |

El signo del balance cambia entre escenarios. En el caso 5, el MPC requiere 4,325 Wh adicionales en un lote de unos 30 kWh y mantiene el error por debajo de 0,15 °C. Las tres versiones con las ganancias originales superan ese límite solo en el caso 5.

## Sensibilidad de las ganancias

Después de revisar los cinco casos se eligió un aumento simultáneo del 20 % en las ganancias del PI con medidas. **PI_base_120** pasa de 150 a 180 W/K en la ganancia proporcional y de 0,020 a 0,024 W/(K·s) en la integral. Conserva la consigna y la interfaz de PI_base, la compensación de pendiente y el regulador H∞. Se repiten los mismos cinco escenarios con los criterios de aceptación originales.

| Caso | Máximo del PI base (°C) | Máximo con ambas ganancias al 120 % (°C) | Máximo del MPC (°C) |
|---|---:|---:|---:|
| 1 | 0,0276 | 0,0227 | 0,0167 |
| 2 | 0,1037 | 0,0896 | 0,0250 |
| 3 | 0,0276 | 0,0227 | 0,0168 |
| 4 | 0,1077 | 0,0925 | 0,0215 |
| 5 | 0,1686 | 0,1429 | 0,0290 |

El ajuste cumple los cinco casos. En el caso 5 conserva un margen de 0,0071 °C respecto del límite de 0,15 °C. El MPC mantiene el menor máximo de los tres en los cinco escenarios. Se eligieron las ganancias después de ver estos lotes. Harían falta otros perfiles de carga y ruido para estimar el desempeño del ajuste fuera de la muestra.

[Resultados de las 20 simulaciones](contraste_pi.csv) · [Criterios de aceptación originales](../src/02c_control_robusto_hinf/matlab/metricas_proceso_hinf.m)
