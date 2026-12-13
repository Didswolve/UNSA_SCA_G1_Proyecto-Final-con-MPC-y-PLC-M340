# Fuentes de las figuras

La numeración corresponde al [informe de 46 páginas](../../Informe_MPC_M340_UNSA_46_paginas.pdf). El [escudo de la portada](escudo.png) pertenece a la Universidad Nacional de San Agustín de Arequipa. El resto de esta carpeta reúne capturas del Grupo 1 con los identificadores de su registro fotográfico.

## Capturas del banco y de los modelos

| Figura | Archivo | Procedencia |
|---|---|---|
| 8 | [F01](F01.png) | Modelo de Simulink del avance previo del grupo, pág. 34. |
| 18 | [F03](F03.png) | Vista de la escena de Factory I/O durante el llenado. |
| 19 | [F04](F04.png) | Asignación de direcciones del [programa PI de Factory I/O](../../src/07_factory_io/LEEME.md). |
| 20 | [F07](F07.png) | Indicadores de temperatura, etapa y muestra de esa escena. |
| 23 | [F11](F11.png) | Estado de Control Expert al conectar el M340 por USB. |
| 33 | [F12](F12.png) | Aviso de interrupción del enlace USB. La duración de la ejecución se obtiene de la [serie térmica](../../datos/plc_real_intento_1.csv). |

## Planos y diagramas de bloques

Los enlaces a archivos TeX abren los dibujos editables. Los balances, el programa del PLC y el cliente de MATLAB determinan las señales representadas.

| Figuras | Planos y diagramas | Fuente técnica |
|---|---|---|
| 2, 3 | [Planta](../../figuras/d_plano.tex) y [cinética](../../figuras/d_cinetica.tex) | [Modelo cinético](../../src/02c_control_robusto_hinf/matlab/cinetica_fermentacion_hinf.m), referencias [2]–[4] del informe. |
| 4, 5, 6 | [Mezcla](../../figuras/d_mezcla.tex), [ciclo de compresión](../../figuras/d_ciclo.tex) y [recipientes](../../src/plano_equipo.py) | [Chaqueta](../../src/02c_control_robusto_hinf/matlab/chaqueta_mezcla_hinf.m), [balances](../../src/02c_control_robusto_hinf/matlab/balances_proceso_hinf.m) y [punto nominal, caso 1](../../src/02c_control_robusto_hinf/resultados/Capacidad_2026_11_04/mapa_capacidad.json). El banco de referencia se cita en [5]. |
| 10–12, 14 | [Lazos](../../figuras/d_lazo.tex), [periodos](../../figuras/d_tiempos.tex), [regulador H∞](../../figuras/d_hinf.tex) y [bloques de decisión](../../src/analisis.py) | [Diseño del MPC](../../src/04b_mpc_bomba/disenar_mpc_hinf.m) y [control robusto](../../src/02c_control_robusto_hinf/matlab/). |
| 15–17 | [Tarea MAST](../../figuras/d_flujo.tex), [etapas](../../figuras/d_etapas.tex) y [transacción](../../figuras/d_transaccion.tex) | [Código ST](../../src/06b_hil_bomba/MPC_Control.st), [cliente HIL](../../src/06b_hil_bomba/hil_mpc.m) y especificación Modbus [16]. Las direcciones las define el proyecto. |
| 21, 22 | [Bastidor](../../figuras/d_bastidor.tex) y [rutas de comunicación](../../figuras/d_conexion.tex) | Configuración de compilación del banco y [proyecto del simulador](../../src/06b_hil_bomba/MPC_M340.ZEF), tabla IX del informe. El archivo de red físico se conserva en el laboratorio. |

## Gráficas calculadas

- Las figuras 1, 7 y 9 proceden de la [receta y duración de los registros](../../src/esquemas.py), el [balance de la rampa](../../src/analisis.py) y la [prueba del paso de integración](../../src/comprobacion.py).
- Las figuras 13, 24–26, 29–32 y 34 se construyen con [graficas.py](../../src/informe/graficas.py) a partir de los [CSV del proyecto](../../datos/README.md).
- Las figuras 27, 28 y 35 presentan el [inicio de la rampa](../../src/zonarampa.py), el [trabajo calculado](../../src/analisis.py) y los [márgenes de operación](../../src/margenes.py).
- La figura 36 usa la columna `rg_MPC_C` de los cinco lotes y la variante `PI_rampa_interfaz` del [contraste numérico](../../resultados/contraste_pi.md). El [programa de la figura](../../src/figura_consigna.py) comprueba la coincidencia de las cinco consignas.
