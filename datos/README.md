# Lectura de los registros

Los CSV usan coma como separador y punto decimal. Un paso de planta equivale a 30 s. La [tabla comparativa de MATLAB](../resultados/comparacion_mpc_hinf.csv) contiene los indicadores de cuatro estrategias por escenario. La columna `Cumple` combina todos los [criterios de aceptación](../src/02c_control_robusto_hinf/matlab/metricas_proceso_hinf.m).

## Trayectorias de MATLAB

| Caso | Condición predominante | Archivo |
|---|---|---|
| 1 | Parámetros nominales y ambiente a 20 °C | [Caso 1](matlab_caso_1.csv) |
| 2 | Cambios de temperatura ambiente y carga de 80 W | [Caso 2](matlab_caso_2.csv) |
| 3 | Variación del ciclo frigorífico y ruido del glicol | [Caso 3](matlab_caso_3.csv) |
| 4 | Ambiente a 30 °C y carga adicional de 120 W | [Caso 4](matlab_caso_4.csv) |
| 5 | Menor transferencia en la chaqueta, ruido y carga de 100 W | [Caso 5](matlab_caso_5.csv) |

Cada archivo contiene 28 801 instantes desde 0 hasta 240 h. `Tb` es la temperatura de cerveza, `ref` su referencia, `Tg` la temperatura del glicol y `rg` su consigna. `P` es la potencia del compresor en W, `alpha` la fracción de mezcla, `Qfer` el calor liberado por la fermentación, `Qj` el retirado por la chaqueta y `Qe` el extraído por el evaporador, todos los flujos en W.

Las series de cerveza corresponden al PI con estados, el PI con medidas y el MPC. Solo el PI con estados y el MPC incluyen series de potencia. Los indicadores del PI con consigna base de −19 °C proceden de la tabla de MATLAB. La energía se integra por trapecios en 28 800 intervalos. Los campos con sufijo `_tabla` en [revision_casos.csv](../resultados/revision_casos.csv) conservan los valores de origen.

El campo `Cumple` procede de MATLAB. Los CSV omiten algunas variables internas que intervienen en la decisión, entre ellas las concentraciones de levaduras. El [contraste adicional en Python](../resultados/contraste_pi.md) reproduce el PI con medidas y calcula sus variantes. Sus filas pertenecen a un [archivo independiente](../resultados/contraste_pi.csv). El campo `MPC_menos_PI_Wh` vale 1 000 veces la diferencia entre los trabajos calculados en kWh. Un valor positivo indica mayor trabajo del MPC. No se midió el consumo eléctrico de la red.

Los archivos `validacion_*` corresponden a los escalones para contrastar la linealización. `lineal.csv`, `ejecucion.csv` y `casos.csv` conservan los valores redondeados de las tablas iniciales del grupo. Para comparar diferencias pequeñas se usan las trayectorias o la tabla completa.

## Registros de Control Expert y M340

| Ensayo | Serie térmica | Retorno del PLC |
|---|---|---|
| Simulador, 240 h | [28 800 filas](plc_simulado_240h.csv) | [28 801 acuses](plc_simulado_240h_palabras.csv) |
| M340, 3 h 20 min | [Serie breve](plc_real_3h.csv) | [Palabras](plc_real_3h_palabras.csv) |
| M340, primeras 30 h | [Intento 1](plc_real_intento_1.csv) | [Palabras](plc_real_intento_1_palabras.csv) |
| M340, primeras 30 h | [Intento 2](plc_real_intento_2.csv) | [Palabras](plc_real_intento_2_palabras.csv) |
| Corte en el simulador | [Serie](plc_simulado_corte_caudal_1.csv) | [Palabras](plc_simulado_corte_caudal_1_palabras.csv) |
| Corte en el M340 | [Serie](plc_real_corte_caudal.csv) | [Palabras](plc_real_corte_caudal_palabras.csv) |

Para el MPC, MATLAB escribe `Tb × 1000` y `Tg × 1000` en %MW300 y %MW301. El contador `K` se transmite en %MW302. La fracción de mezcla se expresa entre 0 y 1 en las series térmicas.

| Palabras de retorno | Campos | Interpretación |
|---|---|---|
| %MW310, %MW311 | Val100k, Pot10 | Dividir entre 100 000 para obtener α y entre 10 para obtener la potencia en W |
| %MW312, %MW313 | Etapa, Ack | Etapa de la secuencia y último índice procesado |
| %MW314, %MW315 | Rg1000, Ref1000 | Consignas de glicol y cerveza en milésimas de °C |
| %MW316, %MW317 | Qd10, TMax | Carga estimada en décimas de W y máximo de MAST en ms |

En HIL se integra la orden inicial de cada intervalo. El cierre normal aparece como una fila adicional de palabras en etapa 4. En una prueba de 30 h hay 3 601 instantes y 3 600 intervalos. La diferencia entre integrar los intervalos y sumar todas las filas se conserva en [revision_hil.csv](../resultados/revision_hil.csv). `respuesta_ms` mide el intercambio visto por MATLAB, mientras que `MAST_max_ms` procede del PLC.

En el [corte de caudal físico](plc_real_corte_caudal.csv), `K=100` dura 46,1266 ms. La versión publicada de [hil_mpc.m](../src/06b_hil_bomba/hil_mpc.m) solicita una espera de 55 ms en cada múltiplo de diez. Falta la versión de la captura histórica para explicar la diferencia. La [última fila de palabras](plc_real_corte_caudal_palabras.csv) conserva la etapa 5, el acuse 99 y los dos mandos en cero. Estos valores acreditan la parada. La latencia de la transacción incluye varias operaciones y no mide el intervalo entre la pérdida de caudal y la orden de parada.

El [mapa del PI de Factory I/O](../src/07_factory_io/LEEME.md) utiliza centésimas de grado y direcciones diferentes.
